# How to run Finco

## Quick start (one click)

Double-click **`start.bat`** in the project folder:

```
C:\Users\user\projects\finco\start.bat
```

Or from PowerShell:

```powershell
cd C:\Users\user\projects\finco
.\start.bat
```

The script does everything automatically:

1. **Database** – makes sure the PostgreSQL service (`postgresql-x64-18`) is running.
2. **Backend** – opens a window titled **Finco backend** with the FastAPI server on port 8000.
3. **Emulator** – starts the `Medium_Phone` Android emulator and waits until it has booted.
4. **App** – installs Finco from `Downloads\Finco.apk` if needed, then opens it.

Steps that are already running are skipped, so it is safe to run the script again.

## How to stop

- Close the **Finco backend** window (or press `Ctrl+C` in it).
- Close the emulator window.

## Check that it works

Open <http://localhost:8000/health> in a browser. You should see:

```json
{"status":"ok"}
```

## AI insights (Gemini)

The **AI insights** button in the app sends only aggregated totals (no descriptions or names) to Gemini.
It needs these two lines in `backend\.env` (this file is never committed):

```
GEMINI_API_KEY=<your key from https://aistudio.google.com/apikey>
GEMINI_MODEL=gemini-3.5-flash
```

After changing `.env`, restart the backend (close the **Finco backend** window and run `start.bat` again).

## Manual start (if the script fails)

**1. Database** (only if it is stopped, PowerShell as Administrator):

```powershell
Start-Service postgresql-x64-18
```

**2. Backend** (keep this window open):

```powershell
cd C:\Users\user\projects\finco\backend
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000
```

**3. Emulator** (new window):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd Medium_Phone
```

**4. App** – tap **Finco** on the emulator home screen. If it is not installed:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install "$env:USERPROFILE\Downloads\Finco.apk"
```

## Development mode (hot reload)

To run the app from source instead of the APK (backend and emulator must be running):

```powershell
cd C:\Users\user\projects\finco\mobile
flutter run
```

## Troubleshooting

| Problem | Fix |
|---|---|
| "PostgreSQL is stopped" | Run `start.bat` once as Administrator. |
| Import fails in the app | The backend is not running – check the **Finco backend** window and <http://localhost:8000/health>. |
| "Finco is not installed and Finco.apk was not found" | Build it: `cd mobile; flutter build apk --release`, then install `mobile\build\app\outputs\flutter-apk\app-release.apk` with `adb install`. |
| Port 8000 is busy | Another backend is already running – that is fine, the script reuses it. |
