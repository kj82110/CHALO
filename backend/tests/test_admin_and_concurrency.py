def test_admin_stats_and_rbac(client, auth_headers_admin, auth_headers_passenger):
    # 1. Non-admin accessing admin stats should be 403 Forbidden
    unauth_res = client.get("/api/admin/stats", headers=auth_headers_passenger)
    assert unauth_res.status_code == 403

    # 2. Admin accessing stats should succeed with real database counts
    auth_res = client.get("/api/admin/stats", headers=auth_headers_admin)
    assert auth_res.status_code == 200
    stats = auth_res.json()
    assert "total_users" in stats
    assert "total_drivers" in stats
    assert "total_vehicles" in stats
    assert "published_rides" in stats
    assert "popular_routes" in stats

def test_chat_membership_security(client, auth_headers_driver, auth_headers_passenger):
    # Attempting to access conversation without being a participant should be rejected
    res = client.get("/api/chat/conversations/99999/messages", headers=auth_headers_passenger)
    assert res.status_code == 403 or res.status_code == 404
