from datetime import datetime, timedelta

def test_vehicle_management_and_duplicate_check(client, auth_headers_driver):
    # 1. Add vehicle
    vehicle_payload = {
        "make": "Hyundai",
        "model": "Verna",
        "year": 2023,
        "color": "Black",
        "license_plate": "PB08ZZ9999",
        "vehicle_type": "sedan",
        "seating_capacity": 5,
        "available_passenger_seats": 4
    }
    res = client.post("/api/vehicles", json=vehicle_payload, headers=auth_headers_driver)
    assert res.status_code == 201
    vehicle_id = res.json()["id"]

    # 2. Duplicate registration plate check
    res_dup = client.post("/api/vehicles", json=vehicle_payload, headers=auth_headers_driver)
    assert res_dup.status_code == 400
    assert "already registered" in res_dup.json()["detail"].lower()

    # 3. List my vehicles
    list_res = client.get("/api/vehicles", headers=auth_headers_driver)
    assert list_res.status_code == 200
    assert any(v["id"] == vehicle_id for v in list_res.json())

def test_publish_and_cancel_ride(client, auth_headers_driver):
    # Fetch driver vehicle
    vehicles_res = client.get("/api/vehicles", headers=auth_headers_driver)
    vehicle_id = vehicles_res.json()[0]["id"]

    dep_time = (datetime.utcnow() + timedelta(days=2)).isoformat()
    ride_payload = {
        "vehicle_id": vehicle_id,
        "pickup_title": "Jalandhar City Station",
        "pickup_latitude": 31.3260,
        "pickup_longitude": 75.5762,
        "destination_title": "Chandigarh Sector 43",
        "destination_latitude": 30.7180,
        "destination_longitude": 76.7450,
        "departure_time": dep_time,
        "total_seats": 4,
        "available_seats": 4,
        "price_per_seat_paise": 20000,
        "booking_mode": "manual_approval",
        "stops": [
            {
                "stop_order": 1,
                "stop_title": "Phagwara Sugar Mill Crossing",
                "latitude": 31.2240,
                "longitude": 75.7708,
                "price_from_pickup_paise": 5000
            }
        ]
    }

    res = client.post("/api/rides", json=ride_payload, headers=auth_headers_driver)
    assert res.status_code == 201
    ride = res.json()
    assert ride["available_seats"] == 4
    assert len(ride["stops"]) == 1

    # Cancel ride
    cancel_res = client.put(f"/api/rides/{ride['id']}/cancel", headers=auth_headers_driver)
    assert cancel_res.status_code == 200
    assert cancel_res.json()["status"] == "cancelled"
