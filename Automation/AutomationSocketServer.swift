#if !APP_STORE
import Darwin
import Foundation

@MainActor
final class AutomationSocketServer {
    typealias Handler = @MainActor (AutomationRequest, @escaping () -> Bool) async throws -> Any

    private let path: String
    private let handle: Handler
    private var listener: DispatchSourceRead?
    private var directoryFD: Int32 = -1
    private var clients = Set<Int32>()

    init(path: String = AutomationSocket.path, handle: @escaping Handler) {
        self.path = path
        self.handle = handle
    }

    func start() throws {
        guard listener == nil else { return }
        let lock = try Self.lockDirectory(for: path)
        do {
            let fd = try openListener()
            let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
            source.setEventHandler { [weak self] in
                guard self?.listener?.handle == UInt(fd) else { return }
                self?.acceptClients(on: fd)
            }
            source.setCancelHandler { close(fd) }
            directoryFD = lock
            listener = source
            source.resume()
        } catch {
            close(lock)
            throw error
        }
    }

    func stop() {
        guard let listener else { return }
        self.listener = nil
        listener.cancel()
        unlink(path)
        close(directoryFD)
        directoryFD = -1
        // Interrupt in-flight I/O. Each worker's completion closes its own
        // descriptor, so it can never accidentally write to a reused descriptor.
        for fd in clients { shutdown(fd, SHUT_RDWR) }
        clients.removeAll()
    }

    private static func lockDirectory(for path: String) throws -> Int32 {
        let directory = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(
            atPath: (directory as NSString).deletingLastPathComponent, withIntermediateDirectories: true
        )
        if mkdir(directory, 0o700) != 0, errno != EEXIST {
            throw AutomationSocket.posixError("Create automation directory")
        }
        let fd = open(directory, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw AutomationSocket.posixError("Open automation directory") }
        do {
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_uid == getuid() else {
                throw AutomationError("The automation directory must belong to your macOS user.")
            }
            // Serialize pathname ownership across Slab processes, including
            // stale sockets left by a process that was force quit.
            guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
                throw AutomationSocket.posixError("Lock automation directory")
            }
            guard fchmod(fd, 0o700) == 0 else {
                throw AutomationSocket.posixError("Secure automation directory")
            }
            return fd
        } catch {
            close(fd)
            throw error
        }
    }

    private func openListener() throws -> Int32 {
        try removeStaleSocket()
        let fd = try AutomationSocket.make()
        var bound = false
        do {
            guard try AutomationSocket.withAddress(path, { bind(fd, $0, $1) }) == 0 else {
                throw AutomationSocket.posixError("Bind automation socket")
            }
            bound = true
            guard chmod(path, 0o600) == 0, listen(fd, 16) == 0 else {
                throw AutomationSocket.posixError("Start automation listener")
            }
            return fd
        } catch {
            close(fd)
            if bound { unlink(path) }
            throw error
        }
    }

    private func removeStaleSocket() throws {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            if errno == ENOENT { return }
            throw AutomationSocket.posixError("Inspect automation socket")
        }
        guard info.st_uid == getuid(), info.st_mode & S_IFMT == S_IFSOCK else {
            throw AutomationError("The automation socket path is occupied by an unexpected file.")
        }
        let probe = try AutomationSocket.make()
        defer { close(probe) }
        let connected = try AutomationSocket.withAddress(path) { connect(probe, $0, $1) }
        guard connected == -1, errno == ECONNREFUSED else {
            throw AutomationError("The automation socket is already in use or cannot be checked.")
        }
        guard unlink(path) == 0 else { throw AutomationSocket.posixError("Remove stale automation socket") }
    }

    private func acceptClients(on listenerFD: Int32) {
        // Yield to the UI between batches, even if clients keep connecting.
        for _ in 0..<16 {
            let fd = accept(listenerFD, nil, nil)
            if fd < 0 { return }
            guard clients.count < 16, AutomationSocket.peerIsCurrentUser(fd),
                  (try? AutomationSocket.configure(fd)) != nil else {
                close(fd)
                continue
            }
            clients.insert(fd)
            DispatchQueue.global(qos: .userInitiated).async {
                let line = try? AutomationSocket.readLine(from: fd, timeout: 3)
                Task { @MainActor in await self.process(line, from: fd) }
            }
        }
    }

    private func process(_ line: Data?, from fd: Int32) async {
        guard clients.contains(fd), let line else {
            finish(fd)
            return
        }
        let reply = await response(to: line, from: fd)
        guard clients.contains(fd) else {
            finish(fd)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            if let data = try? Self.encodeReply(reply) {
                try? AutomationSocket.writeLine(data, to: fd, timeout: 3)
            }
            DispatchQueue.main.async { self.finish(fd) }
        }
    }

    nonisolated private static func encodeReply(_ reply: AutomationResponse) throws -> Data {
        let data = try AutomationJSON.encode(reply.json)
        guard data.count > AutomationSocket.maxLineBytes else { return data }
        let error = AutomationError("Slab's response exceeds the message size limit.")
        return try AutomationJSON.encode(AutomationResponse(id: reply.id, outcome: .failure(error)).json)
    }

    private func response(to line: Data, from fd: Int32) async -> AutomationResponse {
        let json = (try? AutomationJSON.decode(line)) as? JSONObject ?? [:]
        let validID = json["id"].flatMap { AutomationJSON.isRequestID($0) ? $0 : nil }
        do {
            let request = try AutomationRequest(json: json)
            let result = try await handle(request) { [weak self] in self?.clients.contains(fd) == true }
            return AutomationResponse(id: request.id, outcome: .success(result))
        } catch {
            return AutomationResponse(id: validID ?? NSNull(), outcome: .failure(AutomationError(error.localizedDescription)))
        }
    }

    private func finish(_ fd: Int32) {
        clients.remove(fd)
        close(fd)
    }
}
#endif
