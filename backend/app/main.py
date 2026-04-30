from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import get_settings
from .firebase import init_firebase
from .routes import auth as auth_routes
from .routes import dashboard as dashboard_routes
from .routes import invites as invites_routes
from .routes import me as me_routes
from .routes import projects as projects_routes
from .routes import tasks as tasks_routes


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(title="Team Task Manager", version="1.0.0")

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.on_event("startup")
    def _startup() -> None:
        init_firebase()

    @app.get("/")
    def root() -> dict:
        return {"service": "team-task-manager", "status": "ok"}

    @app.get("/health")
    def health() -> dict:
        return {"status": "healthy"}

    app.include_router(auth_routes.router, prefix="/api")
    app.include_router(projects_routes.router, prefix="/api")
    app.include_router(tasks_routes.router, prefix="/api")
    app.include_router(dashboard_routes.router, prefix="/api")
    app.include_router(me_routes.router, prefix="/api")
    app.include_router(invites_routes.router, prefix="/api")

    return app


app = create_app()
