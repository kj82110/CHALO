import enum
from datetime import datetime
from sqlalchemy import Column, Integer, Float, String, Boolean, DateTime, ForeignKey, Enum, Text
from sqlalchemy.orm import relationship
from backend.app.core.database import Base

class RiskLevel(str, enum.Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"

class RiskStatus(str, enum.Enum):
    CLEAN = "clean"
    FLAGGED_FOR_REVIEW = "flagged_for_review"
    CLEARED = "cleared"
    RESTRICTED = "restricted"

class RiskAssessment(Base):
    __tablename__ = "risk_assessments"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    risk_score = Column(Float, default=0.0, nullable=False) # 0.00 to 1.00
    risk_level = Column(Enum(RiskLevel), default=RiskLevel.LOW, nullable=False)
    risk_factors = Column(Text, nullable=False) # JSON encoded explanation list
    status = Column(Enum(RiskStatus), default=RiskStatus.CLEAN, nullable=False)
    admin_reviewed = Column(Boolean, default=False, nullable=False)
    admin_notes = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    user = relationship("User")

class AiInteraction(Base):
    __tablename__ = "ai_interactions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    query_text = Column(Text, nullable=False)
    response_text = Column(Text, nullable=False)
    intent = Column(String(50), default="general_faq", nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)

    user = relationship("User")
