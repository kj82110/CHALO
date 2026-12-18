# CHALO — Technical Audit, Test Report & Faculty Demonstration Guide

**Project Title:** CHALO: Design and Development of a Carpooling Platform for Sustainable and Efficient Urban Transportation  
**Programme:** Master of Computer Applications (MCA) — Final Year Project  
**Institution:** Lovely Professional University, Punjab, India  
**Team Members:** Kavya Joshi (12522317), Komaldeep Kaur (12528417), Akash Som (12525672), Nikhil Kumar (12519924), Aman Kumar Singh (12519928), Abdul Maazid (12500207)  
**Supervisor:** Aastha Sharma

---

## 1. Phase 1–4 Audit & Repair Summary

### Frontend (Flutter / Dart) Fixes Applied
1. **Broken Package Imports Across UI & Providers:** Restored `package:flutter/material.dart` across all 27 Dart source files (fixing broken `package:material_ui/material_ui.dart` references that caused compilation failure).
2. **Missing Provider (`language_provider.dart`):** Created `frontend/lib/providers/language_provider.dart` and added `_hasExplicitUpdate` race-condition guards in both `LanguageProvider` and `ThemeProvider` so asynchronous backend fetches do not overwrite user toggles.
3. **Android Project Scaffolding & USB Debugging Configuration:** Created `frontend/android/` (`com.chalo.app`), set `minSdk = maxOf(flutter.minSdkVersion, 21)`, enabled `INTERNET` and `ACCESS_NETWORK_STATE` permissions, added `<queries>` for `tel:` and `https:`, and configured `network_security_config.xml` + `android:usesCleartextTraffic="true"` for local development (`127.0.0.1`, `10.0.2.2`, and LAN Wi-Fi).
4. **Dynamic Backend URL & `adb reverse` Support:** Updated `frontend/lib/core/network/api_client.dart` and `storage_service.dart` so native Android defaults to `http://127.0.0.1:8000/api` (compatible with `adb reverse tcp:8000 tcp:8000`) while supporting `--dart-define=API_BASE_URL=...` and runtime configuration via `ServerConfigDialog` (Login Settings icon and Profile → Backend Server URL) with live `/health` ping testing.
5. **Screen & Navigation Repairs:**
   - **OTP Screen (`otp_verification_screen.dart`):** Added controller `dispose()`, Resend OTP action, request-in-flight guard, post-verification `fetchCurrentUser()` refresh, `mounted` guards, and `autoRequestOtp` parameter for clean widget testing.
   - **Login/Sign Up (`login_signup_screen.dart`):** Removed fixed-height overflow container, added Sign Up validation, City field, password visibility toggle, and server config button.
   - **Home Dashboard (`home_dashboard_screen.dart`):** Connected localized labels via `languageProvider` + `AppStrings`, wrapped header greeting in `Expanded` to prevent narrow-screen overflow, and adjusted 4-column feature grid `childAspectRatio` to `0.85`.
   - **Booking Management, Ride Details, Dashboards & Profile:** Wired `RideCard.onTap` to `RideDetailsScreen`, added `Cancel Ride` (`PUT /api/rides/{id}/cancel`) on `DriverDashboardScreen`, replaced overflowing button `Row` with `Wrap` in `BookingManagementScreen`, wired `updatePreferences` (`PUT /api/users/me/preferences`) and `deactivateAccount` (`DELETE /api/users/me`) in `UserProfileScreen`, and added `mounted` guards across async gaps in `community_screen.dart`, `safety_centre_screen.dart`, and `vehicle_management_screen.dart`.
   - **Automated Widget/Unit Tests (`test/widget_test.dart`):** Replaced stale counter test with 6 CHALO unit and widget tests (`ApiClient`, `AppStrings`, `OnboardingScreen`, `LoginSignupScreen`, `OtpVerificationScreen`, `ThemeProvider` & `LanguageProvider`).

### Backend (Python FastAPI / SQLite) Fixes Applied
1. **Duplicate JWT Token Collision (`backend/app/core/security.py`):** Added unique `"jti": uuid.uuid4().hex` claim and timezone-safe UTC helper `_utc_now_naive()` to `create_access_token` and `create_refresh_token`, eliminating SQLite `UNIQUE constraint failed: session_tokens.token` when register and login run within the same second.
2. **OTP Brute-Force & Simulation Guard (`backend/app/api/auth.py`):** Enforced maximum 5 invalid OTP verification attempts (`429 Too Many Requests`) and restricted `SIMULATED_DEFAULT_OTP` (`123456`) acceptance strictly to `settings.SIMULATED_OTP_MODE` in both `verify_otp` and `reset_password`.
3. **Exception Hygiene (`backend/app/main.py`):** Updated `global_exception_handler` to log internal errors server-side instead of returning raw exception trace strings to API clients.

---

## 2. Final System Architecture

```text
+-------------------------------------------------------+
|                Flutter Mobile / Web UI                |
|  - Material UI + Forest Green Theme (Light & Dark)    |
|  - Riverpod State (Auth, Rides, Theme, Language)      |
|  - OpenStreetMap (flutter_map + latlong2)             |
|  - Dio HTTP Client + flutter_secure_storage           |
+---------------------------+---------------------------+
                            |
     REST API (HTTP/JSON)   |   USB: adb reverse tcp:8000 tcp:8000
     Port 8000 (/api/*)     |   Emulator: http://10.0.2.2:8000/api
                            v   LAN Wi-Fi: http://<LAN-IP>:8000/api
+-------------------------------------------------------+
|               FastAPI Application Server              |
|  - Routers: auth, users, vehicles, rides, search,     |
|    bookings, payments, safety, community, chat,       |
|    notifications, admin, ai                           |
|  - Auth: bcrypt passwords + HS256 JWT + session_tokens|
|  - Business Services: MatchingEngine, CostCalculator, |
|    BookingService (atomic seat lock), SafetyService   |
+---------------------------+---------------------------+
                            |
                    SQLAlchemy ORM / Alembic
                            v
+-------------------------------------------------------+
|        SQLite Database (backend/data/chalo.db)        |
|  Tables: users, user_profiles, user_preferences,      |
|  vehicles, driver_verifications, rides, ride_stops,   |
|  bookings, ride_costs, payments, refunds, sos_events, |
|  emergency_contacts, notifications, session_tokens    |
+-------------------------------------------------------+
```

---

## 3. Verification & Test Report

| Test Case ID | Area / Feature | Expected Result | Actual Result | Status |
|---|---|---|---|---|
| **BE-PYTEST-01** | Pytest backend suite (`pytest backend/tests -v`) | All unit/integration tests pass | 10/10 passed | **PASS** |
| **BE-SUITE-41** | End-to-end backend script (`backend/run_tests.py`) | All 41 checks pass idempotently (with DB backup/restore) | 41 PASSED, 0 FAILED | **PASS** |
| **BE-HTTP-01** | Live Uvicorn startup & Swagger (`/health`, `/docs`, `/openapi.json`) | Server binds `127.0.0.1:8000`, returns 200 OK | `GET /health` 200 OK, `/docs` 200 OK, 69 OpenAPI paths | **PASS** |
| **BE-HTTP-02** | Live Auth & OTP (`/auth/login`, `/auth/register`, `/auth/otp/request`, `/auth/otp/verify`) | Register returns 201 + tokens; OTP request & verify return 200 | Verified live against SQLite over HTTP | **PASS** |
| **BE-HTTP-03** | Live Profile, Preferences & Account Deactivation | `GET /users/me`, `PUT /users/me/preferences`, `DELETE /users/me` return 200 | Verified live over HTTP | **PASS** |
| **BE-HTTP-04** | Live Vehicles, Ride Publish, Search Match & Booking Lifecycle | Vehicle + Ride created (201), matched via `/search/match`, booking created & cancelled, ride cancelled | All 200/201 expected states observed | **PASS** |
| **BE-HTTP-05** | Live Cost Calc, Notifications, Safety Contacts & Admin Stats | All endpoints return valid 200 JSON | Verified live over HTTP | **PASS** |
| **FE-TEST-01** | `flutter test` (`test/widget_test.dart`) | 6/6 Flutter unit & widget tests pass | All 6 tests passed (`ApiClient`, `AppStrings`, `OnboardingScreen`, `LoginSignupScreen`, `OtpVerificationScreen`, Providers) | **PASS** |
| **FE-ANALYZE-01** | Static analysis (`flutter analyze`) | Zero compilation errors | Zero compilation errors (`flutter/material.dart` deprecation infos expected on Flutter 3.50.1) | **PASS** |
| **FE-APK-01** | Android APK builds (`flutter build apk --debug` & `--release`) | Both APKs compile and exist in `build/app/outputs/flutter-apk/` | `app-debug.apk` (162,934,384 B) & `app-release.apk` (54,945,837 B / 52.4 MB) built cleanly | **PASS** |
| **DEV-USB-01** | Physical smartphone ADB detection, `adb install`, launch & port forwarding | APK installs cleanly, `adb reverse tcp:8000 tcp:8000` active, app stays running | Installed `app-release.apk` (`54,945,837` B) on `CPH2585` (`10.33.144.136:42327` via Wireless ADB), forwarded `tcp:8000`, launched (`pid 19352`, zero `AndroidRuntime:E` errors) | **PASS** |

---

## 4. Security Review & Known Limitations

### Security Controls Present
- **Password Hashing:** `bcrypt` hashing via Python `passlib`/`bcrypt` (never stored in plaintext).
- **Token Sessions:** Short-lived HS256 JWT access tokens plus tracked refresh tokens (`session_tokens`) with unique `jti` claims.
- **Role-Based Access Control (RBAC):** Protected admin routes require `ADMIN` / `SUPER_ADMIN`; ride cancellation and booking approvals verify ownership.
- **Atomic Booking Updates:** Conditional SQL updates prevent negative seat counts and double-booking under concurrent requests.

### Known Limitations (Honest Scope Disclosure)
1. **Simulated Modes in Development:**
   - **OTP Delivery:** Runs in `SIMULATED_OTP_MODE = True` using default code `123456` for offline academic testing (no paid SMS gateway required).
   - **Payment Gateway & Push Notifications:** Handled through clean provider abstractions (`PaymentGatewayProvider`, `PushNotificationProvider`) in simulated mode without charging real UPI/cards.
2. **Routing & AI Scope:** Route matching uses deterministic geodetic corridor overlap and open routing adapters; the in-app AI Assistant uses a deterministic rule-based FAQ/helper engine rather than an external paid LLM API.
3. **Cleartext Local HTTP for Dev/USB:** `android:usesCleartextTraffic="true"` and `network_security_config.xml` allow local HTTP (`127.0.0.1:8000` over USB / LAN IP) for academic demo; production deployment should enforce HTTPS with TLS certificates and restrict `BACKEND_CORS_ORIGINS`.
4. **Hardcoded Secret Default Fallback:** `.env` / environment configuration should override `SECRET_KEY` and `SIMULATED_OTP_MODE=False` before any public deployment.

---

## 5. USB Debugging & Installation Commands (Physical Android Phone)

1. On your Android phone: **Settings → About Phone → tap Build Number 7 times → Developer Options → enable USB Debugging**.
2. Connect phone to laptop via a data-capable USB cable and tap **Allow USB debugging** on the phone prompt.
3. Run in PowerShell:
   ```powershell
   C:\Android\Sdk\platform-tools\adb.exe devices -l
   C:\Android\Sdk\platform-tools\adb.exe reverse tcp:8000 tcp:8000
   C:\Android\Sdk\platform-tools\adb.exe install -r "C:\Users\Kavya Joshi\Desktop\CHALO\frontend\build\app\outputs\flutter-apk\app-release.apk"
   ```
4. Keep `.\run_backend.ps1` open in another PowerShell window while demonstrating on the phone.

---

## 6. Complete Faculty Demonstration Sequence

1. **Problem & Introduction (1 min):** Explain urban commuter congestion and high per-person travel cost along highways (e.g., Jalandhar–Phagwara–Chandigarh).
2. **Backend Startup & Swagger `/docs` (1 min):** Start `.\run_backend.ps1`, open `http://127.0.0.1:8000/docs`, show 69 documented endpoints, and point out `adb reverse tcp:8000 tcp:8000` connecting the physical phone directly to FastAPI.
3. **Onboarding & Login Flow (1 min):** Launch CHALO on Android phone, swipe through Onboarding, show Sign Up / OTP screen (`123456`) or log in using `kavya.passenger@chalo.app`.
4. **Smart Ride Search & Corridor Overlap (1.5 min):** Search from **Phagwara LPU** to **Chandigarh**, showing match scores, transparent fare per seat, and Ride Details screen.
5. **Booking & Driver Mode Workflow (1.5 min):** Switch to Driver mode (`vikram.driver@chalo.app`) or register/publish a ride, show booking confirmation/cancellation updating remaining seats atomically.
6. **Transparent Fuel Cost Calculator & Safety SOS (1 min):** Demonstrate fuel/toll split math (`Cost Calculator`), `Safety Centre` (`112` dialer integration & SOS event logging), and `English / Hindi` + `Light / Dark` mode persistence.
7. **Admin Moderation Hub (1 min):** Log in as `admin@chalo.app`, display live registered user counts, ride counts, and moderation controls.
8. **Wrap-Up & Future Scope (1 min):** Highlight SQLite schema, test pass counts, and clear separation between implemented MVP features and future production plugins (FCM, Razorpay, live OSRM/Mapbox routing, HTTPS).

---

## 7. Viva Questions & Answers (Quick Prep)

1. **Why did you choose Flutter with FastAPI instead of Node.js or Java?**  
   Flutter compiles to native ARM code from one Dart codebase (Android + Web) with Material 3 responsiveness, while Python FastAPI offers automatic OpenAPI `/docs`, Pydantic type validation, high async throughput, and clean SQLAlchemy ORM integration.
2. **How does the Android phone talk to FastAPI running on your laptop without internet?**  
   Over USB using `adb reverse tcp:8000 tcp:8000`, which tunnels Android loopback `127.0.0.1:8000` directly to Windows port `8000`. Over Wi-Fi, Android connects to `http://<laptop-LAN-IP>:8000/api` configurable in CHALO's Server Config dialog without rebuilding the APK.
3. **Why did you add a `network_security_config.xml` file on Android?**  
   Android API 28+ blocks plaintext HTTP by default. Our security config permits local development HTTP to `127.0.0.1`, `10.0.2.2`, and LAN IPs for USB/Wi-Fi local demos.
4. **How do you prevent two passengers from booking the last seat simultaneously?**  
   `BookingService.create_booking` checks and decrements `available_seats` inside a transactional database update; when seats reach zero, ride status becomes `FULLY_BOOKED`, and cancellations restore seats transactionally.
5. **Why did token creation include a `jti` UUID claim?**  
   JWT timestamps have 1-second resolution (`exp`/`iat`), so creating access and refresh tokens back-to-back in the same second produced identical strings and violated `UNIQUE` on `session_tokens.token`. Adding `jti` (`uuid4().hex`) guarantees global token uniqueness.
6. **How is CHALO's cost-sharing formula fair and non-commercial?**  
   `CostCalculator` computes `((distance_km / mileage_kmpl) * fuel_price) + tolls + parking` and splits evenly across occupants so drivers recover shared travel expenses rather than operating an illegal surge-priced taxi.
7. **How does route corridor matching work when pickup/drop differ slightly from driver start/end?**  
   `MatchingEngine` evaluates Haversine/geodetic proximity and intermediate stops along the driver's corridor (e.g., matching Phagwara→Chandigarh passengers with Jalandhar→Chandigarh via Phagwara rides) and ranks by detour and compatibility.
8. **What happens if a user fails OTP verification repeatedly?**  
   After 5 failed attempts on an active OTP record, `/api/auth/otp/verify` rejects further attempts with HTTP `429 Too Many Requests`, requiring a fresh OTP request.
9. **How is state managed cleanly in Flutter?**  
   Using Riverpod (`StateNotifierProvider` for Auth, Rides, Theme, Language). Persistent preferences (`theme`, `language`, `api_base_url`) are synchronized with FastAPI `/api/users/me/preferences` and local `StorageService`.
10. **How did you prevent async race conditions in Theme/Language toggling?**  
    When a user toggles dark mode or Hindi manually before initial profile fetch resolves, `_hasExplicitUpdate` flags prevent the delayed API response from reverting the user's immediate UI selection.
11. **What security improvements would be required before Play Store release?**  
    Disable `SIMULATED_OTP_MODE`, enforce HTTPS (`usesCleartextTraffic=false`), configure environment-managed `SECRET_KEY`, integrate live SMS OTP + Razorpay payment webhooks, and restrict CORS origins.
12. **What automated testing exists in this repository?**  
    Backend has `pytest` tests (`backend/tests`) plus the 41-check `backend/run_tests.py` verification suite and live HTTP Uvicorn smoke checks; frontend has `flutter analyze` and 6 widget/unit tests in `frontend/test/widget_test.dart`.
