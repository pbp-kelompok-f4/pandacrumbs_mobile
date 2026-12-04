# Leftover Recipe — Flutter module

The Recipe tab uses the existing PandaCrumbs theme and navigation. Recipes come
from the Django database; there is no hardcoded catalog. Guests can browse,
search by title/ingredients, combine up to 12 comma-separated ingredient filters,
filter cooking time below 30 minutes, and read ingredients and cooking steps.

Sign in with an existing PandaCrumbs website account from the profile button or
when opening a protected action. Signed-in users can create recipes, edit/delete
their own recipes, and add/remove private bookmarks. The server decides ownership;
hiding buttons is not the authorization check. Delete requires confirmation.
The form preserves input after failed saves and validates required fields, numeric
ranges (1–32767), title length (120), and optional HTTP(S) image URL (200).

Optional packaged ingredient references use the existing Django Open Food Facts
proxy `/api/products/?q=...&category=...`. Search is explicit, not on every keypress.
Choose a product name and add its quantity manually. A failed or rate-limited
lookup never prevents manual ingredient entry.

## Backend dependency

Deploy the companion Django recipe API change before using mobile writes.

| Method | Endpoint | Purpose |
| --- | --- | --- |
| POST | `/auth/login/`, `/auth/logout/` | Shared Django session |
| GET, POST | `/recipes/api/` | Browse / create |
| GET, PUT, PATCH, DELETE | `/recipes/api/<id>/` | Details / owner changes |
| POST | `/recipes/api/<id>/bookmark/` | Explicit `{"saved": true/false}` |
| GET | `/api/products/` | Product references |

Lists are JSON arrays, details/writes return recipe objects, and successful delete
returns HTTP 204 with no body. `is_owner` and `is_saved` are server-computed.
401 or `code: not_authenticated` clears the local session and asks for login.
Flutter sends async requests, parses JSON into `Recipe`, and refreshes the list
when returning from details/forms. Search results from older requests cannot
replace results from a newer search or account change. Loading, empty, error,
retry, and image failure states are displayed explicitly.

`pbp_django_auth` manages session login/persistence. The HTTP client reuses its
cookie header for JSON requests and supports PATCH/DELETE and status handling.
Logout clears both the cookie header and persisted session. Passwords are not
stored by this module. Data changes are stored in Django and visible on the web.
Refreshed response cookies are persisted so an active session survives restarting
the app. Browser requests also include credentials when running Flutter web.

## Run and verify

```sh
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

The default URL is `https://mohammad-adzka-pandacrumbs.pws.cs.ui.ac.id`.
Override only for development using `--dart-define=API_BASE_URL=<base-url>`.
An Android emulator reaches its host at `10.0.2.2`; use HTTPS for a release.
Android's main manifest includes the Internet permission for release builds.

The repository still uses its existing debug signing configuration for release
mode. Team APK distribution, Bitrise, app icon/release signing, and the final APK
README link remain group release tasks. This module does not publish an APK or
change the other four modules.

## Local integration check

`test/local_backend_integration_test.dart` is skipped by default. It exercises
real login, create, update, bookmark/unbookmark, delete and logout against
`http://127.0.0.1:8765`, never the production URL. Start the companion Django
branch on that port using a separate SQLite database, `DEBUG=True`,
`SECURE_SSL_REDIRECT=False`, `SESSION_COOKIE_SECURE=False`, and
`ALLOWED_HOSTS=['127.0.0.1', 'localhost']`. Apply migrations to that test database
and create a disposable user `recipe_smoke` with password `local-test-only`.
Do not create this account in production or reuse the development settings there.

```sh
flutter test --dart-define=RUN_LOCAL_BACKEND_TEST=true
```

Verified locally: 15 tests including the real-server integration check.
The APK build could not run because the development machine has no Android SDK.
PWS deployment and physical-device verification remain pending.
