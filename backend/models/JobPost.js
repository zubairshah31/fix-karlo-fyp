const mongoose = require('mongoose');

const bidSchema = new mongoose.Schema({
    techId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    bidAmount: { type: Number, required: true },
    message: { type: String, default: '' },
    status: { type: String, enum: ['Pending', 'Accepted', 'Rejected'], default: 'Pending' },
    createdAt: { type: Date, default: Date.now }
});

const jobPostSchema = new mongoose.Schema({
    customerId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    title: { type: String, required: true },
    description: { type: String, required: true },
    category: { type: String, required: true },
    deviceModel: { type: String, required: true },
    address: { type: String, required: true },
    scheduledDate: { type: Date, required: true },
    budget: { type: Number, default: 0 },
    destinationLocation: {
        lat: { type: Number },
        lng: { type: Number }
    },
    status: { type: String, enum: ['Open', 'Closed'], default: 'Open' },
    bids: [bidSchema],
    createdAt: { type: Date, default: Date.now }
});

module.exports = mongoose.model('JobPost', jobPostSchema);
