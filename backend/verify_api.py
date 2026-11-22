import sys
import os

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

print("1. Importing app...")
from backend.app.main import app
print("2. App imported successfully!")

from backend.app.core.database import SessionLocal
from backend.app.models.user import User, UserRole
from backend.app.core.security import get_password_hash, verify_password, create_access_token

db = SessionLocal()
print("3. Querying admin user...")
admin = db.query(User).filter(User.role == UserRole.SUPER_ADMIN).first()
print(f"4. Found admin: {admin.email if admin else 'None'}")

print("5. Testing password verification...")
pw_ok = verify_password("ChaloAdmin@2026", admin.hashed_password)
print(f"6. Admin password valid: {pw_ok}")

print("7. Testing routing adapter...")
from backend.app.services.routing_adapter import RoutingAdapter
res = RoutingAdapter.get_route(31.3260, 75.5762, 30.7398, 76.7827)
print("8. Route result:", res["distance_km"], "km, duration:", res["duration_minutes"], "mins")

print("9. Testing local AI QA...")
from backend.app.services.ai_service import LocalAiService
ai_res = LocalAiService.answer_query(db, admin, "How do you calculate fuel cost?")
print("10. AI Reply preview:", ai_res["reply"][:80])

print("11. Testing CostCalculator...")
from backend.app.services.cost_calculator import CostCalculator
cost = CostCalculator.calculate_trip_cost(160.0, 16.0, 9600, 12000, 0, 3)
print("12. Cost calc:", cost)

print("13. Testing matching engine...")
from backend.app.services.matching_engine import MatchingEngine
from backend.app.models.ride import Ride
rides = db.query(Ride).all()
ranked = MatchingEngine.rank_rides(
    rides=rides,
    passenger_pickup_lat=31.2240,
    passenger_pickup_lng=75.7708,
    passenger_dest_lat=30.7398,
    passenger_dest_lng=76.7827,
    seats_needed=1
)
print(f"14. Matching engine found {len(ranked)} matched rides! Top score: {ranked[0]['match_score']}% ({ranked[0]['match_explanation']})")

db.close()
print("ALL VERIFICATIONS COMPLETED SUCCESSFULLY!")
