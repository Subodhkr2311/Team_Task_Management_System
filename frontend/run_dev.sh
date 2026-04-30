#!/usr/bin/env bash
set -e
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:8000 \
  --dart-define=FIREBASE_API_KEY=AIzaSyCgioySwpgRj7EiBIOoyTb6xT9DD9Gc8PM \
  --dart-define=FIREBASE_AUTH_DOMAIN=team-ttms.firebaseapp.com \
  --dart-define=FIREBASE_PROJECT_ID=team-ttms \
  --dart-define=FIREBASE_APP_ID=1:633480488473:web:d0976aa9114a778db8ac88 \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=633480488473 \
  --dart-define=FIREBASE_STORAGE_BUCKET=team-ttms.firebasestorage.app
