const Dispute = require("../models/Dispute");
const Booking = require("../models/Booking");

exports.createDispute = async (req, res) => {
    try {
        const { bookingId, reason, description } = req.body;
        const userId = req.user.userId;

        const booking = await Booking.findById(bookingId);
        if (!booking) {
            return res.status(404).json({ message: "Booking not found" });
        }

        // Determine if user is Customer or Technician for this booking
        let openedBy = "";
        if (booking.customerId.toString() === userId) {
            openedBy = "Customer";
        } else if (booking.techId && booking.techId.toString() === userId) {
            openedBy = "Technician";
        } else {
            return res.status(403).json({ message: "Not authorized to dispute this booking" });
        }

        // Prevent Duplicate Disputes for the same booking
        const existingDispute = await Dispute.findOne({ bookingId });
        if (existingDispute) {
            return res.status(400).json({ message: "A dispute is already open for this booking." });
        }

        const dispute = new Dispute({
            bookingId,
            customerId: booking.customerId,
            techId: booking.techId,
            openedBy,
            reason,
            description
        });

        await dispute.save();
        res.status(201).json({ message: "Dispute opened successfully", dispute });
    } catch (error) {
        console.error("Create Dispute Error:", error);
        res.status(500).json({ message: "Failed to create dispute" });
    }
};

exports.getAllDisputes = async (req, res) => {
    try {
        const disputes = await Dispute.find()
            .populate("customerId", "name email phone")
            .populate("techId", "name email phone")
            .populate("bookingId", "selectedService.name status price")
            .sort({ createdAt: -1 });

        res.json(disputes);
    } catch (error) {
        console.error("Get Disputes Error:", error);
        res.status(500).json({ message: "Failed to get disputes" });
    }
};

exports.resolveDispute = async (req, res) => {
    try {
        const { id } = req.params;
        const { status, adminNotes } = req.body;

        const dispute = await Dispute.findById(id);
        if (!dispute) {
            return res.status(404).json({ message: "Dispute not found" });
        }

        dispute.status = status;
        if (adminNotes) {
            dispute.adminNotes = adminNotes;
        }

        await dispute.save();
        res.json({ message: "Dispute updated successfully", dispute });
    } catch (error) {
        console.error("Resolve Dispute Error:", error);
        res.status(500).json({ message: "Failed to resolve dispute" });
    }
};
