import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {

    private var menuBarController: MenuBarController!
    private var windowManager: WindowManager!
    private var snapDetector: SnapDetector!
    private var snapAssist: SnapAssistController!
    private var hotkeyManager: HotkeyManager!
    private var preferencesWindow: PreferencesWindow?
    private var layoutPickerWindow: LayoutPickerWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests run inside the app as their host. Don't start Slab for
        // real there: no menu bar item, onboarding or permission polling.
        if Self.isHostingUnitTests { return }

        NSApp.setActivationPolicy(.accessory)

        menuBarController = MenuBarController()
        menuBarController.delegate = self
        menuBarController.setup()

        // On first launch the welcome window explains why Slab needs
        // Accessibility access and asks for it, so skip the bare system
        // prompt here; Slab still starts as soon as access is granted.
        let firstLaunch = Defaults.isFirstLaunch
        PermissionsChecker.requestIfNeeded(prompt: !firstLaunch) { [weak self] in
            self?.initializeManagers()
        }

        if firstLaunch {
            OnboardingController.show()
            Defaults.isFirstLaunch = false
        }
    }

    private static var isHostingUnitTests: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] != nil
            || env["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    func applicationWillTerminate(_ notification: Notification) {
        snapDetector?.stop()
        hotkeyManager?.teardown()
        snapAssist?.dismiss()
        #if !APP_STORE
        AutomationController.shared.stop()
        #endif
    }

    @MainActor private func initializeManagers() {
        windowManager = WindowManager()
        #if !APP_STORE
        AutomationController.shared.configure(windowManager: windowManager)
        #endif
        snapAssist = SnapAssistController(windowManager: windowManager)
        layoutPickerWindow = LayoutPickerWindow(windowManager: windowManager)

        snapDetector = SnapDetector(windowManager: windowManager)
        snapDetector.onDidSnap = { [weak self] layout, zone, window, screen in
            self?.snapAssist.begin(
                layout: layout,
                filledZone: zone,
                filledWindow: window,
                screen: screen
            )
        }
        snapDetector.start()

        hotkeyManager = HotkeyManager()
        hotkeyManager.setup { [weak self] action in
            self?.handleHotkeyAction(action)
        }
    }

    private func handleHotkeyAction(_ action: HotkeyAction) {
        guard let wm = windowManager else { return }
        // Window operations live in Core (WindowActions.swift); only actions
        // that open Slab UI are handled here.
        if !wm.perform(action), action == .openPicker {
            showLayoutPicker()
        }
    }

    func showLayoutPicker() {
        layoutPickerWindow?.show()
    }

    func showPreferences() {
        if preferencesWindow == nil {
            preferencesWindow = PreferencesWindow()
        }
        preferencesWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension AppDelegate: MenuBarControllerDelegate {
    func menuBarDidRequestLayoutPicker() { showLayoutPicker() }
    func menuBarDidRequestPreferences() { showPreferences() }
    func menuBarDidRequestRestoreGroup() {
        guard let wm = windowManager else { return }
        wm.groupStore.restoreLast(using: wm)
    }
    func menuBarHasRestorableGroup() -> Bool {
        windowManager?.groupStore.hasRestorableGroup ?? false
    }
    func menuBarDidRequestSnap(layout: AnyLayoutTemplate, zone: LayoutZone, in app: NSRunningApplication?) {
        guard let wm = windowManager else { return }
        wm.snapFocusedWindow(of: app, layout: layout, zone: zone)
        // The popover made Slab frontmost; give focus back to the window
        // that just moved.
        app?.activate(options: [])
    }
}
