"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp({ projectId: "rdx-razorpay-test" });
}

const {
  amountInPaise,
  isCapturedPaymentForOrder,
  paymentSignature,
  statusAfterPayment,
  verifyPaymentSignature,
  verifyWebhookSignature,
} = require("./razorpay")._private;

test("converts order totals to exact INR paise", () => {
  assert.equal(amountInPaise(123.45), 12345);
  assert.equal(amountInPaise(0.01), 1);
});

test("rejects invalid order totals", () => {
  for (const total of [0, -1, Number.NaN, Number.POSITIVE_INFINITY]) {
    assert.throws(() => amountInPaise(total), {
      code: "failed-precondition",
    });
  }
});

test("online orders become pending only after payment succeeds", () => {
  assert.equal(statusAfterPayment("payment_pending"), "pending");
  assert.equal(statusAfterPayment("pending"), "pending");
});

test("only the matching captured payment can confirm an online order", () => {
  const payment = {
    id: "pay_123",
    order_id: "order_123",
    status: "captured",
    amount: 12345,
    currency: "INR",
  };
  assert.equal(
    isCapturedPaymentForOrder(payment, "pay_123", "order_123", 12345),
    true
  );
  assert.equal(
    isCapturedPaymentForOrder(
      { ...payment, status: "failed" },
      "pay_123",
      "order_123",
      12345
    ),
    false
  );
  assert.equal(
    isCapturedPaymentForOrder(payment, "pay_other", "order_123", 12345),
    false
  );
  assert.equal(
    isCapturedPaymentForOrder(payment, "pay_123", "order_other", 12345),
    false
  );
});

test("verifies Razorpay payment signatures and rejects altered details", () => {
  const signature = paymentSignature(
    "order_123",
    "pay_456",
    "test-key-secret"
  );
  assert.equal(
    verifyPaymentSignature(
      "order_123",
      "pay_456",
      signature,
      "test-key-secret"
    ),
    true
  );
  assert.equal(
    verifyPaymentSignature(
      "order_123",
      "pay_changed",
      signature,
      "test-key-secret"
    ),
    false
  );
  assert.equal(
    verifyPaymentSignature("order_123", "pay_456", "bad-signature", "secret"),
    false
  );
});

test("verifies webhook signatures against the original request body", () => {
  const rawBody = Buffer.from('{"event":"payment.captured"}');
  const signature = crypto
    .createHmac("sha256", "webhook-secret")
    .update(rawBody)
    .digest("hex");

  assert.equal(
    verifyWebhookSignature(rawBody, signature, "webhook-secret"),
    true
  );
  assert.equal(
    verifyWebhookSignature(
      Buffer.from('{"event":"payment.failed"}'),
      signature,
      "webhook-secret"
    ),
    false
  );
});
