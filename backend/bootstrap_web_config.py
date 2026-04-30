"""One-shot helper: fetch (or create) the Firebase Web App config for this
project using the service account, then write the values to
`frontend/.dart_defines.json` so Flutter can pick them up at build/run time.

Usage:
    python bootstrap_web_config.py
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import google.auth.transport.requests
from google.oauth2 import service_account

ROOT = Path(__file__).resolve().parent
SERVICE_ACCOUNT = ROOT / "serviceAccountKey.json"
FRONTEND_DEFINES = ROOT.parent / "frontend" / ".dart_defines.json"
RUN_DEV_SCRIPT = ROOT.parent / "frontend" / "run_dev.sh"
RUN_DEV_PS1 = ROOT.parent / "frontend" / "run_dev.ps1"

SCOPES = ["https://www.googleapis.com/auth/firebase"]
API = "https://firebase.googleapis.com/v1beta1"


def _session():
    credentials = service_account.Credentials.from_service_account_file(
        str(SERVICE_ACCOUNT), scopes=SCOPES
    )
    auth_req = google.auth.transport.requests.Request()
    credentials.refresh(auth_req)
    s = google.auth.transport.requests.AuthorizedSession(credentials)
    return s, credentials.project_id or json.loads(SERVICE_ACCOUNT.read_text())["project_id"]


def get_or_create_web_app(session, project_id: str) -> str:
    r = session.get(f"{API}/projects/{project_id}/webApps")
    r.raise_for_status()
    apps = r.json().get("apps", [])
    if apps:
        return apps[0]["appId"]
    print("No web app found — creating one named 'tasklane-web'...")
    r = session.post(
        f"{API}/projects/{project_id}/webApps",
        json={"displayName": "tasklane-web"},
    )
    r.raise_for_status()
    op = r.json()
    name = op.get("name", "")
    while not op.get("done"):
        time.sleep(1.5)
        r = session.get(f"https://firebase.googleapis.com/v1/{name}")
        r.raise_for_status()
        op = r.json()
    return op["response"]["appId"]


def get_web_app_config(session, project_id: str, app_id: str) -> dict:
    r = session.get(f"{API}/projects/{project_id}/webApps/{app_id}/config")
    r.raise_for_status()
    return r.json()


def main() -> int:
    if not SERVICE_ACCOUNT.exists():
        print(f"Service account not found at {SERVICE_ACCOUNT}", file=sys.stderr)
        return 1

    session, project_id = _session()
    print(f"Project: {project_id}")
    app_id = get_or_create_web_app(session, project_id)
    print(f"Web app ID: {app_id}")
    cfg = get_web_app_config(session, project_id, app_id)

    api_base_url = "http://localhost:8000"
    defines = {
        "API_BASE_URL": api_base_url,
        "FIREBASE_API_KEY": cfg.get("apiKey", ""),
        "FIREBASE_AUTH_DOMAIN": cfg.get("authDomain", f"{project_id}.firebaseapp.com"),
        "FIREBASE_PROJECT_ID": cfg.get("projectId", project_id),
        "FIREBASE_APP_ID": cfg.get("appId", app_id),
        "FIREBASE_MESSAGING_SENDER_ID": cfg.get("messagingSenderId", ""),
        "FIREBASE_STORAGE_BUCKET": cfg.get("storageBucket", f"{project_id}.appspot.com"),
        "FIREBASE_MEASUREMENT_ID": cfg.get("measurementId", ""),
    }

    FRONTEND_DEFINES.write_text(json.dumps(defines, indent=2))
    print(f"Wrote {FRONTEND_DEFINES}")

    flags = " \\\n  ".join(f"--dart-define={k}={v}" for k, v in defines.items() if v)
    sh = "#!/usr/bin/env bash\nset -e\nflutter run -d chrome \\\n  " + flags + "\n"
    RUN_DEV_SCRIPT.write_text(sh)
    print(f"Wrote {RUN_DEV_SCRIPT}")

    ps_flags = " `\n  ".join(f"--dart-define={k}={v}" for k, v in defines.items() if v)
    ps1 = "flutter run -d chrome `\n  " + ps_flags + "\n"
    RUN_DEV_PS1.write_text(ps1)
    print(f"Wrote {RUN_DEV_PS1}")

    print("\nFirebase Web config:")
    for k, v in defines.items():
        if k != "API_BASE_URL":
            shown = (v[:6] + "…") if len(str(v)) > 8 else v
            print(f"  {k} = {shown}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
