import pytest
import os
import sys

# Ensure backend package can be imported
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from backend.app.core.database import Base, get_db
from backend.app.main import app
from backend.app.core.security import get_password_hash, create_access_token
from backend.app.models.user import User, UserProfile, UserPreference, UserRole

TEST_DATABASE_URL = "sqlite:///./backend/data/test_chalo.db"

engine = create_engine(TEST_DATABASE_URL, connect_args={"check_same_thread": False})
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

@pytest.fixture(scope="session", autouse=True)
def setup_test_db():
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)
    if os.path.exists("./backend/data/test_chalo.db"):
        try:
            os.remove("./backend/data/test_chalo.db")
        except Exception:
            pass

@pytest.fixture
def db():
    db_session = TestingSessionLocal()
    try:
        yield db_session
    finally:
        db_session.close()

@pytest.fixture
def client(db):
    def override_get_db():
        try:
            yield db
        finally:
            pass
    app.dependency_overrides[get_db] = override_get_db
    test_client = TestClient(app)
    yield test_client
    app.dependency_overrides.clear()

@pytest.fixture
def auth_headers_driver(db):
    user = db.query(User).filter(User.email == "driver_test@chalo.app").first()
    if not user:
        user = User(
            email="driver_test@chalo.app",
            phone="9100000001",
            hashed_password=get_password_hash("TestPass@123"),
            full_name="Driver Test",
            role=UserRole.DRIVER,
            is_active=True,
            is_verified=True
        )
        db.add(user)
        db.flush()
        db.add(UserProfile(user_id=user.id, city="Phagwara"))
        db.add(UserPreference(user_id=user.id, active_mode="driver"))
        db.commit()
        db.refresh(user)

    token = create_access_token(user.id)
    return {"Authorization": f"Bearer {token}"}

@pytest.fixture
def auth_headers_passenger(db):
    user = db.query(User).filter(User.email == "passenger_test@chalo.app").first()
    if not user:
        user = User(
            email="passenger_test@chalo.app",
            phone="9100000002",
            hashed_password=get_password_hash("TestPass@123"),
            full_name="Passenger Test",
            role=UserRole.PASSENGER,
            is_active=True,
            is_verified=True
        )
        db.add(user)
        db.flush()
        db.add(UserProfile(user_id=user.id, city="Phagwara"))
        db.add(UserPreference(user_id=user.id, active_mode="passenger"))
        db.commit()
        db.refresh(user)

    token = create_access_token(user.id)
    return {"Authorization": f"Bearer {token}"}

@pytest.fixture
def auth_headers_admin(db):
    user = db.query(User).filter(User.email == "admin_test@chalo.app").first()
    if not user:
        user = User(
            email="admin_test@chalo.app",
            phone="9100000003",
            hashed_password=get_password_hash("TestAdmin@123"),
            full_name="Admin Test",
            role=UserRole.SUPER_ADMIN,
            is_active=True,
            is_verified=True
        )
        db.add(user)
        db.flush()
        db.add(UserProfile(user_id=user.id, city="Chandigarh"))
        db.add(UserPreference(user_id=user.id, active_mode="driver"))
        db.commit()
        db.refresh(user)

    token = create_access_token(user.id)
    return {"Authorization": f"Bearer {token}"}
