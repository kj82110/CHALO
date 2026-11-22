from datetime import datetime, timedelta

def test_route_matching_and_booking_workflow(client, auth_headers_driver, auth_headers_passenger):
    # 1. Create a vehicle and published ride
    v_res = client.post("/api/vehicles", json={
        "make": "Maruti",
        "model": "Brezza",
        "year": 2023,
        "color": "Red",
        "license_plate": "PB10XY1111",
        "seating_capacity": 5,
        "available_passenger_seats": 2
    }, headers=auth_headers_driver)
    vehicle_id = v_res.json()["id"]

    dep_time = (datetime.utcnow() + timedelta(days=1)).isoformat()
    ride_res = client.post("/api/rides", json={
        "vehicle_id": vehicle_id,
        "pickup_title": "Jalandhar Bus Stand",
        "pickup_latitude": 31.3260,
        "pickup_longitude": 75.5762,
        "destination_title": "Chandigarh Sector 17",
        "destination_latitude": 30.7398,
        "destination_longitude": 76.7827,
        "departure_time": dep_time,
        "total_seats": 2,
        "available_seats": 2,
        "price_per_seat_paise": 20000,
        "booking_mode": "manual_approval",
        "stops": [
            {
                "stop_order": 1,
                "stop_title": "Phagwara Bypass NH44",
                "latitude": 31.2240,
                "longitude": 75.7708,
                "price_from_pickup_paise": 5000
            }
        ]
    }, headers=auth_headers_driver)
    ride_id = ride_res.json()["id"]

    # 2. Test Advanced Route Matching:
    # Passenger searches from Phagwara (31.2240, 75.7708) to Chandigarh (30.7398, 76.7827)
    match_res = client.get("/api/search/match", params={
        "pickup_lat": 31.2240,
        "pickup_lng": 75.7708,
        "dest_lat": 30.7398,
        "dest_lng": 76.7827,
        "seats_needed": 1
    })
    assert match_res.status_code == 200
    matches = match_res.json()
    assert len(matches) > 0
    matched_ride = next((m for m in matches if m["ride"]["id"] == ride_id), None)
    assert matched_ride is not None
    assert matched_ride["match_score"] > 60
    assert "route overlaps" in matched_ride["match_explanation"].lower() or "exact route" in matched_ride["match_explanation"].lower()

    # 3. Passenger creates a booking request for 2 seats
    bk_res = client.post("/api/bookings", json={
        "ride_id": ride_id,
        "seats_booked": 2,
        "passengers": [
            {"passenger_name": "Kavya", "passenger_phone": "9100000002"},
            {"passenger_name": "Friend", "passenger_phone": "9100000009"}
        ]
    }, headers=auth_headers_passenger)
    assert bk_res.status_code == 201
    booking = bk_res.json()
    assert booking["status"] == "pending"
    assert booking["seats_booked"] == 2
    booking_id = booking["id"]

    # 4. Driver approves booking -> available seats should drop from 2 to 0
    appr_res = client.put(f"/api/bookings/{booking_id}/approve", headers=auth_headers_driver)
    assert appr_res.status_code == 200
    assert appr_res.json()["status"] == "confirmed"

    # Verify ride is now fully booked
    ride_check = client.get(f"/api/rides/{ride_id}")
    assert ride_check.json()["available_seats"] == 0
    assert ride_check.json()["status"] == "fully_booked"

    # 5. Overbooking prevention: Another booking request must be rejected with insufficient seats
    overbook_res = client.post("/api/bookings", json={
        "ride_id": ride_id,
        "seats_booked": 1
    }, headers=auth_headers_passenger)
    assert overbook_res.status_code == 400
    assert "not open for bookings" in overbook_res.json()["detail"].lower() or "available" in overbook_res.json()["detail"].lower()
