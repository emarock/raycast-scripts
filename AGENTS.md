# AGENTS.md

Instructions and macOS-specific invariants for AI agents working in this repository.

## Repository Layout & Raycast Conventions

- Top-level `*.sh` files are **Raycast Script Commands**:
  - Must be executable (`chmod +x`).
  - Must include Raycast metadata headers (`@raycast.schemaVersion 1`, `@raycast.title`, `@raycast.mode`, etc.).
- Shared helpers live in `lib/` and must remain **non-executable** (`chmod -x`) so Raycast does not try to load them as Script Commands.
- Keep scripts simple, readable, and minimal — avoid introducing caches, build artifacts, or extra dependencies unless explicitly requested.

## Script-Specific Invariants (Hard-Won Gotchas)

### Window Exposé (`*-windows.sh` + `lib/show-app-windows.applescript`)
- **Spaces invariant:** `System Events` (`count of windows`) only counts windows on the **current Space**. Always `activate` the app *before* counting windows (with a short delay and a fallback re-check if `0` during Space transitions); counting before `activate` breaks cross-Space Exposé.
- **App / Process / Dock name mismatches:** Before adding a new app script, always inspect:
  - `/Applications/<App>.app/Contents/Info.plist` (`CFBundleName`, `CFBundleDisplayName`, `CFBundleExecutable`, `CFBundleIdentifier`)
  - `System Events` process `name` & `displayed name`
  - `defaults read com.apple.dock persistent-apps` (`file-label`)
  - Known examples already handled:
    - Microsoft Teams: app/Dock `"Microsoft Teams"`, process `"MSTeams"`.
    - Antigravity IDE: executable is `"Electron"` — pass `"Antigravity IDE"` (displayed name) so it doesn't collide with other Electron apps.
    - iTerm2: app/Dock `"iTerm"`, process `"iTerm2"`.
    - WhatsApp: `CFBundleDisplayName` has a leading invisible `\u200E` (LRM); `lib/show-app-windows.applescript` includes an `ends with` fallback for Dock matching.

### Keep Awake (`keep-awake.sh`)
- **Keep `swift -` inline:** Do **not** compile to a separate cached binary. Changing the process identity from `swift-frontend` causes macOS `MenuBarAgent` to treat it as a new status item and overflow it behind the MacBook notch.
- **Keep `cliclick` (`±50px` + `-r`):** Visible pointer movement is intentional (confirms it's active and resets app idle timers). Tiny sub-frame `CGEvent` nudges are invisible.
- **RunLoop & menu updates:** Timers must be added to `RunLoop.main` with `.common` mode (`.default` timers pause while an `NSMenu` is open in `.eventTracking` mode). Start the 1-second countdown timer in `menuWillOpen` and invalidate it in `menuDidClose` so there are zero 1-second wakeups while closed.
- **Sleep assertion & PID hygiene:** Keep `ProcessInfo.beginActivity` (prevent idle/display sleep) and clean up `/tmp/raycast-keep-awake.pid` in `applicationWillTerminate` + `SIGTERM` handler; verify the PID's process name before `kill`.

### VPN Scripts (`vpn-connect.sh`, `vpn-disconnect.sh`)
- Never hardcode `en0` or replace the default route with `-interface en0` when an IPv4 gateway is available; detect the gateway dynamically via `netstat -rn -f inet` and use `route -n delete default; route -n add default <gw>`.
- Keep route updates idempotent (`route -n add ... || route -n change ...`), pass `-n` to avoid DNS stalls, and validate `$IFC` / `$DEFAULT_GW` before invoking `osascript ... with administrator privileges`.

## Verification

Before finishing edits, run the applicable checks:
- Shell syntax: `bash -n <script>.sh`
- Permissions: ensure top-level `*.sh` are `+x` and `lib/*` are `-x`
- AppleScript: `tmp=$(mktemp).scpt && osacompile -o "$tmp" lib/show-app-windows.applescript && rm -f "$tmp"`
- Embedded Swift in `keep-awake.sh`: `sed -n "/^swift - /,/^EOF$/p" keep-awake.sh | sed '1d;$d' | swiftc -typecheck -`
