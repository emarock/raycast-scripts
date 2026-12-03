# Raycast Scripts

Personal macOS [Raycast Script Commands](https://github.com/raycast/script-commands) for window switching, keep-awake, split-tunnel VPN management, and netOS runtime control.

## Scripts

### Windows (App Exposé)
Smart app/window switcher shared across all `*-windows.sh` scripts via [`lib/show-app-windows.applescript`](lib/show-app-windows.applescript):
- **Not running:** Launches and focuses the app (dismissing Exposé first if open).
- **1 window (or 0 windows):** Focuses/unminimizes the window directly across Spaces (or reopens one if 0), cleanly exiting Exposé if currently active.
- **Multiple windows (across Spaces or minimized):** Opens macOS App Exposé for all of the app's windows, transitions directly between apps in Exposé, and dismisses Exposé when triggered again for the same app.

| Script | Raycast Title | Target App |
| --- | --- | --- |
| `agy-ide-windows.sh` | Antigravity IDE All Windows | Antigravity IDE |
| `chrome-windows.sh` | Chrome All Windows | Google Chrome |
| `iterm2-windows.sh` | iTerm2 All Windows | iTerm2 |
| `outlook-windows.sh` | Outlook All Windows | Microsoft Outlook |
| `teams-windows.sh` | Teams All Windows | Microsoft Teams |
| `whatsapp-windows.sh` | WhatsApp All Windows | WhatsApp |

### Utilities
- **`keep-awake.sh`** (*Keep Awake*) — Toggles a menu bar ☕ utility that prevents macOS idle/display sleep and periodically jiggles the mouse cursor via `cliclick` to keep chat/corporate apps active.
  - Optional arguments: `Iterations` (default `60`) and `Interval sec` (default `60`).
  - Clicking the ☕ icon shows a live countdown (updated once per second only while the menu is expanded) and a **Stop Keep Awake** action. Running the command again also stops it.

### Network
- **`vpn-connect.sh`** (*VPN Connect (FiberCop)*) — Starts the `FiberCop (No Proxy)` VPN, waits for PingID approval, restores the local IPv4 default gateway, and applies split-tunnel routes over the VPN `utun` interface (prompts for admin privileges).
- **`vpn-disconnect.sh`** (*VPN Disconnect (FiberCop)*) — Stops the VPN and waits for it to disconnect.

### netOS
- **`netos.sh`** (*netOS*) + [`lib/netos-menubar.swift`](lib/netos-menubar.swift) — Controls the local PM2 runtime (`netos-api` and `netos-x`) at `~/Hacks/git/netos` with an optional dropdown action and a 🌐 menu bar controller:
  - **Default (blank) / `Start / Open`:** Starts the PM2 services if offline, opens/focuses the browser tab, and launches the 🌐 menu bar icon.
  - **`Stop`:** Cleanly stops and removes both PM2 processes and closes the 🌐 menu bar icon.
  - **`Restart`:** Restarts both PM2 services (or starts them if stopped).
  - **`Update`:** Runs `npm run update` (safe `--ff-only` pull on `dev`, `npm install`, and auto-restart if online) and shows a concise summary toast.
  - **`Status`:** Reports live PM2 health (`running`, `degraded`, or `stopped`).
  - **`Open Browser`:** Focuses an existing browser tab or opens the frontend URL.
  - **`Logs (iTerm2)`:** Opens a new iTerm2 tab streaming `npm run logs`.
  - Clicking 🌐 refreshes live service status/uptime on open (zero background polling) and offers **Open in Browser**, **Restart Services**, **View Logs (iTerm2)**, and **Stop netOS**.

## Setup

1. In Raycast: **Settings → Extensions → Script Commands → Add Directories** and select this folder.
2. Grant **Accessibility** permission to Raycast (**System Settings → Privacy & Security → Accessibility**) — required for window Exposé and `cliclick`.
3. Install `cliclick` for `keep-awake.sh`:
   ```bash
   brew install cliclick
   ```
4. Optionally assign hotkeys to individual scripts in Raycast's **Script Commands** settings.

## Adding Another App Exposé Script

Copy any `*-windows.sh` file, make it executable (`chmod +x`), update `@raycast.title`, and pass `"<App / Dock Name>"` and `"<System Events Process Name>"` to `lib/show-app-windows.applescript`.
