from fastapi import APIRouter, Depends

from ..auth import CurrentUser, get_current_user
from ..models.schemas import UserPublic

router = APIRouter(prefix="/auth", tags=["auth"])


@router.get("/me", response_model=UserPublic)
async def me(user: CurrentUser = Depends(get_current_user)) -> UserPublic:
    return UserPublic(uid=user.uid, email=user.email, displayName=user.name)
