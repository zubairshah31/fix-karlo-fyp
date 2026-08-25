const express = require("express");
const router = express.Router();
const technicianController = require("../controllers/technicianController");
const authMiddleware = require("../middleware/authMiddleware");
const uploader = require("../utils/storage");

router.post(
  "/submit-verification",
  authMiddleware,
  uploader,
  technicianController.submitVerification
);

router.get("/verified", technicianController.getVerifiedTechnicians);
router.get("/pending", technicianController.getPendingTechnicians);
router.patch("/approve/:id", technicianController.approveTechnician);
router.patch("/reject/:id", technicianController.rejectTechnician);

router.put("/profile", authMiddleware, uploader, technicianController.updateProfile);

module.exports = router;
