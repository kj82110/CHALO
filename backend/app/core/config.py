import os
from pydantic_settings import BaseSettings
from typing import List

class Settings(BaseSettings):
    PROJECT_NAME: str = "CHALO Carpooling API"
    VERSION: str = "1.0.0"
    API_V1_STR: str = "/api"
    
    # Security
    SECRET_KEY: str = "chalo-secret-key-development-secure-random-token-2026-carpooling"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24 * 7  # 7 days
    REFRESH_TOKEN_EXPIRE_MINUTES: int = 60 * 24 * 30  # 30 days
    
    # Database
    DATABASE_URL: str = "sqlite:///./backend/data/chalo.db"
    
    # CORS
    BACKEND_CORS_ORIGINS: List[str] = [
        "http://localhost",
        "http://localhost:8080",
        "http://localhost:3000",
        "http://127.0.0.1",
        "http://127.0.0.1:8080",
        "http://127.0.0.1:3000",
        "*"
    ]
    
    # OTP & Simulation settings
    SIMULATED_OTP_MODE: bool = True
    SIMULATED_DEFAULT_OTP: str = "123456"
    OTP_EXPIRY_SECONDS: int = 300  # 5 minutes
    OTP_MAX_RESEND_LIMIT: int = 5
    
    # Emergency configuration
    EMERGENCY_NUMBER: str = "112"
    TEST_MODE_EMERGENCY: bool = True
    
    # Routing service
    ENABLE_REMOTE_OSRM: bool = False
    OSRM_ENDPOINT: str = "http://router.project-osrm.org/route/v1/driving"
    USE_OSRM_FALLBACK_HAVERSINE: bool = True
    
    # File storage
    UPLOAD_DIR: str = "./backend/data/uploads"
    MAX_FILE_SIZE_BYTES: int = 5 * 1024 * 1024  # 5 MB

    # Firebase Cloud Messaging (HTTP v1 via firebase-admin)
    FIREBASE_CREDENTIALS_PATH: str = ""
    FIREBASE_CREDENTIALS_JSON: str = ""

    class Config:
        env_file = ".env"
        case_sensitive = True

settings = Settings()

# Ensure required directories exist
os.makedirs(os.path.dirname(settings.DATABASE_URL.replace("sqlite:///", "")), exist_ok=True)
os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
