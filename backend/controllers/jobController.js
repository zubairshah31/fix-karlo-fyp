const JobPost = require("../models/JobPost");
const Booking = require("../models/Booking");
const notifController = require("./notificationController");
const User = require("../models/User");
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

exports.createJobPost = async (req, res) => {
    try {
        const { title, description, category, deviceModel, address, scheduledDate, budget } = req.body;
        const customerId = req.user.userId;

        
        let coords = null;
        if (req.body.lat && req.body.lng) {
          coords = { lat: parseFloat(req.body.lat), lng: parseFloat(req.body.lng) };
        } else {
          coords = await geocodeAddress(address);
        }

        const jobPost = new JobPost({
            customerId,
            title,
            description,
            category,
            deviceModel,
            address,
            scheduledDate,
            budget,
            destinationLocation: coords
        });

        await jobPost.save();

        // Send Push Notification to all verified Technicians about the new job
        const technicians = await User.find({ role: 'technician', status: 'active' });
        for (const tech of technicians) {
            await notifController.createNotification(
                tech._id,
                "New Job Posted!",
                `A customer needs help with a ${deviceModel}. Tap to view and bid!`,
                'new_job',
                jobPost._id
            );
        }

        res.status(201).json({ message: "Job posted successfully!", jobPost });
    } catch (error) {
        console.error("Create Job Post Error:", error);
        res.status(500).json({ message: "Failed to post job." });
    }
};

exports.getOpenJobs = async (req, res) => {
    try {
        const { lat, lng } = req.query;
        let jobs = await JobPost.find({ status: 'Open' })
            .populate('customerId', 'name profilePicUrl averageRating')
            .sort({ createdAt: -1 });

        if (lat && lng) {
            const techLat = parseFloat(lat);
            const techLng = parseFloat(lng);
            jobs = jobs.filter(job => {
                if (!job.destinationLocation || !job.destinationLocation.lat) return true;
                const distance = calculateDistance(
                    techLat, techLng, 
                    job.destinationLocation.lat, job.destinationLocation.lng
                );
                return distance <= 15;
            });
        }
        res.json(jobs);
    } catch (error) {
        console.error("Get Open Jobs Error:", error);
        res.status(500).json({ message: "Failed to fetch open jobs." });
    }
};

function calculateDistance(lat1, lon1, lat2, lon2) {
    if (!lat1 || !lon1 || !lat2 || !lon2) return Infinity;
    const R = 6371;
    const dLat = (lat2 - lat1) * Math.PI / 180;
    const dLon = (lon2 - lon1) * Math.PI / 180;
    const a = Math.sin(dLat/2) * Math.sin(dLat/2) +
              Math.cos(lat1 * Math.PI / 180) * Math.cos(lat2 * Math.PI / 180) *
              Math.sin(dLon/2) * Math.sin(dLon/2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
    return R * c;
}

exports.getCustomerJobs = async (req, res) => {
    try {
        const customerId = req.user.userId;
        const jobs = await JobPost.find({ customerId })
            .populate('bids.techId', 'name profilePicUrl averageRating experience selfieWithDateUrl')
            .sort({ createdAt: -1 });
        res.json(jobs);
    } catch (error) {
        console.error("Get Customer Jobs Error:", error);
        res.status(500).json({ message: "Failed to fetch your jobs." });
    }
};

exports.placeBid = async (req, res) => {
    try {
        const { jobId } = req.params;
        const { bidAmount, message } = req.body;
        const techId = req.user.userId;

        const job = await JobPost.findById(jobId);
        if (!job) return res.status(404).json({ message: "Job not found." });

        if (job.status !== 'Open') {
            return res.status(400).json({ message: "This job is no longer accepting bids." });
        }

        
        const existingBid = job.bids.find(b => b.techId.toString() === techId);
        if (existingBid) {
            existingBid.bidAmount = bidAmount;
            existingBid.message = message;
        } else {
            job.bids.push({ techId, bidAmount, message });
        }

        await job.save();

        const tech = await User.findById(techId);
        const techName = tech ? tech.name : "A technician";
        const techPhone = tech ? ` (${tech.phone})` : "";
        await notifController.createNotification(job.customerId, "New Bid!", `${techName}${techPhone} bid Rs.${bidAmount} on your job.`, 'job_bid', job._id);
        res.json({ message: "Bid placed successfully!", job });
    } catch (error) {
        console.error("Place Bid Error:", error);
        res.status(500).json({ message: "Failed to place bid." });
    }
};

exports.acceptBid = async (req, res) => {
    try {
        const { jobId, bidId } = req.params;
        const { paymentMethod } = req.body;
        const customerId = req.user.userId;

        const job = await JobPost.findById(jobId).populate('bids.techId');
        if (!job) return res.status(404).json({ message: "Job not found." });

        if (job.customerId.toString() !== customerId) {
            return res.status(403).json({ message: "Unauthorized." });
        }

        if (job.status !== 'Open') {
            return res.status(400).json({ message: "Job is already closed." });
        }

        const bid = job.bids.id(bidId);
        if (!bid) return res.status(404).json({ message: "Bid not found." });

        
        bid.status = 'Accepted';
        job.status = 'Closed';
        await job.save();

        
        const coords = await geocodeAddress(job.address);
        
        const finalPaymentMethod = paymentMethod || 'Cash';

        const booking = new Booking({
            customerId,
            techId: bid.techId._id,
            selectedService: { name: job.category },
            deviceModel: job.deviceModel,
            issueDescription: job.description,
            address: job.address,
            scheduledDate: job.scheduledDate,
            price: bid.bidAmount,
            status: 'Active',
            paymentMethod: finalPaymentMethod,
            destinationLocation: coords
        });

        await booking.save();

        const customer = await User.findById(customerId);
        const customerName = customer ? customer.name : "A customer";
        const customerPhone = customer ? ` (${customer.phone})` : "";
        await notifController.createNotification(bid.techId._id, "Bid Accepted!", `${customerName}${customerPhone} accepted your bid for ${job.deviceModel}! Job is now active.`, 'job_won', booking._id);
        res.json({ message: "Bid accepted and Booking created!", booking, job });
    } catch (error) {
        console.error("Accept Bid Error:", error);
        res.status(500).json({ message: "Failed to accept bid." });
    }
};
