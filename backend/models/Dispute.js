const mongoose = require("mongoose");

const disputeSchema = new mongoose.Schema(
    {
        bookingId: {
            type: mongoose.Schema.Types.ObjectId,
            ref: "Booking",
            required: true,
        },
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
        openedBy: {
            type: String,
            enum: ["Customer", "Technician"],
            default: "Customer",
        },
        reason: {
            type: String,
            required: true,
        },
        description: {
            type: String,
            required: true,
        },
        status: {
            type: String,
            enum: ["Open", "Resolved", "Dismissed"],
            default: "Open",
        },
        adminNotes: {
            type: String,
            default: "",
        }
    },
    {
        timestamps: true,
    }
);

const Dispute = mongoose.model("Dispute", disputeSchema);

module.exports = Dispute;
