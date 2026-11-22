from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy import func
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User, UserProfile
from backend.app.models.ride import Ride, RideStatus
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.review import Review
from backend.app.schemas.review import ReviewCreate, ReviewOut

router = APIRouter(prefix="/reviews", tags=["Ratings & Reviews"])

@router.post("", response_model=ReviewOut, status_code=status.HTTP_201_CREATED)
def submit_review(
    rev_in: ReviewCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    if rev_in.reviewee_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="You cannot review yourself")

    ride = db.query(Ride).filter(Ride.id == rev_in.ride_id).first()
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

    # Check eligibility: user must have participated in this completed ride
    is_driver = (ride.driver_id == current_user.id)
    passenger_booking = db.query(Booking).filter(
        Booking.ride_id == ride.id,
        Booking.passenger_id == current_user.id,
        Booking.status.in_([BookingStatus.CONFIRMED, BookingStatus.COMPLETED])
    ).first()

    if not (is_driver or passenger_booking):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only participants of this ride can leave a review")

    # Prevent duplicate reviews
    existing = db.query(Review).filter(
        Review.ride_id == rev_in.ride_id,
        Review.reviewer_id == current_user.id,
        Review.reviewee_id == rev_in.reviewee_id
    ).first()
    if existing:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="You have already reviewed this user for this ride")

    review = Review(
        ride_id=rev_in.ride_id,
        reviewer_id=current_user.id,
        reviewee_id=rev_in.reviewee_id,
        rating=rev_in.rating,
        comment=rev_in.comment
    )
    db.add(review)
    db.flush()

    # Recalculate reviewee average rating
    avg_rating = db.query(func.avg(Review.rating)).filter(Review.reviewee_id == rev_in.reviewee_id).scalar()
    count_rating = db.query(func.count(Review.id)).filter(Review.reviewee_id == rev_in.reviewee_id).scalar()

    profile = db.query(UserProfile).filter(UserProfile.user_id == rev_in.reviewee_id).first()
    if profile:
        profile.rating_average = int(round((avg_rating or 5.0) * 100))
        profile.rating_count = count_rating or 0

    db.commit()
    db.refresh(review)
    return review

@router.get("/user/{user_id}", response_model=List[ReviewOut])
def get_user_reviews(user_id: int, db: Session = Depends(get_db)):
    return db.query(Review).filter(Review.reviewee_id == user_id).order_by(Review.created_at.desc()).all()
