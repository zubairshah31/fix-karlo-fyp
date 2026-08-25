const crypto = require('crypto');
const axios = require('axios');
const Booking = require('../models/Booking');

const MERCHANT_ID = "14833";
const SECURED_KEY = "rPcy4T7GQkSCFsHBLdn26s";
const GOPAYFAST_TOKEN_URL = "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/GetAccessToken";
const GOPAYFAST_CHECKOUT_URL = "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/PostTransaction";

exports.payfastInitiate = async (req, res) => {
    try {
        const { bookingId, amount } = req.query;

        if (!bookingId || !amount) {
            return res.status(400).send("Missing bookingId or amount");
        }

        const booking = await Booking.findById(bookingId).populate('customerId');
        if (!booking) {
            return res.status(404).send("Booking not found");
        }

        const deviceModel = booking.deviceDetails ? booking.deviceDetails.model : 'General Repair';
        const basketId = bookingId;
        const totalAmount = amount;
        const customerPhone = booking.customerId?.phone || "03000000000";
        const customerEmail = booking.customerId?.email || "customer@example.com";
        const orderDate = new Date().toISOString().replace('T', ' ').substring(0, 19); 

        // 1. Generate Access Token
        const tokenUrl = `${GOPAYFAST_TOKEN_URL}?MERCHANT_ID=${MERCHANT_ID}&SECURED_KEY=${SECURED_KEY}&TXNAMT=${totalAmount}&BASKET_ID=${basketId}`;
        const tokenResponse = await axios.get(tokenUrl);
        
        if (!tokenResponse.data || !tokenResponse.data.ACCESS_TOKEN) {
            throw new Error("Failed to generate GoPayFast Access Token");
        }
        
        const token = tokenResponse.data.ACCESS_TOKEN;

        // 2. Generate SHA256 Signature
        const signatureRaw = `${MERCHANT_ID}:${SECURED_KEY}:${totalAmount}:${basketId}`;
        const signature = crypto.createHash('sha256').update(signatureRaw).digest('hex');

        // 3. Prepare Redirect URLs (Double encoded to match PHP plugin behavior)
        const successUrl = encodeURIComponent(`https://fix-karlo-backend.onrender.com/api/payment/success?bookingId=${bookingId}`);
        const failureUrl = encodeURIComponent(`https://fix-karlo-backend.onrender.com/api/payment/cancel`);
        const checkoutUrl = encodeURIComponent(`https://fix-karlo-backend.onrender.com/api/payment/notify`);
        const txnDesc = encodeURIComponent(`Fix Karlo Booking: ${deviceModel}`);

        // 4. Render Auto-Submit HTML Form
        const html = `
        <!DOCTYPE html>
        <html>
        <head>
            <title>Redirecting to GoPayFast Pakistan...</title>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>
                body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; display: flex; justify-content: center; align-items: center; height: 100vh; background-color: #f4f7f6; margin: 0; }
                .loader-container { text-align: center; }
                .spinner { border: 4px solid #f3f3f3; border-top: 4px solid #00d084; border-radius: 50%; width: 40px; height: 40px; animation: spin 1s linear infinite; margin: 0 auto 15px auto; }
                @keyframes spin { 0% { transform: rotate(0deg); } 100% { transform: rotate(360deg); } }
                h3 { color: #1a2b4c; margin: 0; }
                p { color: #666; font-size: 14px; }
            </style>
        </head>
        <body onload="document.forms['payform'].submit()">
            <div class="loader-container">
                <div class="spinner"></div>
                <h3>Connecting to GoPayFast APPS...</h3>
                <p>Securing your payment session.</p>
            </div>
            
            <form id="payform" action="${GOPAYFAST_CHECKOUT_URL}" method="POST" style="display: none;">
                <input type="hidden" name="MERCHANT_ID" value="${MERCHANT_ID}">
                <input type="hidden" name="MERCHANT_NAME" value="Fix Karlo">
                <input type="hidden" name="TOKEN" value="${token}">
                <input type="hidden" name="PROCCODE" value="00">
                <input type="hidden" name="TXNAMT" value="${totalAmount}">
                <input type="hidden" name="CUSTOMER_MOBILE_NO" value="${customerPhone}">
                <input type="hidden" name="CUSTOMER_EMAIL_ADDRESS" value="${customerEmail}">
                <input type="hidden" name="SIGNATURE" value="${signature}">
                <input type="hidden" name="VERSION" value="WOOCOM-PAYFAST-PAYMENT-1.0">
                <input type="hidden" name="TXNDESC" value="${txnDesc}">
                <input type="hidden" name="SUCCESS_URL" value="${successUrl}">
                <input type="hidden" name="FAILURE_URL" value="${failureUrl}">
                <input type="hidden" name="BASKET_ID" value="${basketId}">
                <input type="hidden" name="ORDER_DATE" value="${orderDate}">
                <input type="hidden" name="CHECKOUT_URL" value="${checkoutUrl}">
                <input type="hidden" name="TRAN_TYPE" value="ECOMM_PURCHASE">
                <input type="hidden" name="STORE_ID" value="">
                <input type="hidden" name="CURRENCY_CODE" value="PKR">
            </form>
        </body>
        </html>
        `;

        res.status(200).send(html);

    } catch (error) {
        console.error("GoPayFast Initiate Error:", error);
        res.status(500).send("Error initiating payment");
    }
};

exports.paymentSuccess = async (req, res) => {
    try {
        const { bookingId } = req.query;
        if (bookingId) {
            const booking = await Booking.findById(bookingId);
            if (booking) {
                booking.status = 'Completed';
                await booking.save();
            }
        }
    } catch (e) {
        console.error("Payment Success Webhook Error:", e);
    }

    res.send(`
    <!DOCTYPE html>
    <html>
      <body>
         <h1 id="success_flag">PAYMENT_SUCCESS</h1>
         <p>Your payment was successful and your job is now Active!</p>
         <p>You can close this window.</p>
      </body>
    </html>
    `);
};

exports.paymentCancel = (req, res) => {
    res.send(`
    <!DOCTYPE html>
    <html>
      <body>
         <h1 id="cancel_flag">PAYMENT_CANCELLED</h1>
         <p>You can close this window.</p>
      </body>
    </html>
    `);
};
