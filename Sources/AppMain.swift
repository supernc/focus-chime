import SwiftUI
import AppKit
import Combine

@main
@MainActor
final class FocusChimeApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var toggleMenuItem: NSMenuItem?
    private var endMenuItem: NSMenuItem?
    private var skipMenuItem: NSMenuItem?
    private var pinMenuItem: NSMenuItem?

    private let settings = FocusSettings()
    private let statsStore = FocusStatsStore()
    private lazy var timerManager = FocusTimerManager(settings: settings, statsStore: statsStore)
    private let hudController = FloatingHUDController()
    private var cancellables = Set<AnyCancellable>()

    static func main() {
        // Prevent duplicate instances from running and playing background sounds
        if let bundleID = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if let existing = others.first {
                existing.activate(options: [.activateAllWindows])
                exit(0)
            }
        }

        let app = NSApplication.shared
        let delegate = FocusChimeApp()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupAppMenu()
        setupCallbacks()
        setupMainWindow()
        setupStatusBar()
        observeSettings()
        showMainWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        SoundEngine.shared.stop()
        timerManager.flushOnTerminate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // MARK: - Window & Menu Setup

    private func setupCallbacks() {
        timerManager.onMicroBreakStart = { [weak self] in
            guard let self else { return }
            if self.settings.showFloatingHUD && !self.timerManager.isPaused {
                self.hudController.show(manager: self.timerManager)
            }
        }
        timerManager.onMicroBreakEnd = { [weak self] in
            self?.hudController.hide()
        }
        timerManager.onStatusChanged = { [weak self] in
            self?.updateStatusBar()
        }
    }

    private func observeSettings() {
        settings.$isAlwaysOnTop
            .receive(on: RunLoop.main)
            .sink { [weak self] pinned in
                self?.window?.level = pinned ? .floating : .normal
                self?.pinMenuItem?.state = pinned ? .on : .off
            }
            .store(in: &cancellables)
    }

    private func setupMainWindow() {
        let rootView = ContentView(
            manager: timerManager,
            settings: settings,
            statsStore: statsStore
        )

        let hostingController = NSHostingController(rootView: rootView)
        let win = NSWindow(contentViewController: hostingController)
        win.title = "微歇 FocusChime"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        win.isMovableByWindowBackground = true
        win.setContentSize(NSSize(width: 344, height: 478))
        win.center()
        win.isReleasedWhenClosed = false
        win.level = settings.isAlwaysOnTop ? .floating : .normal
        win.delegate = self

        self.window = win
    }

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "bell.badge", accessibilityDescription: "微歇")
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.action = #selector(statusItemClicked(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let menu = NSMenu()
        let showItem = NSMenuItem(title: "显示主窗口", action: #selector(menuShowWindow), keyEquivalent: "")
        showItem.target = self
        menu.addItem(showItem)

        menu.addItem(.separator())

        let toggleItem = NSMenuItem(title: "开始专注", action: #selector(menuToggleFocus), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)
        self.toggleMenuItem = toggleItem

        let endItem = NSMenuItem(title: "结束本次专注", action: #selector(menuEndSession), keyEquivalent: "")
        endItem.target = self
        endItem.isHidden = true
        menu.addItem(endItem)
        self.endMenuItem = endItem

        let skipItem = NSMenuItem(title: "跳过当前休息", action: #selector(menuSkipBreak), keyEquivalent: "")
        skipItem.target = self
        skipItem.isHidden = true
        menu.addItem(skipItem)
        self.skipMenuItem = skipItem

        menu.addItem(.separator())

        let pinItem = NSMenuItem(title: "主窗口置顶", action: #selector(menuTogglePin), keyEquivalent: "")
        pinItem.target = self
        pinItem.state = settings.isAlwaysOnTop ? .on : .off
        menu.addItem(pinItem)
        self.pinMenuItem = pinItem

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 微歇", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        self.statusMenu = menu
        self.statusItem = item
        updateStatusBar()
    }

    private func setupAppMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "退出 微歇 FocusChime",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu

        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(
            withTitle: "隐藏到菜单栏",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenuItem.submenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func updateStatusBar() {
        guard let button = statusItem?.button else { return }
        let title = timerManager.menuBarTitle
        button.title = title.isEmpty ? "" : " \(title)"

        let symbolName: String
        switch timerManager.phase {
        case .idle:
            symbolName = "bell.badge"
        case .focusing:
            symbolName = timerManager.isPaused ? "pause.circle" : "circle.circle"
        case .microBreak:
            symbolName = timerManager.isPaused ? "pause.circle" : "eye.slash"
        case .longBreak:
            symbolName = timerManager.isPaused ? "pause.circle" : "cup.and.saucer"
        }
        button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "微歇")

        switch timerManager.phase {
        case .idle:
            toggleMenuItem?.title = "开始专注"
            endMenuItem?.isHidden = true
            skipMenuItem?.isHidden = true
        case .focusing:
            toggleMenuItem?.title = timerManager.isPaused ? "继续专注" : "暂停专注"
            endMenuItem?.isHidden = false
            skipMenuItem?.isHidden = true
        case .microBreak:
            toggleMenuItem?.title = timerManager.isPaused ? "继续微歇" : "暂停微歇"
            endMenuItem?.isHidden = false
            skipMenuItem?.title = "跳过本次微歇"
            skipMenuItem?.isHidden = false
        case .longBreak:
            toggleMenuItem?.title = timerManager.isPaused ? "继续休息" : "暂停休息"
            endMenuItem?.isHidden = false
            skipMenuItem?.title = "跳过休息，开始下一轮"
            skipMenuItem?.isHidden = false
        }
    }

    private func showMainWindow() {
        guard let window else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Actions

    @objc private func statusItemClicked(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            showMainWindow()
            return
        }
        if event.type == .rightMouseUp {
            if let menu = statusMenu, let button = statusItem?.button {
                statusItem?.menu = menu
                button.performClick(nil)
                statusItem?.menu = nil
            }
        } else {
            if let window, window.isVisible && NSApp.isActive {
                window.orderOut(nil)
            } else {
                showMainWindow()
            }
        }
    }

    @objc private func menuShowWindow() {
        showMainWindow()
    }

    @objc private func menuToggleFocus() {
        if timerManager.phase == .idle {
            timerManager.startFocus(resetCycle: true)
        } else {
            timerManager.togglePause()
        }
    }

    @objc private func menuEndSession() {
        timerManager.endSession(saveRecord: true)
    }

    @objc private func menuSkipBreak() {
        if timerManager.phase == .microBreak {
            timerManager.skipMicroBreak()
        } else if timerManager.phase == .longBreak {
            timerManager.startNextCycleNow()
        }
    }

    @objc private func menuTogglePin() {
        settings.isAlwaysOnTop.toggle()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
