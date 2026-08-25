const Booking = require("../models/Booking");
const User = require("../models/User");
const Review = require("../models/Review");

const notifController = require("./notificationController");
const https = require('https');

async function geocodeAddress(address) {
    if (!address) return null;
    return new Promise((resolve) => {
        const url = `https://nominatim.openstreetmap.org/search?q=${encodeURIComponent(address)}&format=json&limit=1`;
        const options = {
            headers: { 'User-Agent': 'Fix-Karlo-App' }
        };

        const req = https.get(url, options, (res) => {
            let data = '';
            res.on('data', (chunk) => data += chunk);
            res.on('end', () => {
                try {
                    const json = JSON.parse(data);
                    if (json.length > 0) {
                        resolve({ lat: parseFloat(json[0].lat), lng: parseFloat(json[0].lon) });
                    } else {
                        resolve(null);
                    }
                } catch (e) { resolve(null); }
            });
        });
        
        req.on('error', () => resolve(null));
        req.setTimeout(5000, () => {
            req.destroy();
            resolve(null);
        });
    });
}

exports.createBooking = async (req, res) => {
    try {
        const { techId, deviceModel = "General Device", issueDescription, scheduledDate = new Date(), selectedService, address, price, paymentMethod } = req.body;
        const customerId = req.user.userId;

        const bookingDate = new Date(scheduledDate);
        if (bookingDate < new Date()) {
            return res.status(400).json({ message: "Cannot book for a past date." });
        }

        if (price < 0) {
            return res.status(400).json({ message: "Service price cannot be negative." });
        }

        
        const isInquiry = price === 0;
        
        const openJobsCount = await Booking.countDocuments({
            customerId: customerId,
            status: "Pending",
            price: { $gt: 0 } 
        });

        const openInquiriesCount = await Booking.countDocuments({
            customerId: customerId,
            status: "Pending",
            price: 0 
        });

        if (!isInquiry && openJobsCount >= 3) {
            return res.status(429).json({ 
                message: "You have too many open job requests. Please wait for technicians to respond or start a discussion instead." 
            });
        }

        if (isInquiry && openInquiriesCount >= 10) {
            return res.status(429).json({ 
                message: "You have too many open inquiries. Please finalize some discussions before starting new ones." 
            });
        }

        
        if (!isInquiry) {
            const recentCancellations = await Booking.countDocuments({
                customerId: customerId,
                status: "Cancelled",
                price: { $gt: 0 },
                updatedAt: { $gte: new Date(Date.now() - 24 * 60 * 60 * 1000) }
            });

            if (recentCancellations >= 3) {
                return res.status(403).json({ 
                    message: "Account Temporarily Suspended: You have cancelled too many jobs recently. You cannot book anymore jobs for 24 hours (Inquiries allowed)." 
                });
            }
        }

        
        let coords = null;
        if (req.body.lat && req.body.lng) {
            coords = { lat: parseFloat(req.body.lat), lng: parseFloat(req.body.lng) };
        } else {
            coords = await geocodeAddress(address);
        }

        const booking = new Booking({
            customerId: req.user.userId,
            techId,
            deviceModel,
            issueDescription,
            scheduledDate,
            selectedService,
            address,
            price,
            status: "Pending",
            paymentMethod: paymentMethod || "Cash",
            destinationLocation: coords
        });

        await booking.save();

        const notifTitle = isInquiry ? "New Customer Inquiry" : "New Job Request";
        const notifBody = isInquiry 
            ? `A customer wants to discuss a fix for ${deviceModel}`
            : `New booking request for ${deviceModel}`;

        await notifController.createNotification(
            techId,
            notifTitle,
            notifBody,
            "booking_request",
            booking._id
        );

        res.status(201).json({ message: "Booking request sent successfully!", booking });
    } catch (error) {
        console.error("Create Booking Error:", error);
        res.status(500).json({ message: "Failed to create booking." });
    }
};


exports.getTechnicianBookings = async (req, res) => {
    try {
        const techId = req.user.userId;
        const bookings = await Booking.find({ techId }).populate("customerId", "name phone email averageRating profilePicUrl");

        const result = await Promise.all(bookings.map(async (b) => {
            const review = await Review.findOne({ bookingId: b._id, reviewerId: techId });
            return { ...b.toObject(), hasReviewed: !!review };
        }));

        res.json(result);
    } catch (error) {
        console.error("Get Tech Bookings Error:", error);
        res.status(500).json({ message: "Failed to fetch bookings." });
    }
};

exports.getCustomerBookings = async (req, res) => {
    try {
        const customerId = req.user.userId;
        const bookings = await Booking.find({ customerId }).populate("techId", "name phone email averageRating selfieWithDateUrl currentLocation");

        const result = await Promise.all(bookings.map(async (b) => {
            const review = await Review.findOne({ bookingId: b._id, reviewerId: customerId });
            return { ...b.toObject(), hasReviewed: !!review };
        }));

        res.json(result);
    } catch (error) {
        console.error("Get Customer Bookings Error:", error);
        res.status(500).json({ message: "Failed to fetch bookings." });
    }
};

exports.updateBookingStatus = async (req, res) => {
    try {
        const { bookingId } = req.params;
        const { status } = req.body; 

        const currentUser = req.user.userId;

        const booking = await Booking.findById(bookingId);

        if (!booking) {
            return res.status(404).json({ message: "Booking not found." });
        }

        let finalStatus = status;
        
        
        
        if (status === 'Completed' && booking.paymentMethod === 'Card') {
            finalStatus = 'Awaiting Final Payment';
        }

        booking.status = finalStatus;
        await booking.save();

        if (finalStatus === 'Active') {
            await notifController.createNotification(booking.customerId, "Booking Accepted", `Your booking for ${booking.deviceModel} is now Active.`, 'booking_update', booking._id);
        } else if (finalStatus === 'Awaiting Final Payment') {
            await notifController.createNotification(booking.customerId, "Job Finished - Payment Needed", `Technician has finished the job! Please pay for ${booking.deviceModel} via Card to complete.`, 'booking_update', booking._id);
        } else if (finalStatus === 'Awaiting Payment') {
            
            await notifController.createNotification(booking.customerId, "Booking Accepted - Payment Needed", `Technician accepted! Please pay for ${booking.deviceModel} to finalize.`, 'booking_update', booking._id);
        } else if (finalStatus === 'On Way') {
            await notifController.createNotification(booking.customerId, "Technician En-route", `Technician is on the way to fix your ${booking.deviceModel}!`, 'booking_update', booking._id);
        } else if (status === 'Rejected') {
            await notifController.createNotification(booking.customerId, "Booking Rejected", `Technician declined your request for ${booking.deviceModel}.`, 'booking_update', booking._id);
        } else if (status === 'Completed') {
            await notifController.createNotification(booking.customerId, "Job Completed", `Job for ${booking.deviceModel} is marked completed. Please rate!`, 'booking_update', booking._id);
            
            if (global.io) {
                global.io.to(booking._id.toString()).emit("booking_completed", { 
                    bookingId: booking._id,
                    techId: booking.techId,
                    customerId: booking.customerId
                });
            }
        } else if (status === 'Cancelled') {
            await notifController.createNotification(booking.techId, "Booking Cancelled", `Customer cancelled booking for ${booking.deviceModel}.`, 'booking_update', booking._id);
        }

        res.json({ message: `Booking ${status.toLowerCase()} successfully!`, booking });
    } catch (error) {
        console.error("Update Booking Status Error:", error);
        res.status(500).json({ message: "Failed to update booking status." });
    }
};

exports.getBookingById = async (req, res) => {
    try {
        const booking = await Booking.findById(req.params.bookingId)
            .populate("customerId", "name phone email profilePicUrl averageRating")
            .populate("techId", "name phone email selfieWithDateUrl averageRating currentLocation");

        if (!booking) return res.status(404).json({ message: "Booking not found" });
        res.json(booking);
    } catch (error) {
        console.error("Get Booking Error:", error);
        res.status(500).json({ message: "Failed to fetch booking." });
    }
};
