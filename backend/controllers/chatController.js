const Message = require('../models/Message');
const Booking = require('../models/Booking');
const notifController = require('./notificationController');

exports.sendMessage = async (req, res) => {
    try {
        const { bookingId, text, type, imageUrl, amount, proposedTime } = req.body;
        const senderId = req.user.userId;

        const message = new Message({
            bookingId,
            senderId,
            text,
            type,
            imageUrl,
            amount,
            proposedTime
        });

        await message.save();

        const booking = await Booking.findById(bookingId);
        if (booking) {
            
            booking.lastMessage = type === 'text' ? text : `[${type}]`;
            booking.lastMessageAt = new Date();
            await booking.save();

            
            const recipientId = booking.customerId.toString() === senderId
                ? booking.techId
                : booking.customerId;

            await notifController.createNotification(
                recipientId,
                "New Message",
                text ? (text.length > 50 ? text.substring(0, 50) + "..." : text) : "Sent an attachment",
                "chat",
                bookingId
            );
        }

        res.status(201).json(message);
    } catch (error) {
        console.error("Send Message Error:", error);
        res.status(500).json({ message: "Failed to send message." });
    }
};

exports.getMessages = async (req, res) => {
    try {
        const { bookingId } = req.params;
        const messages = await Message.find({ bookingId }).sort({ timestamp: 1 });
        res.json(messages);
    } catch (error) {
        console.error("Get Messages Error:", error);
        res.status(500).json({ message: "Failed to fetch messages." });
    }
};

exports.acceptCharge = async (req, res) => {
    try {
        const { messageId } = req.params;
        const userId = req.user.userId;

        const message = await Message.findById(messageId);
        if (!message) return res.status(404).json({ message: "Message not found." });

        if (message.type !== 'charge_request') {
            return res.status(400).json({ message: "Not a charge request." });
        }

        if (message.status === 'accepted') {
            return res.status(400).json({ message: "Already accepted." });
        }

        const booking = await Booking.findById(message.bookingId);
        if (!booking) return res.status(404).json({ message: "Booking not found." });

        if (booking.customerId.toString() !== userId) {
            return res.status(403).json({ message: "Only customer can accept charges." });
        }

        let newTotal = 0;
        const amount = Number(message.amount) || 0;
        const reason = message.text || "Additional Charge";

        
        booking.additionalCharges.push({
            amount: amount,
            reason: reason
        });

        
        booking.price = (booking.price || 0) + amount;
        newTotal = booking.price;

        if (booking.status === 'Pending') {
            
            if (booking.price === amount) {
                booking.selectedService.price = amount;
                if (reason) booking.selectedService.name = reason;
            }

            
            let finalStatus = 'Active';
            if (booking.paymentMethod === 'Card' || booking.paymentMethod === 'Payfast') {
                finalStatus = 'Awaiting Payment';
            }
            booking.status = finalStatus;
        }

        await booking.save();

        message.status = 'accepted';
        await message.save();

        await notifController.createNotification(
            booking.techId, 
            "Charge Accepted!", 
            `Customer accepted your charge of Rs.${amount} for ${reason}.`, 
            "chat", 
            booking._id
        );

        res.json({ 
            message: "Charge accepted.", 
            booking, 
            chatMessage: message,
            newPrice: newTotal,
            isAdditional: booking.status === 'Active'
        });
    } catch (error) {
        console.error("Accept Charge Error:", error);
        res.status(500).json({ message: "Failed to accept charge." });
    }
};

exports.acceptTimeOffer = async (req, res) => {
    try {
        const { messageId } = req.params;
        const userId = req.user.userId;

        const message = await Message.findById(messageId);
        if (!message) return res.status(404).json({ message: "Message not found." });

        if (message.type !== 'time_offer') {
            return res.status(400).json({ message: "Not a time offer." });
        }

        if (message.status === 'Accepted') {
            return res.status(400).json({ message: "Already accepted." });
        }

        const booking = await Booking.findById(message.bookingId);
        if (!booking) return res.status(404).json({ message: "Booking not found." });

        if (booking.customerId.toString() !== userId) {
            return res.status(403).json({ message: "Only customer can accept time changes." });
        }

        booking.scheduledDate = new Date(message.text);
        
        
        if (booking.status === 'Pending') {
            booking.status = 'Active';
        }

        await booking.save();

        message.status = 'Accepted';
        await message.save();

        await notifController.createNotification(
            booking.techId, 
            "Time Accepted!", 
            `Customer accepted your proposed time for ${booking.deviceModel}.`, 
            "chat", 
            booking._id
        );

        res.json({ message: "Time offer accepted.", booking, chatMessage: message });
    } catch (error) {
        console.error("Accept Time Offer Error:", error);
        res.status(500).json({ message: "Failed to accept time offer." });
    }
};

exports.acceptProposal = async (req, res) => {
    try {
        const { messageId } = req.params;
        const userId = req.user.userId;

        const message = await Message.findById(messageId);
        if (!message) return res.status(404).json({ message: "Proposal not found." });

        if (message.type !== 'proposal') {
            return res.status(400).json({ message: "Not a formal proposal." });
        }

        if (message.status === 'accepted') {
            return res.status(400).json({ message: "Proposal already accepted." });
        }

        const booking = await Booking.findById(message.bookingId);
        if (!booking) return res.status(404).json({ message: "Booking not found." });

        if (booking.customerId.toString() !== userId) {
            return res.status(403).json({ message: "Only customer can accept the proposal." });
        }

        
        const amount = Number(message.amount) || 0;
        booking.price = amount;
        booking.selectedService.price = amount;
        if (message.text) booking.selectedService.name = message.text;

        
        if (message.proposedTime) {
            booking.scheduledDate = new Date(message.proposedTime);
        }

        
        let finalStatus = 'Active';
        if (booking.paymentMethod === 'Card' || booking.paymentMethod === 'Payfast') {
            finalStatus = 'Awaiting Payment';
        }
        booking.status = finalStatus;

        await booking.save();

        message.status = 'accepted';
        await message.save();

        await notifController.createNotification(
            booking.techId, 
            "Proposal Accepted!", 
            `Customer accepted your official proposal for ${booking.deviceModel}. Job is now active!`, 
            "chat", 
            booking._id
        );

        res.json({ 
            message: "Proposal accepted! Job is now Active.", 
            booking, 
            chatMessage: message 
        });
    } catch (error) {
        console.error("Accept Proposal Error:", error);
        res.status(500).json({ message: "Failed to accept proposal." });
    }
};
