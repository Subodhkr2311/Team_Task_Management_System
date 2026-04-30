import secrets
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from google.cloud import firestore as gcf

from ..auth import CurrentUser, get_current_user
from ..firebase import db
from ..models.schemas import InviteCreate, InviteInfo, InviteResult, Project, ProjectMember
from ..services.helpers import get_project_or_404, lookup_user_by_email, require_admin

router = APIRouter(tags=["invites"])

INVITE_TTL_DAYS = 7


@router.post("/projects/{project_id}/invites", response_model=InviteResult)
async def create_invite(
    project_id: str,
    payload: InviteCreate,
    user: CurrentUser = Depends(get_current_user),
) -> InviteResult:
    project = get_project_or_404(project_id)
    require_admin(project, user.uid)

    email = payload.email.strip().lower()
    if not email or "@" not in email:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="A valid email is required")

    target = lookup_user_by_email(email)
    if target is not None:
        if any(m.get("uid") == target["uid"] for m in project.get("members", [])):
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="User is already a member")
        new_member = {**target, "role": payload.role.value}
        ref = db().collection("projects").document(project_id)
        ref.update(
            {
                "members": gcf.ArrayUnion([new_member]),
                "memberIds": gcf.ArrayUnion([target["uid"]]),
                "updatedAt": gcf.SERVER_TIMESTAMP,
            }
        )
        return InviteResult(
            added=True,
            email=email,
            projectName=project.get("name"),
            member=ProjectMember(**new_member),
        )

    existing = (
        db()
        .collection("invites")
        .where("projectId", "==", project_id)
        .where("email", "==", email)
        .where("status", "==", "pending")
        .stream()
    )
    for inv in existing:
        return InviteResult(
            added=False,
            email=email,
            token=inv.to_dict().get("token"),
            projectName=project.get("name"),
        )

    token = secrets.token_urlsafe(24)
    invite = {
        "token": token,
        "projectId": project_id,
        "projectName": project.get("name"),
        "email": email,
        "role": payload.role.value,
        "status": "pending",
        "invitedBy": user.uid,
        "createdAt": gcf.SERVER_TIMESTAMP,
        "expiresAt": datetime.now(timezone.utc) + timedelta(days=INVITE_TTL_DAYS),
    }
    db().collection("invites").document(token).set(invite)
    return InviteResult(
        added=False,
        email=email,
        token=token,
        projectName=project.get("name"),
    )


@router.get("/invites/{token}", response_model=InviteInfo)
async def get_invite_public(token: str) -> InviteInfo:
    snap = db().collection("invites").document(token).get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Invite not found or expired")
    data = snap.to_dict() or {}
    if data.get("status") != "pending":
        raise HTTPException(status_code=status.HTTP_410_GONE, detail="Invite already used")
    return InviteInfo(
        token=token,
        email=data.get("email", ""),
        projectId=data.get("projectId", ""),
        projectName=data.get("projectName"),
        role=data.get("role", "member"),
    )


@router.post("/invites/{token}/accept", response_model=Project)
async def accept_invite(token: str, user: CurrentUser = Depends(get_current_user)) -> Project:
    snap = db().collection("invites").document(token).get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Invite not found")
    invite = snap.to_dict() or {}

    if invite.get("status") != "pending":
        # Idempotent: if already accepted by same user, return the project anyway
        if invite.get("status") == "accepted" and invite.get("acceptedBy") == user.uid:
            project_id = invite.get("projectId")
            project = get_project_or_404(project_id)
            return Project(**project)
        raise HTTPException(status_code=status.HTTP_410_GONE, detail="Invite already used")

    invite_email = (invite.get("email") or "").lower()
    user_email = (user.email or "").lower()
    if invite_email and user_email and invite_email != user_email:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This invite is for a different email address",
        )

    project_id = invite.get("projectId")
    if not project_id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invite is malformed")
    project = get_project_or_404(project_id)

    if not any(m.get("uid") == user.uid for m in project.get("members", [])):
        new_member = {
            "uid": user.uid,
            "email": user.email,
            "displayName": user.name
            or (user.email.split("@")[0] if user.email else None),
            "role": invite.get("role", "member"),
        }
        ref = db().collection("projects").document(project_id)
        ref.update(
            {
                "members": gcf.ArrayUnion([new_member]),
                "memberIds": gcf.ArrayUnion([user.uid]),
                "updatedAt": gcf.SERVER_TIMESTAMP,
            }
        )

    db().collection("invites").document(token).update(
        {
            "status": "accepted",
            "acceptedBy": user.uid,
            "acceptedAt": gcf.SERVER_TIMESTAMP,
        }
    )

    snap2 = db().collection("projects").document(project_id).get()
    out = snap2.to_dict() or {}
    out["id"] = snap2.id
    return Project(**out)
