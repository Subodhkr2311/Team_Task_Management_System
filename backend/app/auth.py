from fastapi import Header, HTTPException, status
from firebase_admin import auth as fb_auth
from google.cloud import firestore as gcf

from .firebase import db, verify_id_token


class CurrentUser:
    __slots__ = ("uid", "email", "name")

    def __init__(self, uid: str, email: str | None, name: str | None) -> None:
        self.uid = uid
        self.email = email
        self.name = name


async def get_current_user(authorization: str | None = Header(default=None)) -> CurrentUser:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing or malformed Authorization header",
        )
    token = authorization.split(" ", 1)[1].strip()
    try:
        decoded = verify_id_token(token)
    except (fb_auth.InvalidIdTokenError, fb_auth.ExpiredIdTokenError, ValueError) as exc:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(exc))

    uid = decoded["uid"]
    email = decoded.get("email")
    name = decoded.get("name") or (email.split("@")[0] if email else None)

    user_ref = db().collection("users").document(uid)
    snap = user_ref.get()
    if not snap.exists:
        user_ref.set(
            {
                "uid": uid,
                "email": email,
                "displayName": name,
                "createdAt": gcf.SERVER_TIMESTAMP,
            }
        )
    return CurrentUser(uid=uid, email=email, name=name)
