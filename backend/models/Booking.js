const mongoose = require("mongoose");

const bookingSchema = new mongoose.Schema(
    {
        customerId: {
            type: mongoose.Schema.Types.ObjectId,
            ref: "User",
            required: true,
        },
        techId: {
            type: mongoose.Schema.Types.ObjectId,
            ref: "User",
            required: true,
        },
        deviceModel: {
            type: String,
            required: true,
        },
        issueDescription: {
            type: String,
            required: true,
        },
        status: {
            type: String,
            enum: ["Pending", "Awaiting Payment", "Awaiting Final Payment", "Active", "On Way", "Completed", "Rejected", "Cancelled"],
            default: "Pending",
        },
        paymentMethod: {
            type: String,
            default: "Cash"
        },
        selectedService: {
            name: String,
            price: Number,
        },
        scheduledDate: {
            type: Date,
            required: true,
        },
        address: {
            type: String,
            required: true,
        },
        price: {
            type: Number,
            required: true,
        },
        additionalCharges: [
            {
                amount: Number,
                reason: String,
                timestamp: { type: Date, default: Date.now }
            }
        ],
        lastMessage: {
            type: String,
            default: ""
        },
        lastMessageAt: {
            type: Date
        },
        destinationLocation: {
            lat: { type: Number, default: null },
            lng: { type: Number, default: null },
        },
    },
    {
        timestamps: true,
    }
);

const Booking = mongoose.model("Booking", bookingSchema);

module.exports = Booking;
