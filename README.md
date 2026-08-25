# Fix Karlo - Mobile Repair Platform

**Final Year Project (FYP) Submission - SZABIST Karachi Campus**

Fix Karlo is an on-demand platform that connects customers with verified mobile repair technicians. It features real-time GPS tracking, instant bidding, secure online payments, and live chat.

## 🚀 Key Features

*   **Real-Time Bidding System:** Technicians can view nearby jobs (within 15km) and place competitive bids instantly.
*   **Live GPS Tracking:** Customers can track their technician's location on a live map (OpenStreetMap) using WebSockets as they travel to the repair site.
*   **Real-Time Chat:** A built-in WebSocket chat system for secure negotiations between customer and technician.
*   **Secure Payments:** Integrated with **GoPayFast** for digital transactions via a secure WebView.
*   **Push Notifications:** Firebase Cloud Messaging (FCM) ensures users are instantly alerted for bids, messages, and job updates.
*   **Technician Verification:** Strict KYC upload portal for CNIC and selfies to ensure platform security.

## 💻 Tech Stack

*   **Frontend (Mobile & Web):** Flutter & Dart
*   **Backend API:** Node.js, Express.js
*   **Database:** MongoDB & Mongoose
*   **Real-Time Communication:** Socket.io
*   **Push Notifications:** Firebase (FCM)
*   **Maps & GPS:** Geolocator & Flutter Map

## 🛠️ How to Run Locally

### 1. Start the Backend (Node.js)
``bash
cd backend
npm install
npm start
``

### 2. Start the Frontend (Flutter)
``bash
flutter pub get
flutter run
``
