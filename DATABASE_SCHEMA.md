# CHALO Database Relationship & Schema Documentation

The CHALO relational database is implemented using SQLite with SQLAlchemy ORM models and Alembic migrations. All monetary values are strictly represented in integer paise (e.g. 15000 paise = ₹150.00) to prevent floating-point rounding errors. Timestamps are stored in UTC.

---

## 1. Entity-Relationship Overview

```mermaid
erDiagram
    users ||--o| user_profiles : "has"
    users ||--o| user_preferences : "has"
    users ||--o{ vehicles : "owns"
    users ||--o| driver_verifications : "submits"
    users ||--o{ emergency_contacts : "has"
    users ||--o{ rides : "publishes"
    users ||--o{ bookings : "reserves"
    users ||--o{ reviews : "writes/receives"
    users ||--o{ notifications : "receives"
    
    vehicles ||--o| vehicle_verifications : "verified via"
    vehicles ||--o{ rides : "used in"
    
    rides ||--o{ ride_stops : "has waypoints"
    rides ||--o{ bookings : "receives bookings"
    rides ||--o| trips : "tracks execution"
    rides ||--o| ride_costs : "cost breakdown"
    
    bookings ||--o{ booking_passengers : "contains"
    bookings ||--o| payments : "paid via"
    
    payments ||--o{ refunds : "can request"
    
    conversations ||--o{ conversation_members : "includes"
    conversations ||--o{ messages : "stores"
    users ||--o{ device_tokens : "registers"
    
    communities ||--o{ community_members : "has"
    users ||--o{ referrals : "refers"
```

---

## 2. Table Specifications

### A. Authentication & User Management
* **`users`**:
  - `id` (INTEGER, PK): Unique user identifier.
  - `email` (VARCHAR(255), UNIQUE, INDEX): Account email address.
  - `phone` (VARCHAR(20), UNIQUE, INDEX): Phone number (10-15 digits).
  - `hashed_password` (VARCHAR(255)): Bcrypt cryptographic hash.
  - `full_name` (VARCHAR(100)): User display name.
  - `role` (ENUM: `passenger`, `driver`, `admin`, `super_admin`).
  - `is_active` (BOOLEAN): Soft-deletion/suspension state.
  - `is_verified` (BOOLEAN): Identity approval flag.
  - `created_at`, `updated_at` (DATETIME).
* **`user_profiles`**:
  - `id` (INTEGER, PK), `user_id` (INTEGER, FK -> users.id).
  - `bio` (TEXT), `city` (VARCHAR(100)), `profile_photo_url` (VARCHAR(500)).
  - `rating_average` (INTEGER): Rating scaled by 100 (e.g. 485 = 4.85 stars).
  - `rating_count` (INTEGER): Total received reviews.
* **`user_preferences`**:
  - `language` (VARCHAR(10), default 'en'), `theme` ('system', 'light', 'dark'), `active_mode` ('passenger', 'driver').
  - `women_only_pref`, `allow_smoking`, `allow_music`, `allow_pets`, `notifications_enabled` (BOOLEAN).
* **`otp_verifications`**:
  - `phone_or_email`, `otp_code`, `otp_type`, `expires_at`, `is_used`, `attempts_count`.

### B. Vehicles & Driver Verification
* **`vehicles`**:
  - `id`, `driver_id` (FK -> users.id), `make`, `model`, `year`, `color`.
  - `license_plate` (VARCHAR(30), UNIQUE, INDEX).
  - `vehicle_type` (ENUM: `sedan`, `hatchback`, `suv`, `van`, `electric`).
  - `seating_capacity`, `available_passenger_seats`.
  - `is_verified`, `is_active`.
* **`driver_verifications`**:
  - `user_id` (FK -> users.id), `license_number` (UNIQUE), `review_status` (`not_submitted`, `pending`, `approved`, `rejected`), `reviewed_by_id` (FK -> users.id).
* **`vehicle_verifications`**:
  - `vehicle_id` (FK -> vehicles.id), `registration_certificate_number`, `insurance_policy_number`, `review_status`.

### C. Rides & Route Matching
* **`rides`**:
  - `driver_id` (FK -> users.id), `vehicle_id` (FK -> vehicles.id).
  - `pickup_title`, `pickup_latitude`, `pickup_longitude`.
  - `destination_title`, `destination_latitude`, `destination_longitude`.
  - `departure_time` (DATETIME), `estimated_distance_km` (FLOAT), `estimated_duration_minutes` (INTEGER).
  - `total_seats`, `available_seats`, `price_per_seat_paise` (INTEGER).
  - `booking_mode` (`instant`, `manual_approval`).
  - `status` (`draft`, `published`, `fully_booked`, `in_progress`, `completed`, `cancelled`), `is_demo` (BOOLEAN, distinguishes demo routes from user rides).
* **`ride_stops`**:
  - `ride_id` (FK -> rides.id), `stop_order`, `stop_title`, `latitude`, `longitude`, `price_from_pickup_paise`.
* **`recurring_rides`**:
  - `driver_id`, `vehicle_id`, `departure_time_of_day`, `days_of_week` ("mon,tue,wed"), `start_date`, `end_date`.

### D. Concurrency-Safe Bookings
* **`bookings`**:
  - `id`, `booking_reference` (VARCHAR(30), UNIQUE, INDEX, e.g. "CHL-BK-2026-X9A").
  - `ride_id` (FK -> rides.id), `passenger_id` (FK -> users.id).
  - `seats_booked` (INTEGER), `total_price_paise` (INTEGER).
  - `status` (`pending`, `confirmed`, `rejected`, `cancelled`, `completed`).
* **`booking_passengers`**:
  - `booking_id` (FK -> bookings.id), `passenger_name`, `passenger_phone`, `age`, `gender`.

### E. Financial & Cost Sharing
* **`ride_costs`**:
  - `ride_id` (FK -> rides.id), `distance_km`, `vehicle_mileage_kmpl`, `fuel_price_per_litre_paise`, `calculated_fuel_cost_paise`, `estimated_tolls_paise`, `per_passenger_contribution_paise`.
* **`payments`**:
  - `booking_id` (FK -> bookings.id), `amount_paise`, `payment_method` (`simulated_upi`, `simulated_card`, `cash`), `status` (`pending`, `successful`, `failed`, `refunded`), `transaction_reference`.
* **`refunds`**:
  - `payment_id` (FK -> payments.id), `amount_paise`, `reason`, `status` (`pending`, `approved`, `rejected`), `requester_id`, `reviewed_by_id`.

### F. Safety, SOS & Communities
* **`emergency_contacts`**:
  - `user_id` (FK -> users.id), `name`, `phone`, `relationship_type`.
* **`sos_events`**:
  - `user_id` (FK -> users.id), `latitude`, `longitude`, `battery_percentage`, `status` (`triggered`, `resolved`, `false_alarm`).
* **`communities`** & **`community_members`**:
  - College & office circles (`Lovely Professional University`, `Infosys Chandigarh`), domain rule verification, member roles.

### G. Real-Time Chat, Notifications & Push Tokens (Upgraded Schema – 37 Tables Total)
* **`conversations`**: Added `direct_key` (VARCHAR(120), UNIQUE, INDEX) for private per-passenger ride inquiries and direct messaging.
* **`messages`**: Added `client_msg_id` (deduplication), `status` (`sent` / `delivered` / `read`), `delivered_at`, and `read_at`.
* **`notifications`**: Added `sender_id`, `sender_name`, `conversation_id`, `ride_id`, and `dedupe_key` for click-to-chat deep linking and duplicate prevention.
* **`device_tokens`**: `id` (PK), `user_id` (FK -> `users.id`), `token` (UNIQUE), `platform`, `device_name`, `is_active`, `last_seen_at` for multi-device Firebase Cloud Messaging (HTTP v1).
* **Alembic Migrations:** `62c089a62af4_initial_schema` -> `4d013b6f73b1_update_relationship_foreign_keys` -> `9f8e7d6c5b4a_upgrade_chat_fcm_demo_rides`.
