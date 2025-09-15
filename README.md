Pomodoro Overlay (macOS)

Lightweight Pomodoro timer with a “ghost” overlay that shows large floating digits on your desktop, click-through and distraction-free.

Features
- Ghost overlay digits (click-through)
- Clean full app UI with Insights (weekly stacked bars, yearly grid)
- Works across Spaces and full-screen apps
- Restores window correctly when you click the Dock icon

Build (no paid Developer account required)
1) Open the Xcode project in `pomodoroProject_app/pomodoroProject_app.xcodeproj`.
2) Select the `pomodoroProject_app` scheme.
3) Product → Build (Release).

Package to DMG (recommended for sharing)
Option A: One-liner script
```bash
bash scripts/package_dmg.sh
```
The script will:
- Build a Release .app into `build/Build/Products/Release/`
- Create `dist/PomodoroOverlay.dmg` (and `dist/PomodoroOverlay.zip` as a fallback)

Option B: Manual
```bash
# Build
xcodebuild -scheme pomodoroProject_app -configuration Release -derivedDataPath build | xcpretty || true

# Find the built app
APP_PATH=$(find build/Build/Products/Release -maxdepth 1 -name "*.app" -print -quit)
mkdir -p dist

# If you have create-dmg (recommended)
brew install create-dmg || true
create-dmg --overwrite --volname "Pomodoro Overlay" dist/PomodoroOverlay.dmg "$APP_PATH"

# Or create a zip as fallback
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" dist/PomodoroOverlay.zip
```

How users can open the app (Gatekeeper bypass)
Because this build isn’t signed with a paid Apple Developer ID, macOS will warn on first launch. Users can:
1) Control‑click the app → Open → Open; or
2) System Settings → Privacy & Security → “Open Anyway”; or
3) Remove quarantine (optional, Terminal):
```bash
xattr -dr com.apple.quarantine "/Applications/PomodoroOverlay.app"
```

GitHub Releases (distribute for free)
1) Push the source to GitHub.
2) Run `bash scripts/package_dmg.sh` locally.
3) Create a new GitHub Release with:
   - Tag: `v1.0.0` (or similar)
   - Upload `dist/PomodoroOverlay.dmg` (and/or `.zip`)
   - Add release notes and a short "How to open on macOS" section (copy from above)

Optional: Homebrew Cask (community install)
- You can create a cask in a tap, but note: without Apple notarization, users will still need the first-run Gatekeeper bypass.

Polish (recommended)
- Replace the placeholder App Icon in `Assets.xcassets/AppIcon.appiconset`.
- Ensure `LSApplicationCategoryType = public.app-category.productivity` in the target Info settings.
- Keep the main window level at normal (`.normal`) and overlay at `.statusBar` (already set).

Troubleshooting
- Overlay not visible: check Ghost Mode button/state, and that the app isn’t paused.
- App won’t open due to Gatekeeper: use the Control‑click → Open flow above.

License
See `LICENSE`.


