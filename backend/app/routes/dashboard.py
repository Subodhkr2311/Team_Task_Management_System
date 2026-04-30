from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends

from ..auth import CurrentUser, get_current_user
from ..firebase import db
from ..models.schemas import DashboardStats, Task, TaskStatus

HEATMAP_DAYS = 56

router = APIRouter(prefix="/dashboard", tags=["dashboard"])


@router.get("", response_model=DashboardStats)
async def get_dashboard(user: CurrentUser = Depends(get_current_user)) -> DashboardStats:
    project_snaps = list(
        db().collection("projects").where("memberIds", "array_contains", user.uid).stream()
    )
    project_ids = [p.id for p in project_snaps]

    tasks: list[Task] = []
    for i in range(0, len(project_ids), 30):
        chunk = project_ids[i : i + 30]
        if not chunk:
            break
        snaps = db().collection("tasks").where("projectId", "in", chunk).stream()
        for s in snaps:
            data = s.to_dict() or {}
            data["id"] = s.id
            tasks.append(Task(**data))

    by_status = {s.value: 0 for s in TaskStatus}
    for t in tasks:
        by_status[t.status.value] = by_status.get(t.status.value, 0) + 1

    now = datetime.now(timezone.utc)
    overdue = 0
    upcoming: list[Task] = []
    mine = 0
    for t in tasks:
        if t.assigneeId == user.uid and t.status != TaskStatus.DONE:
            mine += 1
        if t.dueDate and t.status != TaskStatus.DONE:
            due = t.dueDate
            if due.tzinfo is None:
                due = due.replace(tzinfo=timezone.utc)
            if due < now:
                overdue += 1
            else:
                upcoming.append(t)

    upcoming.sort(key=lambda x: x.dueDate or now)
    upcoming = upcoming[:5]

    today = now.date()
    daily: dict[str, int] = {}
    for i in range(HEATMAP_DAYS):
        day = today - timedelta(days=i)
        daily[day.isoformat()] = 0
    cutoff = now - timedelta(days=HEATMAP_DAYS)
    for t in tasks:
        if t.completedAt is None:
            continue
        completed = t.completedAt
        if completed.tzinfo is None:
            completed = completed.replace(tzinfo=timezone.utc)
        if completed < cutoff:
            continue
        key = completed.date().isoformat()
        if key in daily:
            daily[key] += 1

    return DashboardStats(
        totalProjects=len(project_ids),
        totalTasks=len(tasks),
        tasksByStatus=by_status,
        overdueTasks=overdue,
        myAssignedTasks=mine,
        upcomingTasks=upcoming,
        dailyCompletions=daily,
    )
