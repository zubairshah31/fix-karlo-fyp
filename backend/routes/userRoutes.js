const express = require("express");
const router = express.Router();
const userController = require("../controllers/userController");
const authMiddleware = require("../middleware/authMiddleware");
const uploader = require("../utils/storage");

router.put(
    "/profile",
    authMiddleware,
    uploader,
    userController.updateProfile
);

router.delete("/:id", userController.deleteUser);

module.exports = router;
