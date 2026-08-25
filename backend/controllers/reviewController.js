const Review = require("../models/Review");
const User = require("../models/User");
const Booking = require("../models/Booking");

exports.createReview = async (req, res) => {
    try {
        const { bookingId, rating, comment } = req.body;
        const reviewerId = req.user.userId;

        const booking = await Booking.findById(bookingId);
        if (!booking) {
            return res.status(404).json({ message: "Booking not found." });
        }

        let revieweeId;
        let isCustomerReviewingTech = false;

        if (booking.customerId.toString() === reviewerId) {
            revieweeId = booking.techId;
            isCustomerReviewingTech = true;
        } else if (booking.techId.toString() === reviewerId) {
            revieweeId = booking.customerId;
        } else {
            return res.status(403).json({ message: "You are not part of this booking." });
        }

        if (booking.status !== "Completed") {
            if (booking.status !== "Completed" && booking.status !== "Active" && booking.status !== "accepted" && booking.status !== "in_progress") {

            }
        }

        const review = new Review({
            bookingId,
            reviewerId,
            revieweeId,
            rating,
            comment
        });

        await review.save();


        const reviews = await Review.find({ revieweeId });
        const avgRating = reviews.reduce((acc, curr) => acc + curr.rating, 0) / reviews.length;


        const userUpdate = {
            averageRating: avgRating,
            totalReviews: reviews.length
        };
        await User.findByIdAndUpdate(revieweeId, userUpdate);

        if (isCustomerReviewingTech) {
            const skillName = booking.selectedService?.name || booking.selectedService;

            const tech = await User.findById(revieweeId);
            if (tech && tech.skills) {
                const skillIndex = tech.skills.findIndex(s => s.name === skillName);
                if (skillIndex !== -1) {
                    const skill = tech.skills[skillIndex];
                    skill.ratingSum = (skill.ratingSum || 0) + rating;
                    skill.reviewCount = (skill.reviewCount || 0) + 1;
                    skill.averageRating = skill.ratingSum / skill.reviewCount;
                    tech.skills[skillIndex] = skill;
                    await tech.save();
                }
            }
        }

        res.status(201).json({ message: "Review submitted successfully!", review });
    } catch (error) {
        if (error.code === 11000) {
            return res.status(400).json({ message: "You have already reviewed this booking." });
        }
        console.error("Create Review Error:", error);
        res.status(500).json({ message: "Failed to submit review." });
    }
};

exports.getReviewsForBooking = async (req, res) => {
    try {
        const { bookingId } = req.params;
        const reviews = await Review.find({ bookingId }).populate('reviewerId', 'name profilePicUrl');
        res.json(reviews);
    } catch (error) {
        console.error("Get Reviews Error:", error);
        res.status(500).json({ message: "Failed to fetch reviews." });
    }
};

exports.getReviewsForReviewee = async (req, res) => {
    try {
        const { id } = req.params;
        const reviews = await Review.find({ revieweeId: id })
            .populate('reviewerId', 'name profilePicUrl')
            .sort({ createdAt: -1 });

        const formatted = reviews.map(r => ({
            ...r.toObject(),
            customer: r.reviewerId
        }));

        res.json(formatted);
    } catch (error) {
        console.error("Get Tech Reviews Error:", error);
        res.status(500).json({ message: "Failed to fetch reviews." });
    }
};
