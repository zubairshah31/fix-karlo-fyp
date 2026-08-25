require("dotenv").config();
const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");

const authMiddleware = require("./middleware/authMiddleware");

const authRoutes = require("./routes/authRoutes");
const technicianRoutes = require("./routes/technicianRoutes");
const bookingRoutes = require("./routes/bookingRoutes");
const reviewRoutes = require("./routes/reviewRoutes");
const notificationRoutes = require("./routes/notificationRoutes");
const chatRoutes = require("./routes/chatRoutes");
const paymentRoutes = require("./routes/paymentRoutes");
const app = express();
const PORT = process.env.PORT || 3000;

const mongoUri = process.env.MONGO_URI;

if (!mongoUri) {
  console.error("FATAL ERROR: MONGO_URI is not defined in .env file");
  process.exit(1);
}

mongoose
  .connect(mongoUri)
  .then(() =>
    console.log("Successfully connected to MongoDB Atlas via Mongoose!")
  )
  .catch((err) => {
    console.error("Mongoose connection error:", err);
    process.exit(1);
  });

app.use(cors());
app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ limit: '50mb', extended: true }));

app.use("/uploads", express.static("uploads"));

app.use("/api/auth", authRoutes);
app.use("/api/technician", technicianRoutes);
app.use("/api/bookings", bookingRoutes);
app.use("/api/reviews", reviewRoutes);
app.use("/api/notifications", notificationRoutes);
app.use("/api/payment", paymentRoutes);
app.use("/api/chat", chatRoutes);
app.use("/api/jobs", require("./routes/jobRoutes"));
app.use("/api/users", require("./routes/userRoutes"));
app.use("/api/disputes", require("./routes/disputeRoutes"));
app.use("/api/admin", require("./routes/adminRoutes"));
app.get("/", (req, res) => {
  res.redirect("/app/");
});

app.use(express.static("public"));

app.get("/admin", (req, res) => {
  const path = require("path");
  res.sendFile(path.join(__dirname, "public", "admin.html"));
});

const http = require("http");
const socketIo = require("socket.io");

const server = http.createServer(app);
const io = socketIo(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"],
  },
});
global.io = io; 

const Message = require("./models/Message");

global.onlineUsers = {};

io.on("connection", (socket) => {
  console.log("New client connected: " + socket.id);

  socket.on("register", (userId) => {
    socket.userId = userId.toString();
    global.onlineUsers[userId] = socket.id;
    console.log(`User ${userId} registered online.`);
  });

  socket.on("join_room", (bookingId) => {
    socket.join(bookingId);
    console.log(`User joined room: ${bookingId}`);
  });

  const Booking = require("./controllers/bookingController");

  socket.on("send_message", async (data) => {
    try {
      const ModelBooking = require("./models/Booking");
      const booking = await ModelBooking.findById(data.bookingId);

      if (!booking || ['Completed', 'Rejected', 'Cancelled'].includes(booking.status)) {

        return;
      }

      const newMessage = new Message({
        bookingId: data.bookingId,
        senderId: data.senderId,
        text: data.text,
        timestamp: data.timestamp,
        type: data.type || "text",
        amount: data.offerAmount || data.amount,
        proposedTime: data.proposedTime,
        imageUrl: data.imageUrl,
        status: 'sent'
      });
      await newMessage.save();

      
      await ModelBooking.findByIdAndUpdate(data.bookingId, {
        lastMessage: data.type === 'text' ? data.text : `[${data.type}]`,
        lastMessageAt: new Date()
      });

      // Send Firebase Push Notification
      try {
        const notifController = require('./controllers/notificationController');
        const User = require('./models/User');
        const recipientId = booking.customerId.toString() === data.senderId 
             ? booking.techId 
             : booking.customerId;
             
        // Check if recipient is actively in the chat room
        let isRecipientInRoom = false;
        const roomSockets = io.sockets.adapter.rooms.get(data.bookingId);
        if (roomSockets) {
            for (const sid of roomSockets) {
                const s = io.sockets.sockets.get(sid);
                if (s && s.userId === recipientId.toString()) {
                    isRecipientInRoom = true;
                    break;
                }
            }
        }
        
        if (!isRecipientInRoom) {
            const sender = await User.findById(data.senderId);
            const senderName = sender ? sender.name : "Someone";
            
            await notifController.createNotification(
                recipientId,
                `New Message from ${senderName}`,
                data.text ? (data.text.length > 50 ? data.text.substring(0, 50) + "..." : data.text) : "Sent an attachment",
                "chat",
                data.bookingId
            );
        }
      } catch(err) { console.error("Socket Push Notif Error:", err); }

      io.to(data.bookingId).emit("receive_message", {
        ...data,
        _id: newMessage._id,
        type: newMessage.type,
        amount: newMessage.amount,
        proposedTime: newMessage.proposedTime,
        status: newMessage.status
      });
    } catch (err) {
      console.error("Error saving message:", err);
    }
  });

  socket.on("offer_accepted", (data) => {
    
    
    io.to(data.bookingId).emit("offer_accepted", data);
  });

  socket.on("send_location", async (data) => {
    
    const roomId = data.bookingId?.toString();
    if (roomId) {
      io.to(roomId).emit("location_update", data);
    }

    
    if (data.techId) {
      const User = require("./models/User");
      await User.findByIdAndUpdate(data.techId, {
        currentLocation: { lat: data.lat, lng: data.lng }
      });
    }
  });

  socket.on("disconnect", () => {
    console.log("Client disconnected");
    for (let userId in global.onlineUsers) {
      if (global.onlineUsers[userId] === socket.id) {
        delete global.onlineUsers[userId];
        console.log(`User ${userId} went offline.`);
        break;
      }
    }
  });
});

app.get("/api/chat/:bookingId", async (req, res) => {
  try {
    const messages = await Message.find({ bookingId: req.params.bookingId }).sort({ timestamp: 1 });
    res.json(messages);
  } catch (err) {
    res.status(500).json({ error: "Failed to fetch messages" });
  }
});

server.listen(PORT, () => {
  console.log(`Server is listening on http://localhost:${PORT}`);
});