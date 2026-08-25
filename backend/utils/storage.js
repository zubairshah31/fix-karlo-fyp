const multer = require("multer");
const { CloudinaryStorage } = require("multer-storage-cloudinary");
const cloudinary = require("cloudinary").v2;
require("dotenv").config();


cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

const storage = new CloudinaryStorage({
  cloudinary: cloudinary,
  params: {
    folder: "fix_karlo_uploads",
    allowed_formats: ["jpg", "jpeg", "png", "webp", "pdf", "mp4", "mov", "avi"],
    resource_type: "auto",
    public_id: (req, file) => {
      
      const uniqueSuffix = Date.now() + "-" + Math.round(Math.random() * 1e9);
      const userId = req.user ? req.user.userId : "guest";
      return `${userId}_${file.fieldname}_${uniqueSuffix}`;
    },
  },
});

const upload = multer({
  storage: storage,
}).fields([
  { name: "cnicFront", maxCount: 1 },
  { name: "cnicBack", maxCount: 1 },
  { name: "selfieWithDate", maxCount: 1 },
  { name: "proof_shopStorefront", maxCount: 1 },
  { name: "proof_shopBill", maxCount: 1 },
  { name: "proof_bizCardOrLetter", maxCount: 1 },
  { name: "proof_diploma", maxCount: 1 },
  { name: "proof_workMedia", maxCount: 5 },
  { name: "profilePicture", maxCount: 1 },
]);

module.exports = upload;