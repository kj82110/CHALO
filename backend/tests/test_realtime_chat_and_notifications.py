from datetime import datetime, timedelta


def _login(client, email, password):
    res = client.post(
        "/api/auth/login",
        json={"email_or_phone": email, "password": password},
    )
    assert res.status_code == 200, res.text
    return res.json()["access_token"], res.json()["user"]


def test_realtime_two_account_websocket_chat_and_persistence(
    client, db, monkeypatch, auth_headers_driver, auth_headers_passenger
):
    from backend.app.api import chat as chat_api
    from backend.tests.conftest import TestingSessionLocal
    from backend.app.models.vehicle import Vehicle, VehicleType
    from backend.app.models.ride import Ride, RideStatus, BookingMode

    monkeypatch.setattr(chat_api, "SessionLocal", TestingSessionLocal)

    drv_token = auth_headers_driver["Authorization"].split(" ", 1)[1]
    pax_token = auth_headers_passenger["Authorization"].split(" ", 1)[1]
    drv_user = client.get("/api/users/me", headers=auth_headers_driver).json()
    pax_user = client.get("/api/users/me", headers=auth_headers_passenger).json()

    vehicle = db.query(Vehicle).filter(Vehicle.driver_id == drv_user["id"]).first()
    if not vehicle:
        vehicle = Vehicle(
            driver_id=drv_user["id"],
            make="Maruti",
            model="Swift",
            year=2023,
            color="White",
            license_plate="PB08CHAT01",
            vehicle_type=VehicleType.SEDAN,
            seating_capacity=5,
            available_passenger_seats=4,
            is_active=True,
            is_verified=True,
        )
        db.add(vehicle)
        db.commit()
        db.refresh(vehicle)

    ride = Ride(
        driver_id=drv_user["id"],
        vehicle_id=vehicle.id,
        pickup_title="LPU Campus Gate 1",
        pickup_latitude=31.2554,
        pickup_longitude=75.7049,
        destination_title="Jalandhar Bus Stand",
        destination_latitude=31.3218,
        destination_longitude=75.5792,
        departure_time=datetime.utcnow() + timedelta(days=1),
        estimated_distance_km=18.0,
        estimated_duration_minutes=28,
        total_seats=4,
        available_seats=3,
        price_per_seat_paise=6000,
        booking_mode=BookingMode.INSTANT,
        status=RideStatus.PUBLISHED,
        is_demo=False,
    )
    db.add(ride)
    db.commit()
    db.refresh(ride)

    # 1. Passenger opens inquiry chat for published ride (without needing pre-existing booking)
    conv_res = client.get(f"/api/chat/rides/{ride.id}", headers=auth_headers_passenger)
    assert conv_res.status_code == 200, conv_res.text
    conv_id = conv_res.json()["id"]

    # 2. Driver connects live to WebSocket; Passenger sends -> Driver receives instantaneously
    with client.websocket_connect(f"/api/chat/ws/{conv_id}?token={drv_token}") as ws_drv:
        res1 = client.post(
            f"/api/chat/conversations/{conv_id}/messages",
            json={
                "message_text": "Are you available for tomorrow's ride?",
                "client_msg_id": "pax-msg-001",
            },
            headers=auth_headers_passenger,
        )
        assert res1.status_code == 200, res1.text

        # Duplicate send with same client_msg_id must NOT create a duplicate row
        res_dup = client.post(
            f"/api/chat/conversations/{conv_id}/messages",
            json={
                "message_text": "Are you available for tomorrow's ride?",
                "client_msg_id": "pax-msg-001",
            },
            headers=auth_headers_passenger,
        )
        assert res_dup.status_code == 200

        drv_frame = ws_drv.receive_json()
        assert drv_frame["event"] == "new_message"
        assert drv_frame["message_text"] == "Are you available for tomorrow's ride?"
        assert drv_frame["sender_id"] == pax_user["id"]
        assert drv_frame["status"] in ("delivered", "read")

    # 3. Passenger connects live to WebSocket; Driver replies over WebSocket -> Passenger receives
    with client.websocket_connect(f"/api/chat/ws/{conv_id}?token={pax_token}") as ws_pax:
        res2 = client.post(
            f"/api/chat/conversations/{conv_id}/messages",
            json={
                "message_text": "Yes! Leaving LPU Gate 1 at 8:30 AM.",
                "client_msg_id": "drv-msg-001",
            },
            headers=auth_headers_driver,
        )
        assert res2.status_code == 200

        pax_frame = ws_pax.receive_json()
        assert pax_frame["event"] == "new_message"
        assert pax_frame["sender_id"] == drv_user["id"]
        assert pax_frame["message_text"] == "Yes! Leaving LPU Gate 1 at 8:30 AM."

    # 3. Verify persistence & deduplication after closing sockets
    hist_res = client.get(
        f"/api/chat/conversations/{conv_id}/messages", headers=auth_headers_passenger
    )
    assert hist_res.status_code == 200
    history = hist_res.json()
    assert len(history) == 2
    assert history[0]["message_text"] == "Are you available for tomorrow's ride?"
    assert history[1]["message_text"] == "Yes! Leaving LPU Gate 1 at 8:30 AM."

    # 4. Offline user message delivery -> creates Notification + unread count
    offline_send = client.post(
        f"/api/chat/conversations/{conv_id}/messages",
        json={"message_text": "Please confirm seat 1.", "client_msg_id": "pax-offline-002"},
        headers=auth_headers_passenger,
    )
    assert offline_send.status_code == 200, offline_send.text

    unread_res = client.get("/api/notifications/unread-count", headers=auth_headers_driver)
    assert unread_res.status_code == 200
    counts = unread_res.json()
    assert counts["unread_notifications"] >= 1
    assert counts["unread_messages"] >= 1

    notifs_res = client.get("/api/notifications?unread_only=true", headers=auth_headers_driver)
    assert notifs_res.status_code == 200
    notifs = notifs_res.json()
    assert any(n["conversation_id"] == conv_id and n["sender_id"] == pax_user["id"] for n in notifs)

    # Marking all notifications read & opening conversation clears unread badges
    mark_res = client.put("/api/notifications/mark-all-read", headers=auth_headers_driver)
    assert mark_res.status_code == 200
    client.get(f"/api/chat/conversations/{conv_id}/messages", headers=auth_headers_driver)
    cleared_counts = client.get("/api/notifications/unread-count", headers=auth_headers_driver).json()
    assert cleared_counts["unread_notifications"] == 0
    assert cleared_counts["unread_messages"] == 0


def test_device_token_lifecycle_and_fcm_status(client, auth_headers_passenger):
    # Register token for device 1
    r1 = client.post(
        "/api/notifications/device-tokens",
        json={"token": "fcm_test_token_device_001_abcdefghij", "platform": "android", "device_name": "CPH2585"},
        headers=auth_headers_passenger,
    )
    assert r1.status_code == 200
    assert r1.json()["status"] == "registered"

    # Register second device for same user
    r2 = client.post(
        "/api/notifications/device-tokens",
        json={"token": "fcm_test_token_device_002_klmnopqrst", "platform": "android", "device_name": "Pixel"},
        headers=auth_headers_passenger,
    )
    assert r2.status_code == 200

    status_res = client.get("/api/notifications/fcm-status", headers=auth_headers_passenger)
    assert status_res.status_code == 200
    assert status_res.json()["active_device_tokens"] == 2

    # Logout / remove one token
    del_res = client.request(
        "DELETE",
        "/api/notifications/device-tokens",
        json={"token": "fcm_test_token_device_001_abcdefghij"},
        headers=auth_headers_passenger,
    )
    assert del_res.status_code == 200
    status_after = client.get("/api/notifications/fcm-status", headers=auth_headers_passenger).json()
    assert status_after["active_device_tokens"] == 1


def test_demo_campus_rides_idempotency_and_discover_filters(client, db, auth_headers_driver):
    from backend.app.services.demo_seed import seed_demo_campus_rides

    # Seed twice -> second call must insert 0 duplicates
    first_inserted = seed_demo_campus_rides(db)
    second_inserted = seed_demo_campus_rides(db)
    assert first_inserted == 8
    assert second_inserted == 0

    all_res = client.get("/api/rides/discover")
    assert all_res.status_code == 200
    rides = all_res.json()
    demo_rides = [r for r in rides if r["is_demo"] is True]
    assert len(demo_rides) == 8
    assert any(r["is_demo"] is False for r in rides)

    # Filter by destination & max price & sort by price_asc
    cheap_res = client.get("/api/rides/discover?max_price_paise=6500&sort_by=price_asc")
    assert cheap_res.status_code == 200
    cheap = cheap_res.json()
    assert len(cheap) >= 3
    prices = [r["price_per_seat_paise"] for r in cheap]
    assert prices == sorted(prices)
    assert all(p <= 6500 for p in prices)

    amritsar_res = client.get("/api/rides/discover?destination_query=Amritsar")
    assert amritsar_res.status_code == 200
    assert len(amritsar_res.json()) == 1
    assert "Amritsar" in amritsar_res.json()[0]["destination_title"]
