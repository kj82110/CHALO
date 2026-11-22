def test_signup_and_login(client):
    # 1. Signup
    signup_payload = {
        "email": "fresh_user@chalo.app",
        "phone": "9998887771",
        "password": "SecurePassword123",
        "full_name": "Fresh User",
        "city": "Jalandhar"
    }
    res = client.post("/api/auth/register", json=signup_payload)
    assert res.status_code == 201
    data = res.json()
    assert "access_token" in data
    assert data["user"]["email"] == "fresh_user@chalo.app"

    # 2. Duplicate registration check
    res_dup = client.post("/api/auth/register", json=signup_payload)
    assert res_dup.status_code == 400
    assert "already registered" in res_dup.json()["detail"].lower()

    # 3. Login success
    login_payload = {
        "email_or_phone": "fresh_user@chalo.app",
        "password": "SecurePassword123"
    }
    res_login = client.post("/api/auth/login", json=login_payload)
    assert res_login.status_code == 200
    assert "access_token" in res_login.json()

    # 4. Login wrong password
    res_wrong = client.post("/api/auth/login", json={
        "email_or_phone": "fresh_user@chalo.app",
        "password": "WrongPassword"
    })
    assert res_wrong.status_code == 401

def test_otp_flow(client):
    # 1. Request OTP
    req_res = client.post("/api/auth/otp/request", json={
        "phone_or_email": "9998887771",
        "otp_type": "registration"
    })
    assert req_res.status_code == 200
    assert "OTP sent successfully" in req_res.json()["message"]

    # 2. Verify with standard simulated dev OTP
    verify_res = client.post("/api/auth/otp/verify", json={
        "phone_or_email": "9998887771",
        "otp_code": "123456",
        "otp_type": "registration"
    })
    assert verify_res.status_code == 200
    assert verify_res.json()["verified"] is True
