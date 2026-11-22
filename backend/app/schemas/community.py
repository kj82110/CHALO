from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from backend.app.models.community import CommunityCategory, CommunityMemberRole, MemberStatus

class CommunityCreate(BaseModel):
    name: str = Field(..., max_length=100)
    description: Optional[str] = None
    category: CommunityCategory = CommunityCategory.COLLEGE
    domain_rule: Optional[str] = None
    logo_url: Optional[str] = None

class CommunityMemberOut(BaseModel):
    id: int
    community_id: int
    user_id: int
    role: CommunityMemberRole
    status: MemberStatus
    joined_at: datetime

    class Config:
        from_attributes = True

class CommunityOut(BaseModel):
    id: int
    name: str
    description: Optional[str] = None
    category: CommunityCategory
    domain_rule: Optional[str] = None
    logo_url: Optional[str] = None
    is_active: bool
    created_by_id: int
    created_at: datetime
    member_count: int = 0

    class Config:
        from_attributes = True

class ReferralOut(BaseModel):
    id: int
    referrer_id: int
    referral_code: str
    reward_paise: int
    is_rewarded: bool
    created_at: datetime

    class Config:
        from_attributes = True
