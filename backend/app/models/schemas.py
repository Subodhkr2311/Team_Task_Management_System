from datetime import datetime
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field


class Role(str, Enum):
    ADMIN = "admin"
    MEMBER = "member"


class TaskStatus(str, Enum):
    TODO = "todo"
    IN_PROGRESS = "in_progress"
    REVIEW = "review"
    DONE = "done"


class TaskPriority(str, Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"


class _Base(BaseModel):
    model_config = ConfigDict(populate_by_name=True)


class UserPublic(_Base):
    uid: str
    email: str | None = None
    displayName: str | None = None


class ProjectMember(_Base):
    uid: str
    email: str | None = None
    displayName: str | None = None
    role: Role = Role.MEMBER


class ProjectCreate(_Base):
    name: str = Field(min_length=1, max_length=80)
    description: str = Field(default="", max_length=600)


class ProjectUpdate(_Base):
    name: str | None = Field(default=None, min_length=1, max_length=80)
    description: str | None = Field(default=None, max_length=600)


class Project(_Base):
    id: str
    name: str
    description: str = ""
    ownerId: str
    members: list[ProjectMember] = []
    memberIds: list[str] = []
    createdAt: datetime | None = None
    updatedAt: datetime | None = None


class MemberAdd(_Base):
    email: str
    role: Role = Role.MEMBER


class MemberRoleUpdate(_Base):
    role: Role


class TaskCreate(_Base):
    title: str = Field(min_length=1, max_length=140)
    description: str = Field(default="", max_length=2000)
    status: TaskStatus = TaskStatus.TODO
    priority: TaskPriority = TaskPriority.MEDIUM
    assigneeId: str | None = None
    dueDate: datetime | None = None


class TaskUpdate(_Base):
    title: str | None = Field(default=None, min_length=1, max_length=140)
    description: str | None = Field(default=None, max_length=2000)
    status: TaskStatus | None = None
    priority: TaskPriority | None = None
    assigneeId: str | None = None
    dueDate: datetime | None = None


class Task(_Base):
    id: str
    projectId: str
    title: str
    description: str = ""
    status: TaskStatus
    priority: TaskPriority
    assigneeId: str | None = None
    assigneeName: str | None = None
    createdBy: str
    dueDate: datetime | None = None
    createdAt: datetime | None = None
    updatedAt: datetime | None = None
    completedAt: datetime | None = None


class DashboardStats(_Base):
    totalProjects: int
    totalTasks: int
    tasksByStatus: dict[str, int]
    overdueTasks: int
    myAssignedTasks: int
    upcomingTasks: list[Task]
    dailyCompletions: dict[str, int] = {}


class InviteCreate(_Base):
    email: str
    role: Role = Role.MEMBER


class InviteResult(_Base):
    added: bool
    email: str
    token: str | None = None
    projectName: str | None = None
    member: ProjectMember | None = None


class InviteInfo(_Base):
    token: str
    email: str
    projectId: str
    projectName: str | None = None
    role: Role
