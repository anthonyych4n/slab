#if !APP_STORE
import Combine
import Foundation

@MainActor
final class AutomationController: ObservableObject {
    enum Status: Equatable {
        case off, listening, error(String)
    }

    static let shared = AutomationController()
    @Published private(set) var status = Status.off
    private var server: AutomationSocketServer?
    private var defaultsObserver: AnyCancellable?

    private init() {}

    func configure(windowManager: WindowManager) {
        stop()
        let backend = WindowAutomation(windows: windowManager)
        server = AutomationSocketServer(handle: backend.handle)
        defaultsObserver = NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
        refresh()
    }

    func stop() {
        defaultsObserver = nil
        server?.stop()
        server = nil
        status = .off
    }

    private func refresh() {
        guard Defaults.automationEnabled else {
            server?.stop()
            if status != .off { status = .off }
            return
        }
        guard let server, status == .off else { return }
        do {
            try server.start()
            status = .listening
        } catch {
            status = .error(error.localizedDescription)
        }
    }
}
#endif
