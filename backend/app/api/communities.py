from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User
from backend.app.models.community import (
    Community, CommunityMember, Referral,
    CommunityMemberRole, MemberStatus
)
from backend.app.schemas.community import (
    CommunityCreate, CommunityOut, CommunityMemberOut, ReferralOut
)

router = APIRouter(prefix="/communities", tags=["Communities & Social"])

@router.get("", response_model=List[CommunityOut])
def list_communities(db: Session = Depends(get_db)):
    comms = db.query(Community).filter(Community.is_active == True).all()
    results = []
    for c in comms:
        count = db.query(CommunityMember).filter(
            CommunityMember.community_id == c.id,
            CommunityMember.status == MemberStatus.ACTIVE
        ).count()
        out = CommunityOut(
            id=c.id,
            name=c.name,
            description=c.description,
            category=c.category,
            domain_rule=c.domain_rule,
            logo_url=c.logo_url,
            is_active=c.is_active,
            created_by_id=c.created_by_id,
            created_at=c.created_at,
            member_count=count
        )
        results.append(out)
    return results

@router.post("", response_model=CommunityOut, status_code=status.HTTP_201_CREATED)
def create_community(
    comm_in: CommunityCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    existing = db.query(Community).filter(Community.name.ilike(comm_in.name)).first()
    if existing:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Community with this name already exists")

    comm = Community(
        name=comm_in.name,
        description=comm_in.description,
        category=comm_in.category,
        domain_rule=comm_in.domain_rule,
        logo_url=comm_in.logo_url,
        is_active=True,
        created_by_id=current_user.id
    )
    db.add(comm)
    db.flush()

    # Creator becomes community admin
    member = CommunityMember(
        community_id=comm.id,
        user_id=current_user.id,
        role=CommunityMemberRole.ADMIN,
        status=MemberStatus.ACTIVE
    )
    db.add(member)
    db.commit()
    db.refresh(comm)

    return CommunityOut(
        id=comm.id,
        name=comm.name,
        description=comm.description,
        category=comm.category,
        domain_rule=comm.domain_rule,
        logo_url=comm.logo_url,
        is_active=comm.is_active,
        created_by_id=comm.created_by_id,
        created_at=comm.created_at,
        member_count=1
    )

@router.post("/{community_id}/join")
def join_community(
    community_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    comm = db.query(Community).filter(Community.id == community_id).first()
    if not comm:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Community not found")

    existing = db.query(CommunityMember).filter(
        CommunityMember.community_id == comm.id,
        CommunityMember.user_id == current_user.id
    ).first()

    if existing:
        return {"message": "You are already a member of this community", "status": existing.status.value}

    member = CommunityMember(
        community_id=comm.id,
        user_id=current_user.id,
        role=CommunityMemberRole.MEMBER,
        status=MemberStatus.ACTIVE
    )
    db.add(member)
    db.commit()
    return {"message": "Successfully joined community!", "status": "active"}

@router.get("/referrals/my", response_model=List[ReferralOut])
def get_my_referrals(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(Referral).filter(Referral.referrer_id == current_user.id).all()
