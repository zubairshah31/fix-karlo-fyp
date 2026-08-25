const mongoose = require("mongoose");

const userSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      required: true,
      trim: true,
    },
    fcmToken: {
      type: String,
      default: null,
    },
    email: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
    },
    phone: {
      type: String,
      required: true,
      unique: true,
      trim: true,
    },
    passwordHash: {
      type: String,
      required: true,
    },
    emailVerificationToken: {
      type: String,
      default: null,
    },
    emailVerificationExpires: {
      type: Date,
      default: null,
    },
    role: {
      type: String,
      required: true,
      enum: ["customer", "technician", "admin"],
      default: "customer",
    },
    verificationStatus: {
      type: String,
      enum: ["Pending", "Approved", "Rejected", "None"], 
      default: "None",
    },
    techType: {
      type: String, 
      default: null,
    },
    status: {
      type: String,
      required: true,
      enum: [
        "pending_email_verification",
        "active",
        "pending_verification",
        "pending_admin_review",
        "rejected",
        "suspended",
      ],
      default: "pending_email_verification",
    },
    cnicNumber: {
      type: String,
      unique: true,
      sparse: true, 
      trim: true,
    },
    cnicFrontUrl: {
      type: String,
      default: null,
    },
    cnicBackUrl: {
      type: String,
      default: null,
    },
    selfieWithDateUrl: {
      type: String,
      default: null,
    },
    proofOfLegitimacyType: {
      type: String,
      default: null,
    },
    proof_shopStorefrontUrl: {
      type: String,
      default: null,
    },
    proof_shopBillUrl: {
      type: String,
      default: null,
    },

    proof_bizCardOrLetterUrl: {
      type: String,
      default: null,
    },

    proof_diplomaUrl: {
      type: String,
      default: null,
    },

    proof_workMediaUrls: {
      type: [String],
      default: [],
    },
    profilePicUrl: {
      type: String,
      default: null,
    },
    bio: {
      type: String,
      default: "",
    },
    skills: {
      type: [
        {
          name: { type: String, required: true },
          price: { type: Number, required: true, min: [0, "Price cannot be negative"] },
          ratingSum: { type: Number, default: 0 },
          reviewCount: { type: Number, default: 0 },
          averageRating: { type: Number, default: 0 },
        },
      ],
      default: [],
    },
    experience: {
      type: String, 
      default: "",
    },
    serviceCharges: {
      type: Number, // Fixed service charge
      default: 0,
      min: [0, "Service charges cannot be negative"]
    },
    averageRating: {
      type: Number,
      default: 0,
    },
    totalReviews: {
      type: Number,
      default: 0,
    },
    isAvailable: {
      type: Boolean,
      default: true, 
    },
    availableTimeSlots: {
      type: [String],
      default: [],
    },
    passwordResetToken: {
      type: String,
      default: null,
    },
    passwordResetExpires: {
      type: Date,
      default: null,
    },
    is2FAEnabled: {
      type: Boolean,
      default: false,
    },
    twoFactorCode: {
      type: String,
      default: null,
    },
    twoFactorCodeExpires: {
      type: Date,
      default: null,
    },
    refreshTokens: [String],
    trusted2FADevices: [String],
    selfieWithDateUrl: {
      type: String,
      default: null,
    },
    proofOfLegitimacyType: {
      type: String,
      default: null,
    },
    proofOfLegitimacyUrl: {
      type: String,
      default: null,
    },
    currentLocation: {
      lat: { type: Number, default: null },
      lng: { type: Number, default: null },
    },
  },
  {
    timestamps: true,
  }
);

const User = mongoose.model("User", userSchema);

module.exports = User;