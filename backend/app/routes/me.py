from fastapi import APIRouter, Depends

from ..auth import CurrentUser, get_current_user
from ..firebase import db
from ..models.schemas import Task

router = APIRouter(prefix="/me", tags=["me"])


@router.get("/tasks", response_model=list[Task])
async def my_tasks(user: CurrentUser = Depends(get_current_user)) -> list[Task]:
    snaps = (
        db()
        .collection("tasks")
        .where("assigneeId", "==", user.uid)
        .stream()
    )
    items: list[Task] = []
    for s in snaps:
        data = s.to_dict() or {}
        data["id"] = s.id
        items.append(Task(**data))
    items.sort(
        key=lambda t: (
            t.dueDate or t.createdAt or 0,
        ),
    )
    return items
