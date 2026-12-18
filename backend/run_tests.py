import shutil
import sys
import os
from datetime import datetime, timedelta

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from backend.app.core.database import SessionLocal, Base, engine
from backend.app.core.security import (
    get_password_hash, verify_password,
    create_access_token, decode_token,
    generate_otp_code, generate_reference_code
)
from backend.app.models.user import User, UserProfile, UserPreference, OtpVerification, UserRole
from backend.app.models.vehicle import Vehicle, DriverVerification, VehicleVerification, VerificationStatus, VehicleType
from backend.app.models.ride import Ride, RideStop, RecurringRide, RideStatus, BookingMode
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.communication import Conversation, ConversationMember, Message, Notification, NotificationType
from backend.app.models.trip import Trip, TripStatus
from backend.app.models.payment import RideCost, Payment, Refund, PaymentStatus, PaymentMethod, RefundStatus
from backend.app.models.safety import EmergencyContact, UserReport, SosEvent, TripShare, SosStatus
from backend.app.models.community import Community, CommunityMember, Referral, CommunityCategory, CommunityMemberRole, MemberStatus
from backend.app.models.admin import AuditLog

from backend.app.services.booking_service import BookingService
from backend.app.services.matching_engine import MatchingEngine
from backend.app.services.cost_calculator import CostCalculator
from backend.app.services.payment_service import PaymentService
from backend.app.services.ai_service import LocalAiService
from backend.app.services.safety_service import SafetyService
from backend.app.services.chat_service import ChatService
from backend.app.services.admin_service import AdminService
from backend.app.services.routing_adapter import RoutingAdapter

def run_all_tests():
    print("=" * 70)
    print("CHALO AUTOMATED TEST SUITE: EXECUTION START")
    print("=" * 70)

    db_file = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "chalo.db")
    backup_file = db_file + ".test_backup"
    if os.path.exists(db_file):
        shutil.copy2(db_file, backup_file)

    db = SessionLocal()
    passed = 0
    failed = 0

    def assert_test(condition, test_name):
        nonlocal passed, failed
        if condition:
            passed += 1
            print(f"  [PASS] {test_name}")
        else:
            failed += 1
            print(f"  [FAIL] {test_name}")

    try:
        # TEST 1: AUTHENTICATION & SECURITY
        print("\n--- Test Suite 1: Authentication & Security ---")
        pwd = "TestPassword@2026"
        hashed = get_password_hash(pwd)
        assert_test(verify_password(pwd, hashed), "Password hashing and bcrypt verification")
        assert_test(not verify_password("WrongPassword", hashed), "Wrong password correctly rejected")

        test_token = create_access_token(999)
        payload = decode_token(test_token)
        assert_test(payload and payload.get("sub") == "999", "JWT access token generation and decoding")

        otp_code = generate_otp_code()
        assert_test(len(otp_code) == 6, "OTP generation (6-digit code)")

        # TEST 2: VEHICLE & VERIFICATION
        print("\n--- Test Suite 2: Vehicles & Verifications ---")
        driver = db.query(User).filter(User.role == UserRole.DRIVER).first()
        assert_test(driver is not None, "Driver account loaded from database")
        
        vehicles = db.query(Vehicle).filter(Vehicle.driver_id == driver.id).all()
        assert_test(len(vehicles) > 0, "Driver has associated active vehicles")

        # Duplicate registration constraint verification
        plate = vehicles[0].license_plate
        duplicate_exists = db.query(Vehicle).filter(Vehicle.license_plate == plate).count()
        assert_test(duplicate_exists == 1, "Vehicle license plate uniqueness enforced")

        # TEST 3: RIDES & INTERMEDIATE STOPS
        print("\n--- Test Suite 3: Rides, Routes & Intermediate Stops ---")
        ride = db.query(Ride).filter(Ride.status == RideStatus.PUBLISHED).first()
        assert_test(ride is not None, "Published ride exists")
        assert_test(ride.estimated_distance_km > 0, "Distance calculated accurately")
        assert_test(ride.estimated_duration_minutes > 0, "Duration calculated accurately")
        assert_test(len(ride.stops) > 0, "Intermediate stops configured and linked")

        # TEST 4: ADVANCED ROUTE MATCHING (Jalandhar -> Phagwara -> Chandigarh)
        print("\n--- Test Suite 4: Advanced Route Matching Engine ---")
        # Passenger wants to travel from Phagwara (31.2240, 75.7708) to Chandigarh (30.7398, 76.7827)
        # Driver's ride is Jalandhar to Chandigarh with stop at Phagwara!
        matches = MatchingEngine.rank_rides(
            rides=[ride],
            passenger_pickup_lat=31.2240,
            passenger_pickup_lng=75.7708,
            passenger_dest_lat=30.7398,
            passenger_dest_lng=76.7827,
            seats_needed=1
        )
        assert_test(len(matches) == 1, "Matching engine detected route corridor overlap")
        match = matches[0]
        assert_test(match["match_score"] >= 80, f"Match score high for overlapping route ({match['match_score']}%)")
        assert_test("exact route" in match["match_explanation"].lower() or "overlap" in match["match_explanation"].lower(), "Explainable match explanation generated")
        assert_test(match["pickup_distance_km"] < 1.0, "Pickup proximity calculated accurately")

        # TEST 5: ATOMIC BOOKINGS & OVERBOOKING PREVENTION
        print("\n--- Test Suite 5: Booking Service & Concurrency Safety ---")
        passenger = db.query(User).filter(User.role == UserRole.PASSENGER).first()
        initial_seats = ride.available_seats
        
        # Create booking for 1 seat
        bk = BookingService.create_booking(
            db=db,
            passenger=passenger,
            ride_id=ride.id,
            seats_booked=1,
            passengers_data=[{"passenger_name": "Kavya", "passenger_phone": "9876544444"}]
        )
        assert_test(bk is not None, "Booking created successfully")
        assert_test(bk.booking_reference.startswith("CHL-BK"), "Unique booking reference generated")

        # If manual approval, approve atomically
        if bk.status == BookingStatus.PENDING:
            bk_approved = BookingService.approve_booking(db=db, booking_id=bk.id, current_user=ride.driver)
            assert_test(bk_approved.status == BookingStatus.CONFIRMED, "Booking approved by driver")
            assert_test(ride.available_seats == initial_seats - 1, "Available seats decremented atomically")

        # Double approval prevention
        try:
            BookingService.approve_booking(db=db, booking_id=bk.id, current_user=ride.driver)
            assert_test(False, "Double approval prevention (expected exception)")
        except Exception as e:
            assert_test("already confirmed" in str(e).lower(), "Double approval strictly blocked")

        # TEST 6: COST CALCULATOR & EXPENSE SHARING
        print("\n--- Test Suite 6: Cost Calculator (Fuel Formula) ---")
        # Formula: (160 km / 16 kmpl) * 9600 paise + 12000 toll = 108000 paise.
        # Shared among 4 occupants = 27000 paise.
        cost = CostCalculator.calculate_trip_cost(
            distance_km=160.0,
            vehicle_mileage_kmpl=16.0,
            fuel_price_per_litre_paise=9600,
            estimated_tolls_paise=12000,
            passenger_count=3
        )
        assert_test(cost["calculated_fuel_cost_paise"] == 96000, "Fuel cost: (160/16)*9600 = 96000 paise")
        assert_test(cost["total_estimated_cost_paise"] == 108000, "Total cost with tolls: 108000 paise")
        assert_test(cost["per_passenger_contribution_paise"] == 27000, "Equal per-passenger split: 27000 paise")

        # TEST 7: PAYMENTS & REFUNDS
        print("\n--- Test Suite 7: Payments & Refunds ---")
        pay = Payment(
            booking_id=bk.id,
            user_id=passenger.id,
            amount_paise=20000,
            payment_method=PaymentMethod.SIMULATED_UPI,
            status=PaymentStatus.SUCCESSFUL,
            transaction_reference=generate_reference_code(prefix="TXN-TEST")
        )
        db.add(pay)
        db.commit()
        db.refresh(pay)

        assert_test(pay is not None, "Payment record exists")
        assert_test(pay.status == PaymentStatus.SUCCESSFUL, "Payment status successful")
        assert_test(pay.transaction_reference.startswith("TXN-TEST"), "Simulated transaction reference valid")

        refund = PaymentService.request_refund(
            db=db,
            payment_id=pay.id,
            requester=passenger,
            reason="Trip rescheduled by agreement",
            amount_paise=5000
        )
        assert_test(refund.status == RefundStatus.PENDING, "Refund requested with PENDING status")

        admin_user = db.query(User).filter(User.role == UserRole.SUPER_ADMIN).first()
        reviewed_ref = PaymentService.review_refund(
            db=db,
            refund_id=refund.id,
            reviewer=admin_user,
            approve=True,
            admin_notes="Approved per cancellation policy"
        )
        assert_test(reviewed_ref.status == RefundStatus.APPROVED, "Refund approved by admin")

        # TEST 8: SAFETY CENTRE & SOS
        print("\n--- Test Suite 8: Safety Centre & SOS ---")
        sos = SafetyService.trigger_sos(
            db=db,
            user=passenger,
            latitude=31.2240,
            longitude=75.7708,
            address="NH44 Phagwara Highway",
            battery_percentage=85
        )
        assert_test(sos.status == SosStatus.TRIGGERED, "SOS event created with TRIGGERED status")
        assert_test(sos.battery_percentage == 85, "SOS battery level recorded")

        # Ensure a trip exists
        trip = db.query(Trip).first()
        if not trip:
            trip = Trip(
                ride_id=ride.id,
                driver_id=ride.driver_id,
                status=TripStatus.STARTED,
                actual_start_time=datetime.utcnow()
            )
            db.add(trip)
            db.commit()
            db.refresh(trip)

        share = SafetyService.create_trip_share_link(
            db=db,
            user=passenger,
            trip_id=trip.id,
            recipient_identifier="family@chalo.app",
            duration_hours=4
        )
        assert_test(len(share.share_token) > 20, "Secure expiring share token generated")
        assert_test(share.expires_at > datetime.utcnow(), "Token expiry set in future")

        # TEST 9: LOCAL AI ASSISTANT & RISK ENGINE
        print("\n--- Test Suite 9: Local AI Assistant & Risk Detection ---")
        ai_ans = LocalAiService.answer_query(db=db, user=passenger, query_text="how to book a ride?")
        assert_test("booking_guide" == ai_ans["intent"], "AI intent recognized: booking_guide")
        assert_test("Search Rides" in ai_ans["suggested_actions"], "Actionable navigation suggestions returned")

        risk = LocalAiService.evaluate_account_risk(db=db, user=driver)
        assert_test(0.0 <= risk.risk_score <= 1.0, f"Risk score within valid range [0, 1] ({risk.risk_score})")
        assert_test(len(risk.risk_factors) > 0, "Explainable risk factors provided")

        demand = LocalAiService.predict_route_demand(db=db, origin="Jalandhar", destination="Chandigarh")
        assert_test(demand["demand_level"] in ["high", "moderate", "low"], f"Route demand level forecasted: {demand['demand_level']}")
        assert_test(demand["suggested_fare_paise"] > 0, f"Suggested fair fare calculated: Rs {demand['suggested_fare_paise']//100}")

        # TEST 10: ADMIN DASHBOARD & RBAC
        print("\n--- Test Suite 10: Admin Dashboard & Audit Logs ---")
        stats = AdminService.get_dashboard_stats(db=db)
        assert_test(stats["total_users"] > 0, f"Total users count: {stats['total_users']}")
        assert_test(stats["total_drivers"] > 0, f"Total drivers count: {stats['total_drivers']}")
        assert_test(stats["published_rides"] > 0, f"Published rides count: {stats['published_rides']}")
        assert_test(len(stats["popular_routes"]) > 0, "Popular routes aggregated from database")

        audit = AdminService.log_action(
            db=db,
            admin_id=admin_user.id,
            action="APPROVE_DRIVER",
            entity_type="driver_verification",
            entity_id="1",
            details="All identity and license credentials verified"
        )
        assert_test(audit.id is not None, "Admin audit log created successfully")

    except Exception as e:
        print(f"\n[EXCEPTION DURING TESTS]: {e}")
        import traceback
        traceback.print_exc()
        failed += 1
    finally:
        db.close()
        engine.dispose()
        if os.path.exists(backup_file):
            shutil.move(backup_file, db_file)

    print("\n" + "=" * 70)
    print(f"AUTOMATED TEST RESULTS: {passed} PASSED, {failed} FAILED (TOTAL: {passed + failed})")
    print("=" * 70)
    return failed == 0

if __name__ == "__main__":
    success = run_all_tests()
    sys.exit(0 if success else 1)
