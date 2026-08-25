const User = require("../models/User");

exports.updateProfile = async (req, res) => {
    try {
        console.log("Update Profile Request:");
        console.log("Body:", req.body);
        console.log("Files:", req.files ? Object.keys(req.files) : "No files");
        const userId = req.user.userId;
        const { name, phone, bio, email } = req.body;

        const user = await User.findById(userId);
        if (!user) {
            return res.status(404).json({ message: "User not found." });
        }

        if (name) user.name = name;
        if (phone) user.phone = phone;
        if (bio) user.bio = bio;
        if (email) user.email = email;

        if (req.files && req.files['profilePicture']) {
            user.profilePicUrl = req.files['profilePicture'][0].path;
        }

        await user.save();

        res.json({ message: "Profile updated successfully!", user });
    } catch (error) {
        console.error("Update Profile Error:", error);
        res.status(500).json({ message: "Failed to update profile." });
    }
};

exports.deleteUser = async (req, res) => {
    try {
        const { id } = req.params;
        const user = await User.findByIdAndDelete(id);
        if (!user) {
            return res.status(404).json({ message: "User not found." });
        }
        res.json({ message: "User deleted successfully." });
    } catch (error) {
        console.error("Delete User Error:", error);
        res.status(500).json({ message: "Failed to delete user." });
    }
};
