# CHALO API Documentation (FastAPI REST & WebSockets)

**Base URL:** `http://127.0.0.1:8000/api`  
**Interactive Swagger Docs:** `http://127.0.0.1:8000/docs`  
**OpenAPI Specification:** `http://127.0.0.1:8000/openapi.json`  

---

## 1. Authentication (`/api/auth`)

### `POST /api/auth/register`
Creates a new passenger or driver account with profile and preferences.
* **Request:**
  ```json
  {
    "email": "user@chalo.app",
    "phone": "9876543210",
    "password": "SecurePassword123",
    "full_name": "Kavya Joshi",
    "city": "Phagwara",
    "role": "passenger"
  }
  ```
* **Response (201 Created):**
  ```json
  {
    "access_token": "eyJhbGciOi...",
    "refresh_token": "eyJhbGciOi...",
    "token_type": "bearer",
    "user": { "id": 1, "email": "user@chalo.app", "full_name": "Kavya Joshi", ... }
  }
  ```

### `POST /api/auth/login`
Authenticates via email/phone and password, returning JWT access token.

### `POST /api/auth/otp/request` & `POST /api/auth/otp/verify`
Simulated development OTP verification service (standard dev code: `123456`).

---

## 2. Vehicles & Verification (`/api/vehicles`)

### `GET /api/vehicles`
List active vehicles belonging to authenticated driver.

### `POST /api/vehicles`
Register a new vehicle. Automatically verifies plate uniqueness.

### `POST /api/vehicles/driver-verification`
Submit driving licence credentials for administrator approval.

---

## 3. Rides & Route Matching (`/api/rides` & `/api/search`)

### `POST /api/rides`
Publish a ride with intermediate stops, seat count, and preferences.

### `GET /api/rides/discover`
Discovers upcoming published rides (including the 8 `is_demo=True` LPU campus routes) with working filters:
* **Query Parameters:** `pickup_query`, `destination_query`, `date` (`YYYY-MM-DD`), `max_price_paise`, `min_seats`, `women_only`, `has_ac`, `include_demo`, `sort_by` (`departure_asc`, `price_asc`, `price_desc`, `seats_desc`).

### `GET /api/search/match`
Advanced route matching calculating:
1. Origin proximity
2. Destination proximity
3. Corridor overlap (e.g. matching Phagwara pickup on Jalandhar -> Chandigarh route)
4. Detour distance & time penalty
5. Seat availability and preference constraints
* **Query Parameters:** `pickup_lat`, `pickup_lng`, `dest_lat`, `dest_lng`, `seats_needed`, `women_only`, `has_ac`.

### `GET /api/search/route-geometry`
Returns OpenStreetMap compatible GeoJSON coordinates for map polylines.

---

## 4. Bookings & Seat Concurrency (`/api/bookings`)

### `POST /api/bookings`
Submit booking request for one or multiple co-passengers.

### `PUT /api/bookings/{id}/approve`
Atomically approves booking and decrements ride seat count. Prevents overbooking and double-approval.

### `PUT /api/bookings/{id}/cancel`
Cancels booking and automatically restores seats back to the ride pool.

---

## 5. Cost Sharing & Payments (`/api/payments`)

### `POST /api/payments/calculate-cost`
Computes trip expense according to standard automotive formula:
$$\text{Fuel Cost} = \left(\frac{\text{Distance (km)}}{\text{Vehicle Mileage (km/L)}}\right) \times \text{Fuel Price per Litre}$$
Splits fuel + tolls equally among all occupants (driver + passengers).

### `POST /api/payments/charge`
Executes simulated UPI or card payment, generating unique `TXN-SIM-...` transaction reference.

### `POST /api/payments/refund`
Logs refund request with administrative review state.

---

## 6. Safety Centre & SOS (`/api/safety`)

### `POST /api/safety/sos`
Logs an immediate emergency SOS event with battery level, address, and GPS coordinates.

### `GET /api/safety/emergency-contacts` & `POST /api/safety/emergency-contacts`
Manage trusted emergency contacts for auto-alerts and phone calling.

### `POST /api/trips/{trip_id}/share`
Generates a secure expiring token for live web-based trip sharing without requiring app installation.

---

## 7. Real-Time Chat & WebSockets (`/api/chat`)

### `GET /api/chat/conversations`
Returns the user's conversation list enriched with `other_user_id`, `other_user_name`, `other_user_online` status, ride route (`ride_pickup`, `ride_destination`), `last_message`, and `unread_count`.

### `GET /api/chat/rides/{ride_id}` & `POST /api/chat/direct`
Opens or creates a persistent passenger-driver conversation (supports pre-booking inquiries on published rides via `direct_key` as well as direct 1-on-1 chats).

### `POST /api/chat/conversations/{conversation_id}/messages` & `PUT /api/chat/conversations/{conversation_id}/read`
Persists messages with optional `client_msg_id` deduplication, broadcasts instantaneously over WebSockets, dispatches persistent in-app `Notification` + FCM push alerts, and syncs read receipts across devices.

### `WS /api/chat/ws/user?token={jwt_token}`
Global authenticated WebSocket tracking online presence and pushing `connected`, `unread_counts`, `notification_created`, and `new_message_alert` frames in real time.

### `WS /api/chat/ws/{conversation_id}?token={jwt_token}`
Conversation-scoped WebSocket handling live `message` frames (JSON or text), `mark_read` receipts, `ping`/`pong` heartbeats, automatic `delivered`/`read` state transitions, and offline persistence.

---

## 7B. Notifications & Firebase Push Tokens (`/api/notifications`)

* **`GET /api/notifications`** (`?unread_only=true`): Returns persistent notification history (`sender_id`, `sender_name`, `conversation_id`, `ride_id`, `is_read`).
* **`GET /api/notifications/unread-count`**: Returns `{unread_notifications, unread_messages, total_unread}`.
* **`PUT /api/notifications/{id}/read`** & **`PUT /api/notifications/mark-all-read`**: Updates read state and broadcasts live `unread_counts` over `/ws/user`.
* **`POST /api/notifications/device-tokens`** & **`DELETE /api/notifications/device-tokens`**: Registers, refreshes, or deactivates multi-device Android/iOS FCM tokens.
* **`GET /api/notifications/fcm-status`**: Reports whether backend Firebase Admin credentials are configured and active token count.

---

## 8. Local AI Engine (`/api/ai`)

### `POST /api/ai/chat`
Offline-capable rule-based conversational assistant answering carpooling FAQs, booking rules, and fare breakdowns.

### `GET /api/ai/risk-assessment/{user_id}`
Heuristic account risk scoring (0.0 to 1.0) evaluating registration age, profile completeness, and cancellation rates.

### `GET /api/ai/demand-prediction`
Analyzes corridor search patterns and returns volume levels ("high", "moderate", "low") and peak travel hours.

---

## 9. Admin Dashboard (`/api/admin`)

* **`GET /api/admin/stats`**: Real-time platform metrics and popular route rankings.
* **`GET /api/admin/users`**: User list with moderation controls (`PUT /api/admin/users/{id}/moderate`).
* **`PUT /api/admin/driver-verification/{id}/review`**: Approve or reject driver licence.
* **`PUT /api/admin/refunds/{id}/review`**: Approve or reject passenger refund requests.
* **`GET /api/admin/audit-logs`**: Complete audit trail of administrative moderation actions.
