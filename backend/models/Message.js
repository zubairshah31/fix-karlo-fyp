const mongoose = require('mongoose');

const messageSchema = new mongoose.Schema({
    bookingId: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Booking',
        required: true
    },
    senderId: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true
    },
    type: {
        type: String,
        enum: ['text', 'image', 'charge_request', 'time_offer', 'proposal'],
        default: 'text'
    },
    proposedTime: {
        type: Date
    },
    text: {
        type: String, 
        default: ''
    },
    imageUrl: {
        type: String
    },
    amount: {
        type: Number
    },
    status: {
        type: String,
        enum: ['sent', 'accepted', 'rejected', 'Accepted'],
        default: 'sent'
    },
    timestamp: {
        type: Date,
        default: Date.now
    }
});

module.exports = mongoose.model('Message', messageSchema);
