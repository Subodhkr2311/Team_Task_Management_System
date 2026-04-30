from fastapi import APIRouter, Depends, HTTPException, status
from google.cloud import firestore as gcf

from ..auth import CurrentUser, get_current_user
from ..firebase import db
from ..models.schemas import Role, Task, TaskCreate, TaskStatus, TaskUpdate
from ..services.helpers import (
    get_project_or_404,
    role_in_project,
    require_admin,
    require_member,
)

router = APIRouter(tags=["tasks"])


def _resolve_assignee_name(project: dict, uid: str | None) -> str | None:
    if not uid:
        return None
    for m in project.get("members", []):
        if m.get("uid") == uid:
            return m.get("displayName") or m.get("email")
    return None


def _to_task(doc: dict) -> Task:
    return Task(**doc)


@router.get("/projects/{project_id}/tasks", response_model=list[Task])
async def list_tasks(
    project_id: str, user: CurrentUser = Depends(get_current_user)
) -> list[Task]:
    project = get_project_or_404(project_id)
    require_member(project, user.uid)

    snaps = db().collection("tasks").where("projectId", "==", project_id).stream()
    items: list[Task] = []
    for s in snaps:
        data = s.to_dict() or {}
        data["id"] = s.id
        items.append(_to_task(data))
    items.sort(key=lambda t: t.createdAt or 0, reverse=True)
    return items


@router.post(
    "/projects/{project_id}/tasks",
    response_model=Task,
    status_code=status.HTTP_201_CREATED,
)
async def create_task(
    project_id: str,
    payload: TaskCreate,
    user: CurrentUser = Depends(get_current_user),
) -> Task:
    project = get_project_or_404(project_id)
    require_admin(project, user.uid)

    if payload.assigneeId and not any(
        m.get("uid") == payload.assigneeId for m in project.get("members", [])
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="Assignee is not a project member"
        )

    data = {
        "projectId": project_id,
        "title": payload.title.strip(),
        "description": payload.description.strip(),
        "status": payload.status.value,
        "priority": payload.priority.value,
        "assigneeId": payload.assigneeId,
        "assigneeName": _resolve_assignee_name(project, payload.assigneeId),
        "createdBy": user.uid,
        "dueDate": payload.dueDate,
        "createdAt": gcf.SERVER_TIMESTAMP,
        "updatedAt": gcf.SERVER_TIMESTAMP,
    }
    ref = db().collection("tasks").document()
    ref.set(data)
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_task(out)


@router.patch("/tasks/{task_id}", response_model=Task)
async def update_task(
    task_id: str,
    payload: TaskUpdate,
    user: CurrentUser = Depends(get_current_user),
) -> Task:
    ref = db().collection("tasks").document(task_id)
    snap = ref.get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
    task = snap.to_dict() or {}

    project = get_project_or_404(task["projectId"])
    role = role_in_project(project, user.uid)
    if role is None:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not a project member")

    is_admin = role == Role.ADMIN
    is_assignee = task.get("assigneeId") == user.uid

    updates: dict = {}
    raw = payload.model_dump(exclude_unset=True)

    full_edit_fields = {"title", "description", "priority", "assigneeId", "dueDate"}
    if any(f in raw for f in full_edit_fields) and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only admins can edit task details",
        )

    if "status" in raw and raw["status"] is not None:
        if not (is_admin or is_assignee):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only the assignee or an admin can change task status",
            )
        new_status = TaskStatus(raw["status"]).value
        updates["status"] = new_status
        old_status = task.get("status")
        if new_status == TaskStatus.DONE.value and old_status != TaskStatus.DONE.value:
            updates["completedAt"] = gcf.SERVER_TIMESTAMP
        elif new_status != TaskStatus.DONE.value and old_status == TaskStatus.DONE.value:
            updates["completedAt"] = None

    for field in ("title", "description"):
        if field in raw and raw[field] is not None:
            updates[field] = raw[field].strip() if isinstance(raw[field], str) else raw[field]

    if "priority" in raw and raw["priority"] is not None:
        updates["priority"] = raw["priority"]
        if hasattr(updates["priority"], "value"):
            updates["priority"] = updates["priority"].value

    if "dueDate" in raw:
        updates["dueDate"] = raw["dueDate"]

    if "assigneeId" in raw:
        new_uid = raw["assigneeId"]
        if new_uid is not None and not any(
            m.get("uid") == new_uid for m in project.get("members", [])
        ):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Assignee is not a project member",
            )
        updates["assigneeId"] = new_uid
        updates["assigneeName"] = _resolve_assignee_name(project, new_uid)

    if not updates:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail="No valid fields to update"
        )

    updates["updatedAt"] = gcf.SERVER_TIMESTAMP
    ref.update(updates)
    snap = ref.get()
    out = snap.to_dict() or {}
    out["id"] = snap.id
    return _to_task(out)


@router.delete("/tasks/{task_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_task(
    task_id: str, user: CurrentUser = Depends(get_current_user)
) -> None:
    ref = db().collection("tasks").document(task_id)
    snap = ref.get()
    if not snap.exists:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
    task = snap.to_dict() or {}
    project = get_project_or_404(task["projectId"])
    require_admin(project, user.uid)
    ref.delete()
