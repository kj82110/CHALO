import json
from typing import Optional
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User
from backend.app.schemas.ai import (
    AiChatQuery, AiChatResponse, RiskAssessmentOut, DemandPredictionOut
)
from backend.app.services.ai_service import LocalAiService

router = APIRouter(prefix="/ai", tags=["Local AI Features"])

@router.post("/chat", response_model=AiChatResponse)
def ask_ai_assistant(
    query_in: AiChatQuery,
    current_user: Optional[User] = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    res = LocalAiService.answer_query(db, current_user, query_in.message)
    return AiChatResponse(
        reply=res["reply"],
        suggested_actions=res["suggested_actions"],
        intent=res["intent"]
    )

@router.get("/risk-assessment/{user_id}", response_model=RiskAssessmentOut)
def evaluate_risk(
    user_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    target_user = db.query(User).filter(User.id == user_id).first()
    if not target_user:
        target_user = current_user

    assessment = LocalAiService.evaluate_account_risk(db, target_user)
    return RiskAssessmentOut(
        id=assessment.id,
        user_id=assessment.user_id,
        risk_score=assessment.risk_score,
        risk_level=assessment.risk_level,
        risk_factors=json.loads(assessment.risk_factors),
        status=assessment.status,
        admin_reviewed=assessment.admin_reviewed,
        admin_notes=assessment.admin_notes,
        created_at=assessment.created_at
    )

@router.get("/demand-prediction", response_model=DemandPredictionOut)
def predict_demand(
    origin: str = Query(..., description="Origin city/corridor"),
    destination: str = Query(..., description="Destination city/corridor"),
    db: Session = Depends(get_db)
):
    res = LocalAiService.predict_route_demand(db, origin, destination)
    return DemandPredictionOut(**res)
