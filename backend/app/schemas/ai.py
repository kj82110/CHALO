from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime
from backend.app.models.ai import RiskLevel, RiskStatus

class AiChatQuery(BaseModel):
    message: str
    context_ride_id: Optional[int] = None

class AiChatResponse(BaseModel):
    reply: str
    suggested_actions: List[str] = []
    intent: str = "faq"

class RiskAssessmentOut(BaseModel):
    id: int
    user_id: int
    risk_score: float
    risk_level: RiskLevel
    risk_factors: List[str]
    status: RiskStatus
    admin_reviewed: bool
    admin_notes: Optional[str] = None
    created_at: datetime

class DemandPredictionOut(BaseModel):
    origin: str
    destination: str
    demand_level: str # "high", "moderate", "low"
    predicted_passenger_volume: int
    peak_departure_hours: List[str]
    suggested_fare_paise: int
