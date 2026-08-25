const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const User = require("../models/User");
const crypto = require("crypto");
const sendEmail = require("../utils/email");
const { createPasswordResetTemplate } = require("../utils/emailTemplate");

const generateTokens = (user) => {
  const accessToken = jwt.sign(
    { userId: user._id, role: user.role },
    process.env.JWT_ACCESS_SECRET,
    { expiresIn: process.env.JWT_ACCESS_EXPIRES_IN }
  );

  const refreshToken = jwt.sign(
    { userId: user._id },
    process.env.JWT_REFRESH_SECRET,
    { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN }
  );

  user.refreshTokens.push(refreshToken);

  return { accessToken, refreshToken };
};

function generateNumericCode(length) {
  return Math.floor(
    Math.pow(10, length - 1) +
    Math.random() * (Math.pow(10, length) - Math.pow(10, length - 1) - 1)
  ).toString();
}

const createVerificationTemplate = (name, verificationURL, token) => {
  const timestamp = new Date().getTime();
  return `
        <div style="font-family: Arial, sans-serif; line-height: 1.6; max-width: 600px; margin: 0 auto; padding: 20px; border: 1px solid #ddd; border-radius: 10px;">
            <h2 style="color: #007aff;">Verify Your Email</h2>
            <p>Hi ${name},</p>
            <p>Use the following code in the Fix Karlo app to complete your signup:</p>
            <p style="font-size: 32px; font-weight: bold; letter-spacing: 5px; color: #333; background: #f4f4f4; padding: 15px; text-align: center; border-radius: 5px;">${token}</p>
            <p>Or click the button below to verify automatically in the app:</p>
            <a href="${verificationURL}" style="display: inline-block; background-color: #007aff; color: white; padding: 12px 24px; text-decoration: none; border-radius: 5px; font-weight: bold;">Verify Account</a>
            <p style="margin-top: 20px; color: #777; font-size: 12px;">This code expires in 1 hour.</p>
            <span style="display:none; color:white; font-size:1px;">${timestamp}</span>
        </div>
    `;
};

exports.signup = async (req, res) => {
  try {
    const { name, email, password, role, phone, cnicNumber } = req.body;
    if (!name || !email || !password || !role || !phone) {
      return res
        .status(400)
        .json({ message: "Please provide all required fields." });
    }




    if (role === 'technician' && !cnicNumber) {
      return res.status(400).json({ message: "CNIC Number is required for technicians." });
    }

    const phoneRegex = /^03\d{9}$/;
    if (!phoneRegex.test(phone)) {
      return res
        .status(400)
        .json({ message: "Phone number must be 11 digits and start with 03." });
    }

    const passwordRegex = /^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z\d]).{8,}$/;
    if (!passwordRegex.test(password)) {
      return res.status(400).json({
        message:
          "Password must be 8+ characters and include at least one letter, one number, and one special character.",
      });
    }

    const existingUser = await User.findOne({ email: email });
    if (existingUser) {
      if (existingUser.status === 'pending_email_verification') {
        
        await User.findByIdAndDelete(existingUser._id);
      } else {
        return res.status(400).json({ message: "Email already in use." });
      }
    }
    if (await User.findOne({ phone: phone })) {
      return res.status(400).json({ message: "Phone number already in use." });
    }

    const salt = await bcrypt.genSalt(10);
    const passwordHash = await bcrypt.hash(password, salt);

    const newUser = new User({
      name,
      email,
      phone,
      passwordHash,
      role,
      cnicNumber: cnicNumber || undefined,
      status: "pending_email_verification",
    });

    const verificationToken = Math.floor(100000 + Math.random() * 900000).toString();

    newUser.emailVerificationToken = crypto
      .createHash("sha256")
      .update(verificationToken)
      .digest("hex");
    newUser.emailVerificationExpires = Date.now() + 60 * 60 * 1000;
    await newUser.save();

    const verificationURL = `${req.protocol}://${req.get('host')}/api/auth/verify-redirect/${verificationToken}`;
    const emailHtml = createVerificationTemplate(newUser.name, verificationURL, verificationToken);

    await sendEmail({
      email: newUser.email,
      subject: "Verify Your Fix Karlo Account",
      html: emailHtml,
    });

    res.status(201).json({
      message:
        "Registration successful! Please check your email to verify your account.",
    });
  } catch (error) {
    console.error("Signup Error:", error);
    res.status(500).json({ message: "Server error during registration." });
  }
};

exports.getMe = async (req, res) => {
  try {
    const user = await User.findById(req.user.userId).select("-passwordHash");
    if (!user) return res.status(404).json({ message: "User not found" });
    res.json(user);
  } catch (error) {
    console.error("Get Me Error:", error);
    res.status(500).json({ message: "Server error" });
  }
};

exports.signin = async (req, res) => {
  try {
    const { email, password, trustedDeviceToken } = req.body;

    if (!email || !password) {
      return res
        .status(400)
        .json({ message: "Please provide email and password." });
    }

    const user = await User.findOne({ email: email });
    if (!user) {
      return res.status(401).json({ message: "Invalid email or password." });
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return res.status(401).json({ message: "Invalid email or password." });
    }

    if (user.status === "pending_email_verification") {
      return res.status(403).json({
        status: user.status,
        message:
          "Please verify your email address before logging in. Check your inbox for a verification link.",
      });
    }

    if (user.status === "suspended" || user.status === "rejected") {
      return res.status(403).json({
        message: `Account status: ${user.status}. Access denied.`,
        status: user.status,
      });
    }

    if (user.is2FAEnabled) {
      if (
        trustedDeviceToken &&
        user.trusted2FADevices.includes(trustedDeviceToken)
      ) {
        const { accessToken, refreshToken } = generateTokens(user);
        await user.save({ validateBeforeSave: false });

        return res.status(200).json({
          message: "Login successful (Trusted Device)",
          token: accessToken,
          refreshToken: refreshToken,
          trustedDeviceToken: trustedDeviceToken,
          user: {
            userId: user._id,
            name: user.name,
            email: user.email,
            phone: user.phone,
            role: user.role,
            status: user.status,
          },
        });
      }

      const twoFactorCode = generateNumericCode(6);
      const expires = Date.now() + 5 * 60 * 1000;

      user.twoFactorCode = twoFactorCode;
      user.twoFactorCodeExpires = new Date(expires);
      await user.save({ validateBeforeSave: false });

      const textMessage = `Your Fix Karlo verification code is: ${twoFactorCode}\nThis code is valid for 5 minutes.`;
      const htmlMessage = `
    <div style="font-family: Arial, sans-serif; line-height: 1.6;">
        <h2>Fix Karlo Verification</h2>
        <p>Your 2-step verification code is:</p>
        <p style="font-size: 24px; font-weight: bold; letter-spacing: 2px;">${twoFactorCode}</p>
        <p>This code is valid for 5 minutes.</p>
    </div>
`;

      await sendEmail({
        email: user.email,
        subject: "Your 2-Step Verification Code",
        text: textMessage,
        html: htmlMessage,
      });

      return res.status(202).json({
        status: "2fa_required",
        message: `A verification code has been sent to ${user.email}.`,
      });
    }

    const { accessToken, refreshToken } = generateTokens(user, true);
    await user.save({ validateBeforeSave: false });

    res.status(200).json({
      message: "Login successful!",
      token: accessToken,
      refreshToken: refreshToken,
      user: {
        userId: user._id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        role: user.role,
        status: user.status,
      },
    });
  } catch (error) {
    console.error("Signin Error:", error);
    res.status(500).json({ message: "Server error during login." });
  }
};

exports.forgotPassword = async (req, res) => {
  try {
    const user = await User.findOne({ email: req.body.email });
    if (!user) {
      return res.status(200).json({
        message:
          "If an account with that email exists, a password reset link has been sent.",
      });
    }

    const resetToken = generateNumericCode(6);

    user.passwordResetToken = crypto
      .createHash("sha256")
      .update(resetToken)
      .digest("hex");
    user.passwordResetExpires = Date.now() + 10 * 60 * 1000;

    await user.save({ validateBeforeSave: false });

    const message = `
      <div style="font-family: Arial, sans-serif;">
        <h2>Reset Your Password</h2>
        <p>Use the following 6-digit code inside the Fix Karlo app to reset your password:</p>
        <p style="font-size: 32px; font-weight: bold; letter-spacing: 5px; color: #333; background: #f4f4f4; padding: 15px; text-align: center; border-radius: 5px;">${resetToken}</p>
        <p>This code is valid for 10 minutes.</p>
      </div>
    `;

    await sendEmail({
      email: user.email,
      subject: "Your Fix Karlo Password Reset Link",
      html: message,
    });

    res.status(200).json({
      message:
        "If an account with that email exists, a password reset link has been sent.",
    });
  } catch (error) {
    console.error("Forgot Password Error:", error);
    if (req.body.email) {
      const userWithError = await User.findOne({ email: req.body.email });
      if (userWithError) {
        userWithError.passwordResetToken = undefined;
        userWithError.passwordResetExpires = undefined;
        await userWithError.save({ validateBeforeSave: false });
      }
    }
    res
      .status(500)
      .json({ message: "Error processing forgot password request." });
  }
};

exports.resetPassword = async (req, res) => {
  try {
    const unhashedToken = req.params.token;
    const hashedToken = crypto
      .createHash("sha256")
      .update(unhashedToken)
      .digest("hex");

    const user = await User.findOne({
      passwordResetToken: hashedToken,
      passwordResetExpires: { $gt: Date.now() },
    });

    if (!user) {
      return res
        .status(400)
        .json({ message: "Token is invalid or has expired." });
    }

    const { password } = req.body;
    if (!password) {
      return res
        .status(400)
        .json({ message: "Please provide a new password." });
    }

    const isSamePassword = await bcrypt.compare(password, user.passwordHash);
    if (isSamePassword) {
      return res
        .status(400)
        .json({
          message: "New password cannot be the same as your old password.",
        });
    }

    const passwordRegex = /^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z\d]).{8,}$/;
    if (!passwordRegex.test(password)) {
      return res
        .status(400)
        .json({
          message:
            "Password must be 8+ chars and include a letter, number, and special character.",
        });
    }

    const salt = await bcrypt.genSalt(10);
    user.passwordHash = await bcrypt.hash(password, salt);

    user.passwordResetToken = undefined;
    user.passwordResetExpires = undefined;
    await user.save();

    const payload = { userId: user._id, role: user.role };
    const secret = process.env.JWT_SECRET || "yourFallbackSecretKey";
    const options = { expiresIn: "1d" };
    const token = jwt.sign(payload, secret, options);

    res
      .status(200)
      .json({ message: "Password reset successful!", token: token });
  } catch (error) {
    console.error("Reset Password Error:", error);
    res.status(500).json({ message: "Error resetting password." });
  }
};

exports.verifyEmail = async (req, res) => {
    try {
      const unhashedToken = req.params.token;
      const hashedToken = crypto
        .createHash("sha256")
        .update(unhashedToken)
        .digest("hex");
  
      const user = await User.findOne({
        emailVerificationToken: hashedToken,
        emailVerificationExpires: { $gt: Date.now() },
      });
  
      if (!user) {
        return res.status(400).json({ message: "This verification code is invalid or has expired." });
      }
  
      user.status = user.role === "technician" ? "pending_verification" : "active";
      user.emailVerificationToken = undefined;
      user.emailVerificationExpires = undefined;
      await user.save();
  
      res.status(200).json({ message: "Email successfully verified!" });
    } catch (error) {
      console.error("Email Verification Error:", error);
      res.status(500).json({ message: "Server Error" });
    }
  };

exports.verifyEmailRedirect = (req, res) => {
  const token = req.params.token;
  res.send(`
      <html>
      <head>
          <script>
              window.location.href = "fixkarlo://verify-email/${token}";
          </script>
      </head>
      <body style="font-family: Arial, sans-serif; text-align: center; padding: 50px;">
          <h2>Redirecting to Fix Karlo app...</h2>
          <p>If you are not automatically redirected, <a href="fixkarlo://verify-email/${token}" style="color: #007aff; text-decoration: none; font-weight: bold;">Click Here</a></p>
      </body>
      </html>
  `);
};

exports.refreshToken = async (req, res) => {
  try {
    const { token } = req.body;
    if (!token) {
      return res.status(401).json({ message: "No refresh token provided." });
    }

    const decoded = jwt.verify(token, process.env.JWT_REFRESH_SECRET);
    const user = await User.findById(decoded.userId);

    if (!user || !user.refreshTokens.includes(token)) {
      return res
        .status(403)
        .json({ message: "Refresh token is invalid or has been revoked." });
    }

    const newAccessToken = jwt.sign(
      { userId: user._id, role: user.role },
      process.env.JWT_ACCESS_SECRET,
      { expiresIn: process.env.JWT_ACCESS_EXPIRES_IN }
    );

    res.status(200).json({ token: newAccessToken });
  } catch (error) {
    console.error("Refresh Token Error:", error);
    res.status(403).json({
      message: "Refresh token is invalid or expired. Please log in again.",
    });
  }
};

exports.verify2FA = async (req, res) => {
  try {
    const { email, twoFactorCode, rememberDevice } = req.body;

    if (!email || !twoFactorCode) {
      return res
        .status(400)
        .json({ message: "Please provide email and 2FA code." });
    }

    const user = await User.findOne({
      email: email,
      twoFactorCode: twoFactorCode,
      twoFactorCodeExpires: { $gt: Date.now() },
    });

    if (!user) {
      return res
        .status(401)
        .json({ message: "Invalid or expired verification code." });
    }

    user.twoFactorCode = undefined;
    user.twoFactorCodeExpires = undefined;

    const { accessToken, refreshToken } = generateTokens(user);

    let trustedDeviceToken = null;
    if (rememberDevice) {
      trustedDeviceToken = crypto.randomBytes(32).toString("hex");
      user.trusted2FADevices.push(trustedDeviceToken);
    }

    await user.save({ validateBeforeSave: false });

    res.status(200).json({
      message: "Login successful!",
      token: accessToken,
      refreshToken: refreshToken,
      trustedDeviceToken: trustedDeviceToken,
      user: {
        userId: user._id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        role: user.role,
        status: user.status,
      },
    });
  } catch (error) {
    console.error("Verify 2FA Error:", error);
    res.status(500).json({ message: "Server error during 2FA verification." });
  }
};

exports.logout = async (req, res) => {
  try {
    const { refreshToken } = req.body;
    if (!refreshToken) {
      return res.status(400).json({ message: "Refresh token is required." });
    }

    const decoded = jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
    const user = await User.findById(decoded.userId);

    if (user) {
      user.refreshTokens = user.refreshTokens.filter((t) => t !== refreshToken);
      user.fcmToken = undefined;
      await user.save({ validateBeforeSave: false });
    }

    res.status(200).json({ message: "Logout successful." });
  } catch (error) {
    res.status(200).json({ message: "Logout successful." });
  }
};

exports.resend2FACode = async (req, res) => {
  try {
    const { email } = req.body;
    if (!email) {
      return res.status(400).json({ message: "Email is required." });
    }

    const user = await User.findOne({ email: email });
    if (!user) {
      return res.status(400).json({ message: "User not found." });
    }

    const twoFactorCode = generateNumericCode(6);
    const expires = Date.now() + 5 * 60 * 1000;

    user.twoFactorCode = twoFactorCode;
    user.twoFactorCodeExpires = new Date(expires);
    await user.save({ validateBeforeSave: false });

    const message = `Your new Fix Karlo verification code is: ${twoFactorCode}\nThis code is valid for 5 minutes.`;
    await sendEmail({
      email: user.email,
      subject: "Your 2-Step Verification Code (Resend)",
      text: message,
    });

    res
      .status(200)
      .json({ message: `A new code has been sent to ${user.email}.` });
  } catch (error) {
    console.error("Resend 2FA Error:", error);
    res.status(500).json({ message: "Error resending code." });
  }
};

exports.resendVerificationEmail = async (req, res) => {
  try {
    const { email } = req.body;
    if (!email) {
      return res.status(400).json({ message: "Email is required." });
    }

    const user = await User.findOne({ email });
    if (!user) {
      return res.status(404).json({ message: "User not found." });
    }

    if (user.status !== "pending_email_verification") {
      return res.status(400).json({ message: "Account is already verified or not in pending state." });
    }

    
    const verificationToken = Math.floor(100000 + Math.random() * 900000).toString();

    user.emailVerificationToken = crypto
      .createHash("sha256")
      .update(verificationToken)
      .digest("hex");
    user.emailVerificationExpires = Date.now() + 60 * 60 * 1000;
    await user.save({ validateBeforeSave: false });

    const verificationURL = `${req.protocol}://${req.get('host')}/api/auth/verify-redirect/${verificationToken}`;
    const emailHtml = createVerificationTemplate(user.name, verificationURL, verificationToken);

    await sendEmail({
      email: user.email,
      subject: "Verify Your Fix Karlo Account (Resend)",
      html: emailHtml,
    });

    res.status(200).json({ message: `Verification email resent to ${email}.` });
  } catch (error) {
    console.error("Resend Verification Error:", error);
    res.status(500).json({ message: "Failed to resend verification email." });
  }
};

exports.updateFcmToken = async (req, res) => {
  try {
    const { fcmToken } = req.body;
    if (!fcmToken) {
      return res.status(400).json({ message: "fcmToken is required." });
    }

    const user = await User.findById(req.user.userId);
    if (!user) {
      return res.status(404).json({ message: "User not found." });
    }

    
    await User.updateMany(
      { fcmToken: fcmToken, _id: { $ne: req.user.userId } },
      { $unset: { fcmToken: 1 } }
    );

    user.fcmToken = fcmToken;
    await user.save();

    res.status(200).json({ message: "FCM Token updated successfully." });
  } catch (error) {
    console.error("Update FCM Token Error:", error);
    res.status(500).json({ message: "Failed to update FCM token." });
  }
};