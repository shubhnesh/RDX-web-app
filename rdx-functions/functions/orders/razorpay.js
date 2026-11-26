"use strict";

const crypto = require("node:crypto");
const admin = require("firebase-admin");
const { defineSecret } = require("firebase-functions/params");
const {
  HttpsError,
  onCall,
  onRequest,
} = require("firebase-functions/v2/https");

const db = admin.firestore();
const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");
const razorpayWebhookSecret = defineSecret("RAZORPAY_WEBHOOK_SECRET");
const API_BASE_URL = "https://api.razorpay.com/v1";
const INR_CURRENCY = "INR";
const LOCK_TIMEOUT_MS = 60 * 1000;

function requireAuthenticatedUser(request) {
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Sign in before starting or verifying a payment."
    );
  }
  return request.auth.uid;
}

function getCredentials() {
  const keyId = razorpayKeyId.value().trim();
  const keySecret = razorpayKeySecret.value().trim();
  if (!keyId || !keySecret) {
    throw new HttpsError(
      "failed-precondition",
      "Online payments are not configured. Please use Cash on Delivery."
    );
  }
  return { keyId, keySecret };
}

function requireNonEmptyString(value, fieldName) {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new HttpsError("invalid-argument", `${fieldName} is required.`);
  }
  return value.trim();
}

function amountInPaise(total) {
  const value = Number(total);
  if (!Number.isFinite(value) || value <= 0) {
    throw new HttpsError(
      "failed-precondition",
      "This order does not have a payable total."
    );
  }
  const amount = Math.round(value * 100);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new HttpsError(
      "failed-precondition",
      "This order has an invalid payment amount."
    );
  }
  return amount;
}

function safeEqualHex(expected, provided) {
  if (
    typeof provided !== "string" ||
    !/^[a-f\d]{64}$/i.test(provided) ||
    !/^[a-f\d]{64}$/i.test(expected)
  ) {
    return false;
  }
  return crypto.timingSafeEqual(
    Buffer.from(expected, "hex"),
    Buffer.from(provided, "hex")
  );
}

function paymentSignature(orderId, paymentId, keySecret) {
  return crypto
    .createHmac("sha256", keySecret)
    .update(`${orderId}|${paymentId}`)
    .digest("hex");
}

function verifyPaymentSignature(orderId, paymentId, signature, keySecret) {
  return safeEqualHex(
    paymentSignature(orderId, paymentId, keySecret),
    signature
  );
}

function verifyWebhookSignature(rawBody, signature, secret) {
  if (!Buffer.isBuffer(rawBody) || typeof signature !== "string") {
    return false;
  }
  const expected = crypto
    .createHmac("sha256", secret)
    .update(rawBody)
    .digest("hex");
  return safeEqualHex(expected, signature);
}

function orderResponse(orderId, order) {
  const response = { ...order, id: orderId };
  for (const field of ["created_at", "updated_at"]) {
    const value = response[field];
    if (value && typeof value.toDate === "function") {
      response[field] = value.toDate().toISOString();
    } else if (value instanceof Date) {
      response[field] = value.toISOString();
    }
  }
  delete response.razorpay_order_creation_token;
  delete response.razorpay_order_creation_started_at;
  return response;
}

function validatePendingOrder(order, uid) {
  if (order.customer_id !== uid) {
    throw new HttpsError("not-found", "Order not found.");
  }
  if (order.status === "cancelled") {
    throw new HttpsError(
      "failed-precondition",
      "This order has been cancelled and cannot be paid."
    );
  }
  if (order.payment_method !== "online") {
    throw new HttpsError(
      "failed-precondition",
      "This order is not set up for online payment."
    );
  }
}

async function razorpayRequest({ method, path, body, credentials }) {
  let response;
  try {
    response = await fetch(`${API_BASE_URL}${path}`, {
      method,
      headers: {
        Authorization: `Basic ${Buffer.from(
          `${credentials.keyId}:${credentials.keySecret}`
        ).toString("base64")}`,
        "Content-Type": "application/json",
      },
      ...(body ? { body: JSON.stringify(body) } : {}),
      signal: AbortSignal.timeout(15000),
    });
  } catch (error) {
    console.error("Razorpay API request failed.", {
      path,
      error: error.message,
    });
    throw new HttpsError(
      "unavailable",
      "Razorpay is temporarily unavailable. Please try again."
    );
  }

  let result;
  try {
    result = await response.json();
  } catch (_) {
    result = null;
  }
  if (!response.ok || !result || typeof result !== "object") {
    console.error("Razorpay API returned an unsuccessful response.", {
      path,
      status: response.status,
      code: result?.error?.code,
    });
    throw new HttpsError(
      "unavailable",
      "Razorpay could not process this request. Please try again."
    );
  }
  return result;
}

function assertOrderPayment(order, razorpayOrderId, expectedAmount) {
  if (
    order.razorpay_order_id !== razorpayOrderId ||
    Number(order.razorpay_order_amount) !== expectedAmount
  ) {
    throw new HttpsError(
      "failed-precondition",
      "The payment does not match this order."
    );
  }
}

function isCapturedPaymentForOrder(
  payment,
  paymentId,
  razorpayOrderId,
  expectedAmount
) {
  return payment.id === paymentId &&
    payment.order_id === razorpayOrderId &&
    payment.status === "captured" &&
    payment.amount === expectedAmount &&
    payment.currency === INR_CURRENCY;
}

function statusAfterPayment(status) {
  return status === "payment_pending" ? "pending" : status;
}

async function createRazorpayOrderHandler(request) {
  const uid = requireAuthenticatedUser(request);
  const orderId = requireNonEmptyString(request.data?.order_id, "order_id");
  const credentials = getCredentials();
  const draftRef = db.collection("online_order_drafts").doc(orderId);
  const placedOrderRef = db.collection("orders").doc(orderId);
  const lockToken = crypto.randomUUID();

  const claim = await db.runTransaction(async (transaction) => {
    const [draftSnapshot, placedOrderSnapshot] = await Promise.all([
      transaction.get(draftRef),
      transaction.get(placedOrderRef),
    ]);
    const isDraft = draftSnapshot.exists;
    const orderRef = isDraft ? draftRef : placedOrderRef;
    const snapshot = isDraft ? draftSnapshot : placedOrderSnapshot;
    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Order not found.");
    }
    const order = snapshot.data() || {};
    validatePendingOrder(order, uid);

    if (order.payment_status === "paid") {
      return { paidOrder: orderResponse(orderId, order), orderRef };
    }
    if (order.payment_status !== "unpaid") {
      throw new HttpsError(
        "failed-precondition",
        "This order cannot be paid in its current state."
      );
    }

    const expectedAmount = amountInPaise(order.total);
    if (order.razorpay_order_id) {
      assertOrderPayment(
        order,
        order.razorpay_order_id,
        expectedAmount
      );
      return {
        razorpayOrderId: order.razorpay_order_id,
        amount: expectedAmount,
        orderRef,
      };
    }

    const startedAt = order.razorpay_order_creation_started_at;
    const startedAtMs =
      startedAt && typeof startedAt.toMillis === "function"
        ? startedAt.toMillis()
        : 0;
    if (
      order.razorpay_order_creation_token &&
      Date.now() - startedAtMs < LOCK_TIMEOUT_MS
    ) {
      throw new HttpsError(
        "aborted",
        "Payment setup is already in progress. Please try again shortly."
      );
    }

    transaction.update(orderRef, {
      razorpay_order_creation_token: lockToken,
      razorpay_order_creation_started_at:
        admin.firestore.FieldValue.serverTimestamp(),
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    });
    return { amount: expectedAmount, claimed: true, orderRef };
  });

  if (claim.paidOrder) {
    return { is_paid: true, order: claim.paidOrder };
  }
  if (!claim.claimed) {
    return {
      key_id: credentials.keyId,
      razorpay_order_id: claim.razorpayOrderId,
      amount: claim.amount,
      currency: INR_CURRENCY,
    };
  }

  try {
    const receipt = crypto
      .createHash("sha256")
      .update(orderId)
      .digest("hex")
      .slice(0, 40);
    const remoteOrder = await razorpayRequest({
      method: "POST",
      path: "/orders",
      credentials,
      body: {
        amount: claim.amount,
        currency: INR_CURRENCY,
        receipt,
        notes: { firebase_order_id: orderId },
      },
    });

    if (
      typeof remoteOrder.id !== "string" ||
      remoteOrder.amount !== claim.amount ||
      remoteOrder.currency !== INR_CURRENCY
    ) {
      throw new HttpsError(
        "unavailable",
        "Razorpay returned invalid order details. Please try again."
      );
    }

    await db.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(claim.orderRef);
      if (!snapshot.exists) {
        throw new HttpsError("not-found", "Order not found.");
      }
      const order = snapshot.data() || {};
      validatePendingOrder(order, uid);
      if (order.payment_status === "paid") return;
      if (order.razorpay_order_creation_token !== lockToken) {
        throw new HttpsError(
          "aborted",
          "Payment setup expired. Please retry payment."
        );
      }

      transaction.update(claim.orderRef, {
        razorpay_order_id: remoteOrder.id,
        razorpay_order_amount: claim.amount,
        razorpay_order_creation_token:
          admin.firestore.FieldValue.delete(),
        razorpay_order_creation_started_at:
          admin.firestore.FieldValue.delete(),
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    return {
      key_id: credentials.keyId,
      razorpay_order_id: remoteOrder.id,
      amount: claim.amount,
      currency: INR_CURRENCY,
    };
  } catch (error) {
    await db.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(claim.orderRef);
      if (
        snapshot.exists &&
        snapshot.get("razorpay_order_creation_token") === lockToken
      ) {
        transaction.update(claim.orderRef, {
          razorpay_order_creation_token:
            admin.firestore.FieldValue.delete(),
          razorpay_order_creation_started_at:
            admin.firestore.FieldValue.delete(),
        });
      }
    });
    throw error;
  }
}

async function verifyRazorpayPaymentHandler(request) {
  const uid = requireAuthenticatedUser(request);
  const data = request.data || {};
  const orderId = requireNonEmptyString(data.order_id, "order_id");
  const razorpayOrderId = requireNonEmptyString(
    data.razorpay_order_id,
    "razorpay_order_id"
  );
  const paymentId = requireNonEmptyString(
    data.razorpay_payment_id,
    "razorpay_payment_id"
  );
  const signature = requireNonEmptyString(
    data.razorpay_signature,
    "razorpay_signature"
  );
  const credentials = getCredentials();
  if (
    !verifyPaymentSignature(
      razorpayOrderId,
      paymentId,
      signature,
      credentials.keySecret
    )
  ) {
    throw new HttpsError(
      "permission-denied",
      "Razorpay could not verify this payment."
    );
  }

  const draftRef = db.collection("online_order_drafts").doc(orderId);
  const placedOrderRef = db.collection("orders").doc(orderId);
  const draftSnapshot = await draftRef.get();
  const isDraft = draftSnapshot.exists;
  const orderRef = isDraft ? draftRef : placedOrderRef;
  const snapshot = isDraft ? draftSnapshot : await placedOrderRef.get();
  if (!snapshot.exists) {
    throw new HttpsError("not-found", "Order not found.");
  }
  const order = snapshot.data() || {};
  validatePendingOrder(order, uid);
  if (order.payment_status === "paid") {
    if (order.razorpay_payment_id !== paymentId) {
      throw new HttpsError(
        "already-exists",
        "This order has already been paid."
      );
    }
    return orderResponse(orderId, order);
  }
  const expectedAmount = amountInPaise(order.total);
  assertOrderPayment(order, razorpayOrderId, expectedAmount);

  let payment = await razorpayRequest({
    method: "GET",
    path: `/payments/${encodeURIComponent(paymentId)}`,
    credentials,
  });
  if (
    payment.id !== paymentId ||
    payment.order_id !== razorpayOrderId ||
    payment.amount !== expectedAmount ||
    payment.currency !== INR_CURRENCY
  ) {
    throw new HttpsError(
      "failed-precondition",
      "The payment amount or order does not match."
    );
  }
  if (payment.status === "authorized") {
    payment = await razorpayRequest({
      method: "POST",
      path: `/payments/${encodeURIComponent(paymentId)}/capture`,
      credentials,
      body: { amount: expectedAmount, currency: INR_CURRENCY },
    });
  }
  if (!isCapturedPaymentForOrder(
    payment,
    paymentId,
    razorpayOrderId,
    expectedAmount
  )) {
    throw new HttpsError(
      "failed-precondition",
      "The payment has not been captured. Please retry or contact support."
    );
  }

  await markOrderPaid({
    orderRef,
    orderId,
    isDraft,
    paymentId,
    razorpayOrderId,
    expectedAmount,
    uid,
    paymentMethod: payment.method,
  });
  const updated = await placedOrderRef.get();
  return orderResponse(orderId, updated.data() || {});
}

async function markOrderPaid({
  orderRef,
  orderId,
  isDraft = false,
  paymentId,
  razorpayOrderId,
  expectedAmount,
  uid,
  paymentMethod,
}) {
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(orderRef);
    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Order not found.");
    }
    const order = snapshot.data() || {};
    const placedOrderRef = db.collection("orders").doc(orderId);
    const placedOrderSnapshot = isDraft
      ? await transaction.get(placedOrderRef)
      : snapshot;
    if (order.customer_id !== uid) {
      throw new HttpsError("not-found", "Order not found.");
    }
    if (order.payment_status === "paid") {
      if (order.razorpay_payment_id === paymentId) return;
      throw new HttpsError(
        "already-exists",
        "This order has already been paid."
      );
    }
    validatePendingOrder(order, uid);
    assertOrderPayment(order, razorpayOrderId, expectedAmount);
    if (amountInPaise(order.total) !== expectedAmount) {
      throw new HttpsError(
        "failed-precondition",
        "The order amount changed while payment was processing."
      );
    }

    const paymentUpdates = {
      status: statusAfterPayment(order.status),
      payment_status: "paid",
      payment_method: "online",
      razorpay_payment_id: paymentId,
      razorpay_payment_method:
        typeof paymentMethod === "string" ? paymentMethod : null,
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    };
    if (isDraft) {
      if (placedOrderSnapshot.exists) {
        const placedOrder = placedOrderSnapshot.data() || {};
        if (
          placedOrder.payment_status === "paid" &&
          placedOrder.razorpay_payment_id === paymentId
        ) {
          transaction.update(orderRef, paymentUpdates);
          return;
        }
        throw new HttpsError(
          "already-exists",
          "An order already exists for this payment."
        );
      }

      transaction.create(placedOrderRef, {
        ...order,
        ...paymentUpdates,
        status: "pending",
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      });
    } else {
      transaction.update(orderRef, paymentUpdates);
    }
    if (isDraft) transaction.update(orderRef, paymentUpdates);
  });
}

async function razorpayWebhookHandler(request, response) {
  const webhookSecret = razorpayWebhookSecret.value().trim();
  if (!webhookSecret) {
    console.error("Razorpay webhook secret is not configured.");
    response.status(503).send("Webhook is not configured.");
    return;
  }
  const signature = request.get("X-Razorpay-Signature");
  if (!verifyWebhookSignature(request.rawBody, signature, webhookSecret)) {
    response.status(400).send("Invalid webhook signature.");
    return;
  }
  if (request.body?.event !== "payment.captured") {
    response.status(200).send("Event ignored.");
    return;
  }

  const payment = request.body?.payload?.payment?.entity;
  if (
    !payment ||
    typeof payment.id !== "string" ||
    typeof payment.order_id !== "string" ||
    payment.status !== "captured" ||
    payment.currency !== INR_CURRENCY ||
    !Number.isSafeInteger(payment.amount)
  ) {
    response.status(400).send("Invalid payment event.");
    return;
  }

  let matches = await db
    .collection("online_order_drafts")
    .where("razorpay_order_id", "==", payment.order_id)
    .limit(2)
    .get();
  let isDraft = true;
  if (matches.empty) {
    matches = await db
      .collection("orders")
      .where("razorpay_order_id", "==", payment.order_id)
      .limit(2)
      .get();
    isDraft = false;
  }
  if (matches.size !== 1) {
    console.error("Captured Razorpay payment has no unique matching order.", {
      razorpayOrderId: payment.order_id,
      matchCount: matches.size,
    });
    response.status(500).send("Order is not ready for payment reconciliation.");
    return;
  }

  const orderDoc = matches.docs[0];
  const order = orderDoc.data() || {};
  if (amountInPaise(order.total) !== payment.amount) {
    console.error("Captured Razorpay payment amount does not match order.", {
      orderId: orderDoc.id,
      paymentId: payment.id,
    });
    response.status(400).send("Payment amount does not match.");
    return;
  }
  try {
    await markOrderPaid({
      orderRef: orderDoc.ref,
      orderId: orderDoc.id,
      isDraft,
      paymentId: payment.id,
      razorpayOrderId: payment.order_id,
      expectedAmount: payment.amount,
      uid: order.customer_id,
      paymentMethod: payment.method,
    });
  } catch (error) {
    console.error("Could not reconcile captured Razorpay payment.", {
      orderId: orderDoc.id,
      paymentId: payment.id,
      error: error.message,
    });
    response.status(500).send("Payment reconciliation failed.");
    return;
  }
  response.status(200).send("Payment reconciled.");
}

exports.createRazorpayOrder = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    secrets: [razorpayKeyId, razorpayKeySecret],
  },
  createRazorpayOrderHandler
);
exports.verifyRazorpayPayment = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    secrets: [razorpayKeyId, razorpayKeySecret],
  },
  verifyRazorpayPaymentHandler
);
exports.razorpayWebhook = onRequest(
  {
    region: "us-central1",
    timeoutSeconds: 30,
    secrets: [razorpayWebhookSecret],
  },
  razorpayWebhookHandler
);

exports._private = {
  amountInPaise,
  isCapturedPaymentForOrder,
  paymentSignature,
  safeEqualHex,
  statusAfterPayment,
  verifyPaymentSignature,
  verifyWebhookSignature,
};
