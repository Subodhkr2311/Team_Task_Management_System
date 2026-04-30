from fastapi import APIRouter, Depends, HTTPException, status
from google.cloud import firestore as gcf

from ..auth import CurrentUser, get_current_user
from ..firebase import db
from ..models.schemas import (
    MemberAdd,
    MemberRoleUpdate,
    Project,
    ProjectCreate,
    ProjectMember,
    ProjectUpdate,
    Role,
)
from ..services.helpers import (
    get_project_or_404,
    lookup_user_by_email,
    require_admin,
    require_member,
)

router = APIRouter(prefix="/projects", tags=["projects"])


def _to_project(doc: dict) -> Project:
    return Project(**doc)


@router.get("", response_model=list[Project])
async def list_projects(user: CurrentUser = Depends(get_current_user)) -> list[Project]:
    snaps = (
        db()
        .collection("projects")
        .where("memberIds", "array_contains", user.uid)
        .stream()
    )
    items: list[Project] = []
    for s in snaps:
        data = s.to_dict() or {}
        data["id"] = s.id
        items.append(_to_project(data))
    items.sort(key=lambda p: p.updatedAt or p.createdAt or 0, reverse=True)
    return items


@router.post("", response_model=Project, status_code=status.HTTP_201_CREATED)
async def create_project(
    payload: ProjectCreate, user: CurrentUser = Depends(get_current_user)
) -> Project:
    member = {
        "uid": user.uid,
        "email": user.email,
        "displayName": user.name,
        "role": Role.ADMIN.value,
    }
    data = {
        "name": payload.name.strip(),
        "description": payload.description.strip(),
        "ownerId": user.uid,
        "members": [member],
        "memberIds": [user.uid],
        "createdAt": gcf.SERVER_TIMESTAMP,
        "updatedAt": gcf.SERVER_TIMESTAMP,
    }
    ref = db().collection("projects").document()
    ref.set(data)
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_project(out)


@router.get("/{project_id}", response_model=Project)
async def get_project(
    project_id: str, user: CurrentUser = Depends(get_current_user)
) -> Project:
    project = get_project_or_404(project_id)
    require_member(project, user.uid)
    return _to_project(project)


@router.patch("/{project_id}", response_model=Project)
async def update_project(
    project_id: str,
    payload: ProjectUpdate,
    user: CurrentUser = Depends(get_current_user),
) -> Project:
    project = get_project_or_404(project_id)
    require_admin(project, user.uid)

    updates: dict = {}
    if payload.name is not None:
        updates["name"] = payload.name.strip()
    if payload.description is not None:
        updates["description"] = payload.description.strip()
    if not updates:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No fields to update")
    updates["updatedAt"] = gcf.SERVER_TIMESTAMP

    ref = db().collection("projects").document(project_id)
    ref.update(updates)
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_project(out)


@router.delete("/{project_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_project(
    project_id: str, user: CurrentUser = Depends(get_current_user)
) -> None:
    project = get_project_or_404(project_id)
    if project.get("ownerId") != user.uid:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Only the owner can delete this project"
        )

    tasks = db().collection("tasks").where("projectId", "==", project_id).stream()
    batch = db().batch()
    count = 0
    for t in tasks:
        batch.delete(t.reference)
        count += 1
        if count % 400 == 0:
            batch.commit()
            batch = db().batch()
    if count % 400 != 0:
        batch.commit()
    db().collection("projects").document(project_id).delete()


@router.post("/{project_id}/members", response_model=Project)
async def add_member(
    project_id: str,
    payload: MemberAdd,
    user: CurrentUser = Depends(get_current_user),
) -> Project:
    project = get_project_or_404(project_id)
    require_admin(project, user.uid)

    target = lookup_user_by_email(payload.email.strip().lower())
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No user with that email — they must sign up first",
        )

    if any(m.get("uid") == target["uid"] for m in project.get("members", [])):
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="User already a member")

    new_member = {**target, "role": payload.role.value}
    ref = db().collection("projects").document(project_id)
    ref.update(
        {
            "members": gcf.ArrayUnion([new_member]),
            "memberIds": gcf.ArrayUnion([target["uid"]]),
            "updatedAt": gcf.SERVER_TIMESTAMP,
        }
    )
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_project(out)


@router.patch("/{project_id}/members/{member_uid}", response_model=Project)
async def update_member_role(
    project_id: str,
    member_uid: str,
    payload: MemberRoleUpdate,
    user: CurrentUser = Depends(get_current_user),
) -> Project:
    project = get_project_or_404(project_id)
    require_admin(project, user.uid)

    if member_uid == project.get("ownerId") and payload.role != Role.ADMIN:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Owner must remain an admin"
        )

    members = project.get("members", [])
    found = False
    for m in members:
        if m.get("uid") == member_uid:
            m["role"] = payload.role.value
            found = True
            break
    if not found:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Member not in project")

    ref = db().collection("projects").document(project_id)
    ref.update({"members": members, "updatedAt": gcf.SERVER_TIMESTAMP})
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_project(out)


@router.delete("/{project_id}/members/{member_uid}", response_model=Project)
async def remove_member(
    project_id: str,
    member_uid: str,
    user: CurrentUser = Depends(get_current_user),
) -> Project:
    project = get_project_or_404(project_id)

    is_admin = False
    for m in project.get("members", []):
        if m.get("uid") == user.uid and m.get("role") == Role.ADMIN.value:
            is_admin = True
            break
    if not is_admin and user.uid != member_uid:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not allowed")

    if member_uid == project.get("ownerId"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Owner cannot be removed"
        )

    members = [m for m in project.get("members", []) if m.get("uid") != member_uid]
    member_ids = [u for u in project.get("memberIds", []) if u != member_uid]

    ref = db().collection("projects").document(project_id)
    ref.update(
        {"members": members, "memberIds": member_ids, "updatedAt": gcf.SERVER_TIMESTAMP}
    )
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_project(out)
