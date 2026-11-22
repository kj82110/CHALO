def test_cost_calculation_and_simulated_payment(client, auth_headers_passenger):
    # 1. Test fuel formula calculation:
    # 160 km / 16 kmpl = 10 Litres * Rs 96/L (9600 paise) = 96000 paise (Rs 960).
    # Tolls = 12000 paise (Rs 120).
    # Total = 108000 paise (Rs 1080).
    # 3 passengers + 1 driver = 4 occupants -> 108000 / 4 = 27000 paise (Rs 270/person).
    calc_res = client.post("/api/payments/calculate-cost", json={
        "distance_km": 160.0,
        "vehicle_mileage_kmpl": 16.0,
        "fuel_price_per_litre_paise": 9600,
        "estimated_tolls_paise": 12000,
        "estimated_parking_paise": 0,
        "passenger_count": 3
    })
    assert calc_res.status_code == 200
    data = calc_res.json()
    assert data["calculated_fuel_cost_paise"] == 96000
    assert data["total_estimated_cost_paise"] == 108000
    assert data["per_passenger_contribution_paise"] == 27000

def test_sos_and_emergency_contacts(client, auth_headers_passenger):
    # 1. Add emergency contact
    contact_res = client.post("/api/safety/emergency-contacts", json={
        "name": "Emergency Guardian",
        "phone": "9876543210",
        "relationship_type": "Parent"
    }, headers=auth_headers_passenger)
    assert contact_res.status_code == 201
    assert contact_res.json()["name"] == "Emergency Guardian"

    # 2. Trigger SOS
    sos_res = client.post("/api/safety/sos", json={
        "latitude": 31.2240,
        "longitude": 75.7708,
        "address": "NH44 Near Phagwara Toll",
        "battery_percentage": 78
    }, headers=auth_headers_passenger)
    assert sos_res.status_code == 201
    assert sos_res.json()["status"] == "triggered"
    assert sos_res.json()["battery_percentage"] == 78

def test_local_ai_assistant(client, auth_headers_passenger):
    res = client.post("/api/ai/chat", json={
        "message": "How do you calculate fuel cost?"
    }, headers=auth_headers_passenger)
    assert res.status_code == 200
    reply = res.json()["reply"]
    assert "Fuel Cost =" in reply
    assert "Mileage" in reply
