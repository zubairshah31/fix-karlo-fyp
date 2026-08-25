const express = require("express");
const router = express.Router();
const authController = require("../controllers/authController");
const authMiddleware = require("../middleware/authMiddleware");

router.post("/signup", authController.signup);

router.post("/signin", authController.signin);

router.post("/forgot-password", authController.forgotPassword);

router.patch("/reset-password/:token", authController.resetPassword);

router.get("/verify/:token", authController.verifyEmail);
router.get("/verify-redirect/:token", authController.verifyEmailRedirect);

router.post("/verify-2fa", authController.verify2FA);
router.post("/resend-verification", authController.resendVerificationEmail);

router.post("/resend-2fa-code", authController.resend2FACode);

router.post("/refresh-token", authController.refreshToken);

router.post("/logout", authController.logout);

router.get("/me", authMiddleware, authController.getMe);

router.post("/update-fcm-token", authMiddleware, authController.updateFcmToken);

module.exports = router;
