from contextlib import asynccontextmanager
import logging
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware

logger = logging.getLogger("chalo.api")
from backend.app.core.config import settings
from backend.app.core.database import engine, Base, SessionLocal
import backend.app.models
from backend.app.models.user import User

# Routers
from backend.app.api.auth import router as auth_router
from backend.app.api.users import router as users_router
from backend.app.api.vehicles import router as vehicles_router
from backend.app.api.rides import router as rides_router
from backend.app.api.search import router as search_router
from backend.app.api.bookings import router as bookings_router
from backend.app.api.chat import router as chat_router
from backend.app.api.notifications import router as notifications_router
from backend.app.api.trips import router as trips_router
from backend.app.api.safety import router as safety_router
from backend.app.api.payments import router as payments_router
from backend.app.api.communities import router as communities_router
from backend.app.api.reviews import router as reviews_router
from backend.app.api.ai import router as ai_router
from backend.app.api.admin import router as admin_router

def _ensure_upgrade_columns():
    """Safely adds newly upgraded columns on existing SQLite/Postgres databases without wiping data."""
    from sqlalchemy import inspect, text
    insp = inspect(engine)
    stmts = []
    if insp.has_table("conversations"):
        cols = {c["name"] for c in insp.get_columns("conversations")}
        if "direct_key" not in cols:
            stmts.append("ALTER TABLE conversations ADD COLUMN direct_key VARCHAR(120)")
    if insp.has_table("messages"):
        cols = {c["name"] for c in insp.get_columns("messages")}
        if "client_msg_id" not in cols:
            stmts.append("ALTER TABLE messages ADD COLUMN client_msg_id VARCHAR(64)")
        if "status" not in cols:
            stmts.append("ALTER TABLE messages ADD COLUMN status VARCHAR(20) NOT NULL DEFAULT 'sent'")
        if "delivered_at" not in cols:
            stmts.append("ALTER TABLE messages ADD COLUMN delivered_at DATETIME")
        if "read_at" not in cols:
            stmts.append("ALTER TABLE messages ADD COLUMN read_at DATETIME")
    if insp.has_table("notifications"):
        cols = {c["name"] for c in insp.get_columns("notifications")}
        if "sender_id" not in cols:
            stmts.append("ALTER TABLE notifications ADD COLUMN sender_id INTEGER")
        if "sender_name" not in cols:
            stmts.append("ALTER TABLE notifications ADD COLUMN sender_name VARCHAR(100)")
        if "conversation_id" not in cols:
            stmts.append("ALTER TABLE notifications ADD COLUMN conversation_id INTEGER")
        if "ride_id" not in cols:
            stmts.append("ALTER TABLE notifications ADD COLUMN ride_id INTEGER")
        if "dedupe_key" not in cols:
            stmts.append("ALTER TABLE notifications ADD COLUMN dedupe_key VARCHAR(120)")
    if insp.has_table("rides"):
        cols = {c["name"] for c in insp.get_columns("rides")}
        if "is_demo" not in cols:
            stmts.append("ALTER TABLE rides ADD COLUMN is_demo BOOLEAN NOT NULL DEFAULT 0")
    if stmts:
        with engine.begin() as conn:
            for s in stmts:
                conn.execute(text(s))


@asynccontextmanager
async def lifespan(app: FastAPI):
    _ensure_upgrade_columns()
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        if db.query(User).count() == 0:
            db.close()
            from backend.seed_data import seed
            seed()
        else:
            from backend.app.services.demo_seed import seed_demo_campus_rides
            seed_demo_campus_rides(db)
            db.close()
    except Exception:
        db.close()
        logger.exception("Error during startup database initialization")
    yield


app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.VERSION,
    description="CHALO Smart AI-Powered Carpooling and Ride-sharing Platform Backend API",
    lifespan=lifespan,
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.BACKEND_CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Exception handlers
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    logger.exception("Unhandled error on %s %s", request.method, request.url.path)
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error. Please try again later."}
    )

# Include API Routers
app.include_router(auth_router, prefix=settings.API_V1_STR)
app.include_router(users_router, prefix=settings.API_V1_STR)
app.include_router(vehicles_router, prefix=settings.API_V1_STR)
app.include_router(rides_router, prefix=settings.API_V1_STR)
app.include_router(search_router, prefix=settings.API_V1_STR)
app.include_router(bookings_router, prefix=settings.API_V1_STR)
app.include_router(chat_router, prefix=settings.API_V1_STR)
app.include_router(notifications_router, prefix=settings.API_V1_STR)
app.include_router(trips_router, prefix=settings.API_V1_STR)
app.include_router(safety_router, prefix=settings.API_V1_STR)
app.include_router(payments_router, prefix=settings.API_V1_STR)
app.include_router(communities_router, prefix=settings.API_V1_STR)
app.include_router(reviews_router, prefix=settings.API_V1_STR)
app.include_router(ai_router, prefix=settings.API_V1_STR)
app.include_router(admin_router, prefix=settings.API_V1_STR)

@app.get("/")
def root():
    return {
        "app": "CHALO Carpooling API",
        "version": settings.VERSION,
        "status": "online",
        "docs_url": "/docs",
        "health": "healthy"
    }

@app.get("/health")
def health():
    return {"status": "ok", "timestamp": "2026-11-22T23:42:00Z"}
