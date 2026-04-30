import json
import os

import firebase_admin
from firebase_admin import auth, credentials, firestore

from .config import get_settings

_initialized = False


def init_firebase() -> None:
    global _initialized
    if _initialized:
        return

    settings = get_settings()
    cred = None

    if settings.firebase_service_account_json:
        info = json.loads(settings.firebase_service_account_json)
        cred = credentials.Certificate(info)
    elif settings.google_application_credentials and os.path.exists(
        settings.google_application_credentials
    ):
        cred = credentials.Certificate(settings.google_application_credentials)
    elif os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"):
        cred = credentials.ApplicationDefault()

    options = {}
    if settings.firebase_project_id:
        options["projectId"] = settings.firebase_project_id

    if cred is not None:
        firebase_admin.initialize_app(cred, options or None)
    else:
        firebase_admin.initialize_app(options=options or None)

    _initialized = True


def db() -> firestore.firestore.Client:
    init_firebase()
    return firestore.client()


def verify_id_token(token: str) -> dict:
    init_firebase()
    return auth.verify_id_token(token)
