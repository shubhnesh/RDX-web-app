# Razorpay setup

The customer app creates and verifies Razorpay orders through authenticated
Firebase callable functions. The Razorpay key secret is only available to
Cloud Functions; do not add either key to Flutter source or commit credentials.

1. Create or select your Razorpay account and copy its **Key ID** and **Key
   Secret** from the Razorpay dashboard. Use test credentials for development.
2. Store the credentials in Firebase Secret Manager:

   ```powershell
   firebase functions:secrets:set RAZORPAY_KEY_ID
   firebase functions:secrets:set RAZORPAY_KEY_SECRET
   firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET
   ```

   Enter the value when prompted. The webhook secret is a separate value
   configured when adding the webhook in Razorpay.
3. Deploy the payment functions:

   ```powershell
   firebase deploy --only functions:createRazorpayOrder,functions:verifyRazorpayPayment,functions:razorpayWebhook
   ```

4. In the Razorpay dashboard, add a webhook pointing to:

   ```text
   https://us-central1-PROJECT_ID.cloudfunctions.net/razorpayWebhook
   ```

   Replace `PROJECT_ID` with the Firebase project ID. Subscribe to
   `payment.captured` and use the exact webhook secret saved above.
5. Test a complete checkout using Razorpay test credentials before saving live
   credentials and deploying to production.

The webhook handles payment confirmation if the customer closes the app before
the callable verification response reaches the device. Both the callable and
webhook verify the amount and Razorpay order before marking an order paid.
