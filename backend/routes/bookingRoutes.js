const express = require("express");
const router = express.Router();
const bookingController = require("../controllers/bookingController");
const authMiddleware = require("../middleware/authMiddleware");


router.post("/", authMiddleware, bookingController.createBooking);


router.get("/technician", authMiddleware, bookingController.getTechnicianBookings);


router.get("/customer", authMiddleware, bookingController.getCustomerBookings);


router.get("/:bookingId", authMiddleware, bookingController.getBookingById);


router.patch("/:bookingId/status", authMiddleware, bookingController.updateBookingStatus);

module.exports = router;
