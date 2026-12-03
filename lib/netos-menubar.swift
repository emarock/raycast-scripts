import Cocoa

let netosDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : NSHomeDirectory() + "/Hacks/git/netos"
let pidFile = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "/tmp/raycast-netos-menubar.pid"
let netosScript = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : ""

struct ServiceInfo {
    let name: String
    let status: String
    let uptimeMs: Int64?
}

func formatUptime(ms: Int64) -> String {
    let totalSeconds = max(0, Int(ms / 1000))
    let days = totalSeconds / 86400
    let hours = (totalSeconds % 86400) / 3600
    let mins = (totalSeconds % 3600) / 60
    if days > 0 {
        return "\(days)d \(hours)h"
    }
    if hours > 0 {
        return "\(hours)h \(mins)m"
    }
    if mins > 0 {
        return "\(mins)m"
    }
    return "\(totalSeconds)s"
}

func runProcess(
    executable: String,
    arguments: [String],
    cwd: String? = nil,
    extraEnv: [String: String] = [:],
    captureOutput: Bool = false
) -> (Int32, String) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: executable)
    task.arguments = arguments
    if let cwd = cwd {
        task.currentDirectoryURL = URL(fileURLWithPath: cwd)
    }

    var env = ProcessInfo.processInfo.environment
    let defaultPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    if let existingPath = env["PATH"], !existingPath.isEmpty {
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + existingPath
    } else {
        env["PATH"] = defaultPath
    }
    for (k, v) in extraEnv {
        env[k] = v
    }
    task.environment = env

    let outPipe = captureOutput ? Pipe() : nil
    task.standardOutput = outPipe ?? FileHandle.nullDevice
    task.standardError = FileHandle.nullDevice

    do {
        try task.run()
    } catch {
        return (-1, "")
    }

    let output: String
    if let outPipe = outPipe {
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        output = String(data: data, encoding: .utf8) ?? ""
    } else {
        output = ""
    }
    task.waitUntilExit()
    return (task.terminationStatus, output)
}

func queryServices() -> [ServiceInfo] {
    let pm2Bin = netosDir + "/node_modules/.bin/pm2"
    let (status, output) = runProcess(executable: pm2Bin, arguments: ["jlist"], cwd: netosDir, captureOutput: true)

    var byName: [String: ServiceInfo] = [:]
    if status == 0,
       let start = output.firstIndex(of: "["),
       let end = output.lastIndex(of: "]"),
       start <= end {
        let jsonStr = String(output[start...end])
        if let data = jsonStr.data(using: .utf8),
           let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
            for item in list {
                guard let name = item["name"] as? String else { continue }
                let pm2Env = item["pm2_env"] as? [String: Any]
                let state = (pm2Env?["status"] as? String) ?? "unknown"
                var uptimeMs: Int64? = nil
                if state == "online", let pmUptime = pm2Env?["pm_uptime"] as? NSNumber {
                    uptimeMs = max(0, nowMs - pmUptime.int64Value)
                }
                byName[name] = ServiceInfo(name: name, status: state, uptimeMs: uptimeMs)
            }
        }
    }

    let expected = ["netos-api", "netos-x"]
    return expected.map { name in
        byName[name] ?? ServiceInfo(name: name, status: "stopped", uptimeMs: nil)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem!
    var headerItem: NSMenuItem!
    var apiItem: NSMenuItem!
    var webItem: NSMenuItem!
    var openItem: NSMenuItem!
    var restartItem: NSMenuItem!
    var logsItem: NSMenuItem!
    var toggleItem: NSMenuItem!
    var hideItem: NSMenuItem!

    var isBusy = false
    var anyRunning = true
    var refreshToken = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        try? "\(ProcessInfo.processInfo.processIdentifier)\n".write(
            toFile: pidFile,
            atomically: true,
            encoding: .utf8
        )

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🌐"
        statusItem.button?.toolTip = "netOS"

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        headerItem = NSMenuItem(title: "netOS: Checking...", action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        apiItem = NSMenuItem(title: "  netos-api  …", action: nil, keyEquivalent: "")
        apiItem.isEnabled = false
        menu.addItem(apiItem)

        webItem = NSMenuItem(title: "  netos-x    …", action: nil, keyEquivalent: "")
        webItem.isEnabled = false
        menu.addItem(webItem)

        menu.addItem(NSMenuItem.separator())

        openItem = NSMenuItem(title: "Open in Browser", action: #selector(openBrowser), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        restartItem = NSMenuItem(title: "Restart Services", action: #selector(restartServices), keyEquivalent: "")
        restartItem.target = self
        menu.addItem(restartItem)

        logsItem = NSMenuItem(title: "View Logs (iTerm2)", action: #selector(viewLogs), keyEquivalent: "")
        logsItem.target = self
        menu.addItem(logsItem)

        menu.addItem(NSMenuItem.separator())

        toggleItem = NSMenuItem(title: "Stop netOS", action: #selector(toggleNetOS), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        hideItem = NSMenuItem(title: "Hide Menu Bar Icon", action: #selector(quitMenubar), keyEquivalent: "")
        hideItem.target = self
        hideItem.isHidden = true
        menu.addItem(hideItem)

        statusItem.menu = menu
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let content = try? String(contentsOfFile: pidFile, encoding: .utf8),
           content.trimmingCharacters(in: .whitespacesAndNewlines) == "\(ProcessInfo.processInfo.processIdentifier)" {
            try? FileManager.default.removeItem(atPath: pidFile)
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        if !isBusy {
            refreshStatus()
        }
    }

    func formatServiceRow(_ svc: ServiceInfo) -> String {
        let dot: String
        switch svc.status {
        case "online":
            dot = "●"
        case "stopped":
            dot = "○"
        default:
            dot = "✕"
        }
        let paddedName = svc.name.padding(toLength: 10, withPad: " ", startingAt: 0)
        if svc.status == "online", let ms = svc.uptimeMs {
            return "  \(dot) \(paddedName) online · \(formatUptime(ms: ms))"
        }
        return "  \(dot) \(paddedName) \(svc.status)"
    }

    func refreshStatus() {
        refreshToken += 1
        let token = refreshToken
        headerItem.title = "netOS: Checking..."

        DispatchQueue.global(qos: .userInitiated).async {
            let services = queryServices()
            DispatchQueue.main.async {
                guard token == self.refreshToken, !self.isBusy else { return }
                self.applyStatus(services)
            }
        }
    }

    func applyStatus(_ services: [ServiceInfo]) {
        let api = services[0]
        let web = services[1]

        let onlineCount = services.filter { $0.status == "online" }.count
        let activeCount = services.filter { $0.status != "stopped" }.count
        anyRunning = activeCount > 0

        if onlineCount == services.count {
            headerItem.title = "netOS: Running"
        } else if activeCount == 0 {
            headerItem.title = "netOS: Stopped"
        } else {
            headerItem.title = "netOS: Degraded"
        }

        apiItem.title = formatServiceRow(api)
        webItem.title = formatServiceRow(web)

        openItem.isEnabled = anyRunning
        restartItem.isEnabled = anyRunning
        logsItem.isEnabled = true
        toggleItem.isEnabled = true

        if anyRunning {
            toggleItem.title = "Stop netOS"
            hideItem.isHidden = true
        } else {
            toggleItem.title = "Start & Open netOS"
            hideItem.isHidden = false
        }
    }

    func setBusy(_ message: String) {
        isBusy = true
        headerItem.title = message
        openItem.isEnabled = false
        restartItem.isEnabled = false
        toggleItem.isEnabled = false
        hideItem.isEnabled = false
    }

    func runNetosAction(_ action: String, completion: @escaping () -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = runProcess(
                executable: "/bin/bash",
                arguments: [netosScript, action],
                extraEnv: ["NETOS_FROM_MENUBAR": "1"]
            )
            DispatchQueue.main.async {
                completion()
            }
        }
    }

    @objc func openBrowser() {
        runNetosAction("open") {}
    }

    @objc func viewLogs() {
        runNetosAction("logs") {}
    }

    @objc func restartServices() {
        guard !isBusy else { return }
        setBusy("netOS: Restarting...")
        runNetosAction("restart") {
            self.isBusy = false
            self.hideItem.isEnabled = true
            self.refreshStatus()
        }
    }

    @objc func toggleNetOS() {
        guard !isBusy else { return }
        if anyRunning {
            setBusy("netOS: Stopping...")
            runNetosAction("stop") {
                NSApp.terminate(nil)
            }
        } else {
            setBusy("netOS: Starting...")
            runNetosAction("start") {
                self.isBusy = false
                self.hideItem.isEnabled = true
                self.refreshStatus()
            }
        }
    }

    @objc func quitMenubar() {
        NSApp.terminate(nil)
    }
}

signal(SIGTERM, SIG_IGN)
let sigtermSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
sigtermSource.setEventHandler {
    NSApp.terminate(nil)
}
sigtermSource.resume()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
