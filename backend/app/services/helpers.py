from datetime import datetime, timezone
from typing import Any

from fastapi import HTTPException, status
from firebase_admin import auth as fb_auth
from google.cloud.firestore_v1.base_document import DocumentSnapshot

from ..models.schemas import Role
from ..firebase import db


def doc_to_dict(snap: DocumentSnapshot) -> dict[str, Any]:
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not found")
    data = snap.to_dict() or {}
    data["id"] = snap.id
    return data


def get_project_or_404(project_id: str) -> dict[str, Any]:
    snap = db().collection("projects").document(project_id).get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Project not found")
    return doc_to_dict(snap)


def role_in_project(project: dict[str, Any], uid: str) -> Role | None:
    for m in project.get("members", []):
        if m.get("uid") == uid:
            return Role(m.get("role", "member"))
    return None


def require_member(project: dict[str, Any], uid: str) -> Role:
    role = role_in_project(project, uid)
    if role is None:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not a project member")
    return role


def require_admin(project: dict[str, Any], uid: str) -> None:
    role = require_member(project, uid)
    if role != Role.ADMIN:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Admin role required")


def lookup_user_by_email(email: str) -> dict[str, Any] | None:
    try:
        record = fb_auth.get_user_by_email(email)
    except fb_auth.UserNotFoundError:
        return None
    return {
        "uid": record.uid,
        "email": record.email,
        "displayName": record.display_name or (record.email.split("@")[0] if record.email else None),
    }


def now_utc() -> datetime:
    return datetime.now(timezone.utc)
