#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Keep Awake
# @raycast.mode compact

# Optional parameters:
# @raycast.icon ☕
# @raycast.packageName Utilities
# @raycast.argument1 { "type": "text", "placeholder": "Iterations (60)", "optional": true }
# @raycast.argument2 { "type": "text", "placeholder": "Interval sec (60)", "optional": true }

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
PIDFILE="/tmp/raycast-keep-awake.pid"

if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    kill "$(cat "$PIDFILE")" 2>/dev/null
    rm -f "$PIDFILE"
    echo "Keep Awake stopped 🛑"
    exit 0
fi

if ! command -v cliclick &>/dev/null; then
    echo "Error: cliclick not found in PATH"
    exit 1
fi

n=${1:-60}
t=${2:-60}

swift - "$n" "$t" >/dev/null 2>&1 << 'EOF' &
import Cocoa

let iterations = Int(CommandLine.arguments[1]) ?? 60
let interval = TimeInterval(CommandLine.arguments[2]) ?? 60.0

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem!
    var statusMenuItem: NSMenuItem!
    var countdownTimer: Timer?
    var count = 0
    var endDate: Date!

    func applicationDidFinishLaunching(_ notification: Notification) {
        endDate = Date().addingTimeInterval(Double(iterations) * interval)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "☕"

        let menu = NSMenu()
        menu.delegate = self
        statusMenuItem = NSMenuItem(title: "Starting...", action: nil, keyEquivalent: "")
        menu.addItem(statusMenuItem)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Stop Keep Awake", action: #selector(stopApp), keyEquivalent: ""))
        statusItem.menu = menu

        updateCountdown()
        jiggle()

        let jiggleTimer = Timer(timeInterval: interval, repeats: true) { _ in
            self.jiggle()
        }
        RunLoop.main.add(jiggleTimer, forMode: .common)
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateCountdown()
        countdownTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { _ in
            self.updateCountdown()
        }
        RunLoop.main.add(timer, forMode: .common)
        countdownTimer = timer
    }

    func menuDidClose(_ menu: NSMenu) {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    func updateCountdown() {
        let remaining = max(0, Int(endDate.timeIntervalSinceNow.rounded()))
        let mins = remaining / 60
        let secs = remaining % 60
        statusMenuItem.title = String(format: "Remaining: %02d:%02d (%d/%d)", mins, secs, count, iterations)
    }

    func jiggle() {
        if count >= iterations {
            NSApp.terminate(nil)
            return
        }
        count += 1
        updateCountdown()

        let dx = Int.random(in: -50...50)
        let dy = Int.random(in: -50...50)
        let sx = dx < 0 ? "\(dx)" : "+\(dx)"
        let sy = dy < 0 ? "\(dy)" : "+\(dy)"
        let rx = -dx < 0 ? "\(-dx)" : "+\(-dx)"
        let ry = -dy < 0 ? "\(-dy)" : "+\(-dy)"

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        task.arguments = ["cliclick", "-r", "m:\(sx),\(sy)", "w:1", "m:\(rx),\(ry)", "w:1"]
        try? task.run()
    }

    @objc func stopApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
EOF

echo $! > "$PIDFILE"
echo "Keep Awake started ($n × ${t}s) ☕"
