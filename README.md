# Tasklane — Team Task Manager

A full-stack team task manager: Flutter web frontend, FastAPI backend, Firebase Authentication, and Cloud Firestore database. Role-based access (Admin / Member), projects, tasks, dashboards. Deployable on Railway.

## Stack

| Layer       | Tech                                      |
|-------------|-------------------------------------------|
| Frontend    | Flutter (Web), Provider, Google Fonts     |
| Backend     | FastAPI, Pydantic v2, Firebase Admin SDK  |
| Auth        | Firebase Authentication (Email/Password)  |
| Database    | Cloud Firestore                           |
| Deployment  | Railway (Docker)                          |

## Features

- Email/password signup & login with password reset
- Create projects; the creator is the project Admin
- Invite members by email; admins can promote/demote/remove
- Tasks with title, description, status (To do / In progress / In review / Done), priority, assignee, and due date
- Status updates allowed for the assignee or any project admin
- Full task editing reserved to project admins
- Project owner can delete the project (cascades all tasks)
- Dashboard: total projects, total tasks, tasks-by-status breakdown, overdue, "assigned to me", upcoming
- Role badges, overdue chips, status pills — all colour-coded with an elegant ivory + moss green + terracotta palette (no trendy blue/purple gradients)
- Responsive layout: kanban board on desktop, grouped list on mobile
- Optimistic UI with proper validation and clean error messaging

## Project structure

```
team-task-manager/
├── backend/                 # FastAPI service
│   ├── app/
│   │   ├── main.py
│   │   ├── auth.py          # Firebase ID token verification
│   │   ├── firebase.py      # Firebase Admin init + Firestore client
│   │   ├── config.py
│   │   ├── models/schemas.py
│   │   ├── routes/          # auth, projects, tasks, dashboard
│   │   └── services/helpers.py
│   ├── Dockerfile
│   ├── railway.json
│   └── requirements.txt
├── frontend/                # Flutter Web app
│   ├── lib/
│   │   ├── main.dart, app.dart
│   │   ├── theme/app_theme.dart
│   │   ├── models/, services/, providers/, screens/, widgets/
│   │   └── firebase_options.dart  # reads --dart-define values
│   ├── web/
│   ├── Dockerfile
│   ├── nginx.conf
│   └── railway.json
└── README.md
```

## 1. Firebase setup (one time)

> The user mentioned they will configure Firebase manually. These are the exact steps.

1. Go to https://console.firebase.google.com/ and **Create project**.
2. **Authentication → Sign-in method → Email/Password → Enable**.
3. **Firestore Database → Create database** in production mode (any region).
4. **Project Settings → General → Your apps → Add app → Web** (`</>`). Copy the config values shown — you will use them in the frontend build:
   - `apiKey`, `authDomain`, `projectId`, `storageBucket`, `messagingSenderId`, `appId`, optional `measurementId`
5. **Project Settings → Service accounts → Generate new private key**. This downloads a JSON file — that is the backend's credential.
6. (Optional) Tighten Firestore security rules. The backend uses the Admin SDK, so server access is unrestricted; you only need rules if you query Firestore from the browser. Recommended starter:

   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /{document=**} { allow read, write: if false; }
     }
   }
   ```

   The frontend never talks to Firestore directly — it goes through the FastAPI backend — so blocking client reads is safe.

## 2. Run the backend locally

```bash
cd backend
python -m venv .venv
. .venv/Scripts/activate     # Windows (Git Bash)
# or: source .venv/bin/activate    # macOS / Linux
pip install -r requirements.txt
cp .env.example .env
```

Then either drop the service-account JSON next to `.env` and reference it:

```env
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
FIREBASE_PROJECT_ID=your-project-id
CORS_ORIGINS=http://localhost:5173,http://localhost:8080
```

…or paste the JSON inline (preferred for Railway):

```env
FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account","project_id":"...", ...}
FIREBASE_PROJECT_ID=your-project-id
```

Run:

```bash
uvicorn app.main:app --reload
# → http://localhost:8000  (docs at /docs)
```

## 3. Run the frontend locally

Install Flutter ≥ 3.24, then:

```bash
cd frontend
flutter pub get
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:8000 \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_AUTH_DOMAIN=...firebaseapp.com \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...appspot.com
```

> Tip: put those values in `frontend/.env` (or a `run_dev.sh` / `run_dev.ps1`) so you don't paste them every time.

## 4. Deploy to Railway

You will deploy **two services** in the same Railway project: backend (FastAPI) and frontend (Flutter web served by nginx).

### Backend service

1. Railway → **New Project → Deploy from GitHub repo** (or `railway up` from CLI).
2. Set the **Root Directory** to `backend`.
3. Add variables:
   - `FIREBASE_PROJECT_ID` = `your-project-id`
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = paste the **entire** JSON contents of the service-account file (Railway preserves newlines fine — paste as one value)
   - `CORS_ORIGINS` = `https://your-frontend.up.railway.app` (set after deploying the frontend; or use `*` while testing)
4. Railway provides `$PORT`; the Dockerfile already binds to it.
5. Health check is at `/health`. Wait for the green tick. Note the public URL — e.g. `https://your-backend.up.railway.app`.

### Frontend service

1. **+ New → GitHub Repo** (same repo). Set **Root Directory** to `frontend`.
2. Add **build-time** variables (Railway → Settings → Variables → "Build" tab — they map to `--build-arg`):
   - `API_BASE_URL` = backend URL from above
   - `FIREBASE_API_KEY`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_PROJECT_ID`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_STORAGE_BUCKET`, optional `FIREBASE_MEASUREMENT_ID`
3. The Dockerfile compiles `flutter build web` with these baked in, then serves the static bundle via nginx on `$PORT`.
4. Once deployed, copy the frontend URL and set it as `CORS_ORIGINS` on the backend service.

### Firebase: authorise the deployed domain

In Firebase Console → **Authentication → Settings → Authorized domains**, add:
- `your-frontend.up.railway.app`
- `localhost` (already present by default)

If you skip this, sign-in will fail with `auth/unauthorized-domain`.

## API reference (quick)

All endpoints below `/api` require `Authorization: Bearer <FirebaseIdToken>`.

| Method | Path                                     | Notes                              |
|--------|------------------------------------------|------------------------------------|
| GET    | `/api/auth/me`                           | Current user profile               |
| GET    | `/api/projects`                          | Projects you are a member of       |
| POST   | `/api/projects`                          | Create project (you become Admin)  |
| GET    | `/api/projects/{id}`                     | Project detail                     |
| PATCH  | `/api/projects/{id}`                     | Edit (admin)                       |
| DELETE | `/api/projects/{id}`                     | Delete (owner only) — cascades     |
| POST   | `/api/projects/{id}/members`             | Add member by email (admin)        |
| PATCH  | `/api/projects/{id}/members/{uid}`       | Change member role (admin)         |
| DELETE | `/api/projects/{id}/members/{uid}`       | Remove member (admin or self-leave)|
| GET    | `/api/projects/{id}/tasks`               | List tasks (member)                |
| POST   | `/api/projects/{id}/tasks`               | Create task (admin)                |
| PATCH  | `/api/tasks/{id}`                        | Edit task (admin) / status (assignee or admin) |
| DELETE | `/api/tasks/{id}`                        | Delete task (admin)                |
| GET    | `/api/dashboard`                         | Aggregated stats for current user  |

## Role rules

| Action                                        | Member | Admin | Owner |
|-----------------------------------------------|:------:|:-----:|:-----:|
| View project & tasks                          | ✓     | ✓    | ✓     |
| Update status of a task assigned to me        | ✓     | ✓    | ✓     |
| Create / edit / delete tasks                  | —     | ✓    | ✓     |
| Add / remove members, change member roles     | —     | ✓    | ✓     |
| Edit project name & description               | —     | ✓    | ✓     |
| Delete the project                            | —     | —    | ✓     |

## Submission checklist

- [ ] Live URL of the deployed Flutter web app
- [ ] Live URL of the deployed FastAPI backend (`/health` returns 200)
- [ ] GitHub repo with this code pushed
- [ ] Demo account credentials (or instructions to sign up)

## License

MIT — feel free to use this as the starting point for your own work.
