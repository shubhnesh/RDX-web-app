# Razorpay setup

Razorpay credentials must only be stored in Firebase Secret Manager. Never put
the key secret in Flutter, source control, or `google-services.json`.

From the `rdx-functions` directory, set the API key ID and API key secret from
the Razorpay Dashboard:

```powershell
firebase functions:secrets:set RAZORPAY_KEY_ID
firebase functions:secrets:set RAZORPAY_KEY_SECRET
firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET
```

Use the live keys for production and test keys for a test Firebase project.
Deploy the payment callables and the order-status guard:

```powershell
firebase deploy --only functions:createRazorpayOrder,functions:verifyRazorpayPayment,functions:razorpayWebhook,functions:updateOrderStatus
```

The app must also be built with `razorpay_flutter` for Android or iOS. The
Razorpay Flutter SDK does not provide web checkout; Cash on Delivery remains
available on unsupported platforms.

In the Razorpay Dashboard, configure the deployed `razorpayWebhook` HTTPS
function URL and subscribe to the `payment.captured` event. Use the same
webhook secret that was stored above.

The server creates the Razorpay order using the total stored by the trusted
`createUserOrder` callable, verifies the callback signature, checks the payment
against Razorpay's API, and only then marks the order paid. The signed webhook
also confirms captured payments if the app closes before its callback completes.
