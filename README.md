# CHALO – Smart AI-Powered Carpooling and Ride-Sharing Platform

[![FastAPI](https://img.shields.io/badge/FastAPI-0.110+-009688.svg?style=flat&logo=fastapi)](https://fastapi.tiangolo.com)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B.svg?style=flat&logo=flutter)](https://flutter.dev)
[![SQLite](https://img.shields.io/badge/Database-SQLite%203-003B57.svg?style=flat&logo=sqlite)](https://www.sqlite.org)
[![License](https://img.shields.io/badge/License-Proprietary-green.svg)]()

**CHALO** is a production-grade full-stack smart carpooling and ride-sharing application designed to connect drivers and passengers traveling along identical or overlapping corridors. It provides transparent fuel expense sharing, advanced route matching with intermediate stops, atomic double-booking prevention, real-time WebSockets chat, a dedicated Safety Centre with emergency SOS, and local offline-capable AI features.

---

## 1. Project Architecture

* **Frontend:** Flutter (Dart, Riverpod state management, Dio HTTP client, OpenStreetMap via `flutter_map`, Forest Green theme, English and Hindi localization, responsive mobile & web layout).
* **Backend:** Python 3.12 (FastAPI, SQLAlchemy ORM, Alembic migrations, SQLite database, WebSockets, bcrypt security, Pydantic schemas).
* **Routing & Maps:** Interchangeable routing adapter supporting OpenStreetMap and high-precision geodetic corridor overlap calculations.
* **AI Engine:** Local rule-based intelligent ride assistant, multi-factor compatibility scoring, fake-profile risk scoring heuristic, and route demand predictor.

---

## 2. Pre-Configured Development Test Accounts

Use these accounts for instant development testing. All user accounts share the password **`ChaloPass@2026`**, while the administrator account uses **`ChaloAdmin@2026`**:

| Role | Name | Email | Password | Primary Details |
|------|------|-------|----------|-----------------|
| **Super Admin** | CHALO Super Admin | `admin@chalo.app` | `ChaloAdmin@2026` | Full platform metrics, verification & refund moderation |
| **Driver 1** | Vikram Singh | `vikram.driver@chalo.app` | `ChaloPass@2026` | Maruti Swift Dzire (`PB08AB1234`), Jalandhar ➔ Chandigarh |
| **Driver 2** | Ananya Sharma | `ananya.driver@chalo.app` | `ChaloPass@2026` | Hyundai Creta (`CH01CD5678`), Women-Only Rides |
| **Driver 3** | Rohit Verma | `rohit.driver@chalo.app` | `ChaloPass@2026` | Tata Nexon EV (`PB02EF9012`), Amritsar ➔ Ludhiana |
| **Passenger 1** | Kavya Joshi | `kavya.passenger@chalo.app` | `ChaloPass@2026` | Weekend commuter Phagwara ➔ Chandigarh, Verified |
| **Passenger 2** | Simran Kaur | `simran.passenger@chalo.app` | `ChaloPass@2026` | Student commuter at Lovely Professional University |

> **Development OTP:** Standard test code is pre-filled as `123456`.

---

## 3. Quick Start Guide (Windows PowerShell)

### Step 1: Automated Setup
Run the setup script from the project root:
```powershell
.\setup.ps1
```
*Creates the Python virtual environment, installs dependencies, applies Alembic migrations, and seeds test data.*

### Step 2: Start the FastAPI Backend
```powershell
.\run_backend.ps1
```
* Starts the backend on `http://0.0.0.0:8000` (accessible locally and over LAN Wi-Fi).
* Interactive Swagger API documentation: **`http://127.0.0.1:8000/docs`**.

### Step 3: Run the Automated Test Suite
```powershell
.\test_backend.ps1
```
*Executes all 41 automated tests verifying authentication, vehicle verification, advanced route matching, atomic seat allocation, payments, safety, and admin controls.*

### Step 4: Start Flutter Frontend
To run in Chrome web browser:
```powershell
.\run_frontend.ps1 -Target web
```
To run on connected physical Android device:
```powershell
.\run_frontend.ps1 -Target android
```

---

## 4. Testing on Physical Android & iPhone Devices over Wi-Fi

1. **Connect both your laptop and phone to the same Wi-Fi network.**
2. When you run `.\run_backend.ps1`, note your laptop's LAN IP address printed in the console (e.g. `http://192.168.1.15:8000`).
3. **Android Physical Phone:**
   * Enable USB Debugging on your phone.
   * Run `flutter run -d <device-id>`.
4. **iPhone Safari Web Testing:**
   * Start Flutter web with host binding:
     ```powershell
     cd frontend
     flutter run -d chrome --web-port 8080 --web-hostname 0.0.0.0
     ```
   * Open Safari on your iPhone and navigate to `http://<YOUR-LAPTOP-IP>:8080` (e.g. `http://192.168.1.15:8080`).

---

## 5. Key Feature Highlights

### Advanced Route Matching & Overlap
Passengers searching for a trip from **Phagwara to Chandigarh** will automatically be matched with drivers traveling from **Jalandhar to Chandigarh via Phagwara**, with detailed detour distance, travel time, and explainable match percentage pills.

### Atomic Seat Locking & No Double-Booking
Seat allocation uses strict database conditional updates to prevent race conditions. When seats are filled, rides transition automatically to `FULLY_BOOKED`. Cancelling a booking returns seats back to the ride pool.

### Transparent Fuel Expense Sharing
Standard formula:
$$\text{Fuel Cost} = \left(\frac{\text{Distance in km}}{\text{Vehicle Mileage in km/L}}\right) \times \text{Fuel Price per Litre}$$
Tolls and parking expenses are added and split evenly among all vehicle occupants (driver + passengers).

### Safety Centre & Emergency SOS
* One-click SOS emergency logging with device battery level and GPS coordinates.
* Direct device dialer integration with National Emergency Helpline **112**.
* Expiring secure share tokens for web-based live journey tracking for family.

### Local AI Mobility Assistant
Offline-capable rule-based natural language assistant answering questions about booking steps, publishing rides, fuel calculation formulas, and safety guidelines.

---

## 6. Known Limitations & Future Integrations

1. **Production Push Notifications:** The backend implements an extensible `PushNotificationProvider` interface currently operating in simulated development mode. It can be connected to Firebase Cloud Messaging (FCM) or Apple Push Notification Service (APNs) by providing service account keys.
2. **Payment Gateway:** A mock payment gateway simulates instant UPI payments, card charges, and refund approvals. Real Razorpay/Stripe/Cashfree credentials can be plugged into `PaymentGatewayProvider` without changing business services.
3. **Native iOS Build:** Native iOS `.ipa` builds must be compiled on macOS using Xcode. The web version is fully responsive and testable on iPhone Safari over local Wi-Fi.
