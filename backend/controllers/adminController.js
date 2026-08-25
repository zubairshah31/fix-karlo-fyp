const User = require("../models/User");
const Booking = require("../models/Booking");

exports.getPlatformStats = async (req, res) => {
    try {
        const totalUsers = await User.countDocuments({ role: "customer" });
        const totalTechnicians = await User.countDocuments({ role: "technician" });
        
        const totalBookings = await Booking.countDocuments();
        
        
        const revenueAggregation = await Booking.aggregate([
            { $match: { status: "Completed" } },
            { $group: { _id: null, totalRevenue: { $sum: "$price" } } }
        ]);
        const totalRevenue = revenueAggregation.length > 0 ? revenueAggregation[0].totalRevenue : 0;

        res.json({
            totalUsers,
            totalTechnicians,
            totalBookings,
            totalRevenue
        });
    } catch (error) {
        console.error("Get Platform Stats Error:", error);
        res.status(500).json({ message: "Failed to fetch platform stats" });
    }
};
