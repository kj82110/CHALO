import os
import sys
from datetime import datetime, timedelta

# Ensure python path is set
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from backend.app.core.database import SessionLocal, Base, engine
from backend.app.core.security import get_password_hash
from backend.app.models.user import User, UserProfile, UserPreference, UserRole
from backend.app.models.vehicle import Vehicle, DriverVerification, VehicleVerification, VerificationStatus, VehicleType
from backend.app.models.ride import Ride, RideStop, RideStatus, BookingMode
from backend.app.models.booking import Booking, BookingPassenger, BookingStatus
from backend.app.models.communication import Conversation, ConversationMember, Message, Notification, NotificationType
from backend.app.models.trip import Trip, TripStatus
from backend.app.models.payment import RideCost, Payment, PaymentStatus, PaymentMethod
from backend.app.models.safety import EmergencyContact, SosEvent, SosStatus
from backend.app.models.community import Community, CommunityMember, Referral, CommunityCategory, CommunityMemberRole, MemberStatus
from backend.app.models.review import Review
from backend.app.models.ai import RiskAssessment, RiskLevel, RiskStatus

def seed():
    print("Beginning CHALO Database Seeding...")
    db = SessionLocal()

    # Clear existing data safely
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)

    password_hash = get_password_hash("ChaloPass@2026")
    admin_password_hash = get_password_hash("ChaloAdmin@2026")

    # 1. ADMIN USER
    admin = User(
        email="admin@chalo.app",
        phone="9876500000",
        hashed_password=admin_password_hash,
        full_name="CHALO Super Admin",
        role=UserRole.SUPER_ADMIN,
        is_active=True,
        is_verified=True
    )
    db.add(admin)
    db.flush()

    admin_profile = UserProfile(user_id=admin.id, city="Chandigarh", bio="System Administrator", rating_average=500, rating_count=10)
    admin_pref = UserPreference(user_id=admin.id, language="en", theme="system", active_mode="driver")
    db.add_all([admin_profile, admin_pref])

    # 2. DRIVERS
    # Driver 1: Vikram Singh (Jalandhar -> Chandigarh)
    driver1 = User(
        email="vikram.driver@chalo.app",
        phone="9876511111",
        hashed_password=password_hash,
        full_name="Vikram Singh",
        role=UserRole.DRIVER,
        is_active=True,
        is_verified=True
    )
    db.add(driver1)
    db.flush()

    p_d1 = UserProfile(user_id=driver1.id, city="Jalandhar", bio="Daily commuter to Chandigarh IT Park. Safe & smooth drive.", rating_average=490, rating_count=42)
    pref_d1 = UserPreference(user_id=driver1.id, language="en", theme="system", active_mode="driver", allow_music=True, allow_smoking=False)
    db.add_all([p_d1, pref_d1])

    v1 = Vehicle(
        driver_id=driver1.id,
        make="Maruti Suzuki",
        model="Swift Dzire",
        year=2022,
        color="Silver",
        license_plate="PB08AB1234",
        vehicle_type=VehicleType.SEDAN,
        seating_capacity=5,
        available_passenger_seats=4,
        is_active=True,
        is_verified=True
    )
    db.add(v1)
    db.flush()

    dv1 = DriverVerification(
        user_id=driver1.id,
        license_number="DL-08-20180012345",
        review_status=VerificationStatus.APPROVED,
        reviewed_by_id=admin.id,
        reviewed_at=datetime.utcnow()
    )
    vv1 = VehicleVerification(
        vehicle_id=v1.id,
        registration_certificate_number="RC-PB08-1234-9988",
        insurance_policy_number="INS-HDFC-991283",
        review_status=VerificationStatus.APPROVED,
        reviewed_by_id=admin.id,
        reviewed_at=datetime.utcnow()
    )
    db.add_all([dv1, vv1])

    # Driver 2: Ananya Sharma (LPU Phagwara -> Chandigarh, Women-Only)
    driver2 = User(
        email="ananya.driver@chalo.app",
        phone="9876522222",
        hashed_password=password_hash,
        full_name="Ananya Sharma",
        role=UserRole.DRIVER,
        is_active=True,
        is_verified=True
    )
    db.add(driver2)
    db.flush()

    p_d2 = UserProfile(user_id=driver2.id, city="Phagwara", bio="PhD Scholar at LPU. Offering verified women-only rides.", rating_average=500, rating_count=18)
    pref_d2 = UserPreference(user_id=driver2.id, language="hi", theme="light", active_mode="driver", women_only_pref=True)
    db.add_all([p_d2, pref_d2])

    v2 = Vehicle(
        driver_id=driver2.id,
        make="Hyundai",
        model="Creta",
        year=2023,
        color="Polar White",
        license_plate="CH01CD5678",
        vehicle_type=VehicleType.SUV,
        seating_capacity=5,
        available_passenger_seats=3,
        is_active=True,
        is_verified=True
    )
    db.add(v2)
    db.flush()

    # Driver 3: Rohit Verma (Amritsar -> Ludhiana)
    driver3 = User(
        email="rohit.driver@chalo.app",
        phone="9876533333",
        hashed_password=password_hash,
        full_name="Rohit Verma",
        role=UserRole.DRIVER,
        is_active=True,
        is_verified=True
    )
    db.add(driver3)
    db.flush()

    p_d3 = UserProfile(user_id=driver3.id, city="Amritsar", bio="Software Consultant. Clean electric car.", rating_average=480, rating_count=29)
    pref_d3 = UserPreference(user_id=driver3.id, language="en", theme="dark", active_mode="driver")
    db.add_all([p_d3, pref_d3])

    v3 = Vehicle(
        driver_id=driver3.id,
        make="Tata",
        model="Nexon EV",
        year=2024,
        color="Teal Blue",
        license_plate="PB02EF9012",
        vehicle_type=VehicleType.ELECTRIC,
        seating_capacity=5,
        available_passenger_seats=4,
        is_active=True,
        is_verified=True
    )
    db.add(v3)
    db.flush()

    # 3. PASSENGERS
    # Passenger 1: Kavya Joshi
    user1 = User(
        email="kavya.passenger@chalo.app",
        phone="9876544444",
        hashed_password=password_hash,
        full_name="Kavya Joshi",
        role=UserRole.PASSENGER,
        is_active=True,
        is_verified=True
    )
    db.add(user1)
    db.flush()
    p_u1 = UserProfile(user_id=user1.id, city="Phagwara", bio="Frequent weekend traveler between Phagwara and Chandigarh.", rating_average=500, rating_count=12)
    pref_u1 = UserPreference(user_id=user1.id, language="en", theme="system", active_mode="passenger")
    em_u1 = EmergencyContact(user_id=user1.id, name="Papa", phone="9876599999", relationship_type="Family")
    db.add_all([p_u1, pref_u1, em_u1])

    # Passenger 2: Simran Kaur
    user2 = User(
        email="simran.passenger@chalo.app",
        phone="9876555555",
        hashed_password=password_hash,
        full_name="Simran Kaur",
        role=UserRole.PASSENGER,
        is_active=True,
        is_verified=True
    )
    db.add(user2)
    db.flush()
    p_u2 = UserProfile(user_id=user2.id, city="Jalandhar", bio="Student at LPU.", rating_average=490, rating_count=8)
    pref_u2 = UserPreference(user_id=user2.id, language="hi", theme="light", active_mode="passenger", women_only_pref=True)
    db.add_all([p_u2, pref_u2])

    # 4. PUBLISHED RIDES
    # Ride 1: Jalandhar -> Chandigarh with intermediate stop at Phagwara (Demonstrates overlapping match!)
    dep_time1 = datetime.utcnow() + timedelta(days=1, hours=8)
    ride1 = Ride(
        driver_id=driver1.id,
        vehicle_id=v1.id,
        pickup_title="Jalandhar City Bus Stand",
        pickup_latitude=31.3260,
        pickup_longitude=75.5762,
        destination_title="Chandigarh Sector 17 ISBT",
        destination_latitude=30.7398,
        destination_longitude=76.7827,
        departure_time=dep_time1,
        estimated_distance_km=148.0,
        estimated_duration_minutes=150,
        total_seats=4,
        available_seats=3,
        price_per_seat_paise=22000, # Rs 220
        booking_mode=BookingMode.INSTANT,
        status=RideStatus.PUBLISHED,
        allow_music=True,
        allow_smoking=False,
        has_ac=True,
        luggage_size="medium",
        women_only=False
    )
    db.add(ride1)
    db.flush()

    # Intermediate stop at Phagwara (Coordinates: 31.2240, 75.7708)
    stop1 = RideStop(
        ride_id=ride1.id,
        stop_order=1,
        stop_title="Phagwara LPU Main Gate NH44",
        latitude=31.2240,
        longitude=75.7708,
        estimated_arrival_time=dep_time1 + timedelta(minutes=30),
        price_from_pickup_paise=5000 # Rs 50 for local stop
    )
    db.add(stop1)

    cost1 = RideCost(
        ride_id=ride1.id,
        distance_km=148.0,
        vehicle_mileage_kmpl=18.0,
        fuel_price_per_litre_paise=9600,
        calculated_fuel_cost_paise=78933,
        estimated_tolls_paise=12000,
        estimated_parking_paise=0,
        total_estimated_cost_paise=90933,
        cost_sharing_method="equal_split",
        per_passenger_contribution_paise=22733
    )
    db.add(cost1)

    # Ride 2: Women-only ride Phagwara -> Chandigarh
    dep_time2 = datetime.utcnow() + timedelta(days=2, hours=9)
    ride2 = Ride(
        driver_id=driver2.id,
        vehicle_id=v2.id,
        pickup_title="Phagwara LPU Campus Gate 1",
        pickup_latitude=31.2240,
        pickup_longitude=75.7708,
        destination_title="Chandigarh Elante Mall",
        destination_latitude=30.7055,
        destination_longitude=76.8013,
        departure_time=dep_time2,
        estimated_distance_km=125.0,
        estimated_duration_minutes=130,
        total_seats=3,
        available_seats=3,
        price_per_seat_paise=25000, # Rs 250
        booking_mode=BookingMode.MANUAL_APPROVAL,
        status=RideStatus.PUBLISHED,
        allow_music=True,
        allow_smoking=False,
        has_ac=True,
        luggage_size="large",
        women_only=True
    )
    db.add(ride2)

    # 5. SAMPLE CONFIRMED BOOKING
    booking1 = Booking(
        booking_reference="CHL-BK-2026-A109B",
        ride_id=ride1.id,
        passenger_id=user1.id,
        seats_booked=1,
        total_price_paise=22000,
        status=BookingStatus.CONFIRMED
    )
    db.add(booking1)
    db.flush()

    bp1 = BookingPassenger(booking_id=booking1.id, passenger_name="Kavya Joshi", passenger_phone="9876544444")
    db.add(bp1)

    pay1 = Payment(
        booking_id=booking1.id,
        user_id=user1.id,
        amount_paise=22000,
        payment_method=PaymentMethod.SIMULATED_UPI,
        status=PaymentStatus.SUCCESSFUL,
        transaction_reference="TXN-SIM-2026-99011",
        simulated_gateway_response="UPI_SUCCESS_SIMULATED"
    )
    db.add(pay1)

    # 6. SAMPLE CONVERSATION & MESSAGES
    conv1 = Conversation(
        ride_id=ride1.id,
        title="Ride Chat: Jalandhar -> Chandigarh"
    )
    db.add(conv1)
    db.flush()

    cm1 = ConversationMember(conversation_id=conv1.id, user_id=driver1.id, joined_at=datetime.utcnow(), last_read_at=datetime.utcnow())
    cm2 = ConversationMember(conversation_id=conv1.id, user_id=user1.id, joined_at=datetime.utcnow(), last_read_at=datetime.utcnow())
    db.add_all([cm1, cm2])

    msg1 = Message(conversation_id=conv1.id, sender_id=user1.id, message_text="Hi Vikram! I will be waiting near the main gate. See you tomorrow!", is_read=True)
    msg2 = Message(conversation_id=conv1.id, sender_id=driver1.id, message_text="Hello Kavya! Sounds great, I'll be there right on time in the silver Dzire.", is_read=True)
    db.add_all([msg1, msg2])

    # 7. COMMUNITIES
    comm1 = Community(
        name="Lovely Professional University (LPU)",
        description="Official student and faculty carpooling circle for LPU Jalandhar-Delhi GT Road.",
        category=CommunityCategory.COLLEGE,
        domain_rule="@lpu.in",
        created_by_id=admin.id
    )
    comm2 = Community(
        name="Infosys Chandigarh Development Center",
        description="Daily IT Park Chandigarh carpool community for Infoscions.",
        category=CommunityCategory.OFFICE,
        domain_rule="@infosys.com",
        created_by_id=admin.id
    )
    db.add_all([comm1, comm2])
    db.flush()

    cmem1 = CommunityMember(community_id=comm1.id, user_id=user1.id, role=CommunityMemberRole.MEMBER, status=MemberStatus.ACTIVE)
    cmem2 = CommunityMember(community_id=comm1.id, user_id=driver2.id, role=CommunityMemberRole.MODERATOR, status=MemberStatus.ACTIVE)
    db.add_all([cmem1, cmem2])

    # 8. RISK ASSESSMENTS
    ra1 = RiskAssessment(
        user_id=driver1.id,
        risk_score=0.05,
        risk_level=RiskLevel.LOW,
        risk_factors='["Fully verified identity", "Valid driving licence approved", "High completion rate"]',
        status=RiskStatus.CLEAN,
        admin_reviewed=True
    )
    db.add(ra1)

    db.commit()
    db.close()

    # Also ensure the 8 realistic campus demo routes exist without duplicating
    from backend.app.services.demo_seed import seed_demo_campus_rides
    demo_db = SessionLocal()
    try:
        seed_demo_campus_rides(demo_db)
    finally:
        demo_db.close()

    print("CHALO Database Seeded Successfully with rich sample accounts, rides, bookings, and communities!")

if __name__ == "__main__":
    seed()
