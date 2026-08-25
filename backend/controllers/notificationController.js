const Notification = require("../models/Notification");
const User = require("../models/User");
const admin = require("firebase-admin");
const path = require("path");


try {
    const serviceAccount = require(path.join(__dirname, '..', 'firebase-service-account.json'));
    if (!admin.apps.length) {
        admin.initializeApp({
            credential: admin.credential.cert(serviceAccount)
        });
    }
} catch (err) {
    console.error("Firebase Admin SDK Initialization Error:", err);
    console.error("Make sure firebase-service-account.json is present in the backend folder.");
}

exports.getNotifications = async (req, res) => {
    try {
        const notifications = await Notification.find({ userId: req.user.userId })
            .sort({ createdAt: -1 });
        res.json(notifications);
    } catch (error) {
        console.error("Get Notifications Error:", error);
        res.status(500).json({ message: "Failed to fetch notifications" });
    }
};

exports.markAsRead = async (req, res) => {
    try {
        const { id } = req.params;
        await Notification.findByIdAndUpdate(id, { isRead: true });
        res.json({ message: "Marked as read" });
    } catch (error) {
        console.error("Mark Read Error:", error);
        res.status(500).json({ message: "Failed to update notification" });
    }
};

exports.createNotification = async (userId, title, message, type, relatedId) => {
    try {
        
        await Notification.create({ userId, title, message, type, relatedId });

        
        if (global.io && global.onlineUsers) {
            const socketId = global.onlineUsers[userId.toString()];
            if (socketId) {
                global.io.to(socketId).emit('new_notification', { title, message, type });
            }
        }

        
        if (admin.apps.length) {
            const user = await User.findById(userId);
            if (user && user.fcmToken) {
                const payload = {
                    token: user.fcmToken,
                    notification: {
                        title: title,
                        body: message
                    },
                    data: {
                        type: type || 'general',
                        relatedId: relatedId ? relatedId.toString() : ""
                    },
                    android: {
                        notification: {
                            channelId: 'high_importance_channel'
                        }
                    }
                };

                await admin.messaging().send(payload);
                console.log(`FCM notification sent successfully to user ${userId}`);
            }
        }
    } catch (error) {
        console.error("Create Notification Error:", error);
    }
};
