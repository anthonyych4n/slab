import Darwin
import Foundation

enum AutomationSocket {
    static let path = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Slab/automation.sock").path

    // Local requests are small. Allow room for large lists of window titles and layouts.
    static let maxLineBytes = 1024 * 1024

    static func make() throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw posixError("Create socket") }
        do {
            try configure(fd)
            return fd
        } catch {
            close(fd)
            throw error
        }
    }

    static func configure(_ fd: Int32) throws {
        var noSignal: Int32 = 1
        guard fcntl(fd, F_SETFL, O_NONBLOCK) != -1,
              fcntl(fd, F_SETFD, FD_CLOEXEC) != -1,
              setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout.size(ofValue: noSignal))) == 0
        else { throw posixError("Configure socket") }
    }

    static func withAddress<T>(
        _ path: String, _ body: (UnsafePointer<sockaddr>, socklen_t) -> T
    ) throws -> T {
        var address = sockaddr_un()
        let bytes = path.utf8CString
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else {
            throw AutomationError("The automation socket path is too long for macOS.")
        }
        address.sun_family = sa_family_t(AF_UNIX)
        let length = socklen_t(2 + bytes.count) // sun_len and sun_family, then the NUL-terminated path
        address.sun_len = UInt8(length)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes.map(UInt8.init(bitPattern:))) }
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { body($0, length) }
        }
    }

    static func peerIsCurrentUser(_ fd: Int32) -> Bool {
        var uid: uid_t = 0
        var gid: gid_t = 0
        return getpeereid(fd, &uid, &gid) == 0 && uid == getuid()
    }

    static func readLine(from fd: Int32, timeout: TimeInterval) throws -> Data {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        var line = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            try wait(fd, for: POLLIN, until: deadline)
            let count = buffer.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if count == 0 { throw AutomationError("Slab closed the connection before sending a complete message.") }
            if count < 0 {
                if errno == EINTR || errno == EAGAIN { continue }
                throw posixError("Read automation message")
            }
            let chunk = buffer.prefix(count)
            let newline = chunk.firstIndex(of: 10)
            let end = newline ?? count
            guard line.count + end <= maxLineBytes else {
                throw AutomationError("The automation message exceeds the size limit.")
            }
            line.append(contentsOf: chunk.prefix(end))
            if newline != nil { return line }
        }
    }

    static func writeLine(_ line: Data, to fd: Int32, timeout: TimeInterval) throws {
        guard line.count <= maxLineBytes else { throw AutomationError("The automation message exceeds the size limit.") }
        var data = line
        data.append(10)
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                try wait(fd, for: POLLOUT, until: deadline)
                let count = write(fd, bytes.baseAddress?.advanced(by: offset), bytes.count - offset)
                if count <= 0 {
                    if count < 0, errno == EINTR || errno == EAGAIN { continue }
                    throw posixError("Write automation message")
                }
                offset += count
            }
        }
    }

    private static func wait(_ fd: Int32, for events: Int32, until deadline: TimeInterval) throws {
        while true {
            let remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { throw AutomationError("The automation connection timed out.") }
            var pollFD = pollfd(fd: fd, events: Int16(events), revents: 0)
            let result = poll(&pollFD, 1, Int32((remaining * 1000).rounded(.up)))
            if result > 0 { return }
            if result == 0 || errno == EINTR { continue }
            throw posixError("Wait for automation message")
        }
    }

    static func posixError(_ action: String) -> AutomationError {
        AutomationError("\(action): \(String(cString: strerror(errno))).")
    }
}

struct AutomationSocketClient {
    var path = AutomationSocket.path

    func send(_ request: AutomationRequest) throws -> AutomationResponse {
        let fd = try AutomationSocket.make()
        defer { close(fd) }
        let result = try AutomationSocket.withAddress(path) { connect(fd, $0, $1) }
        guard result == 0, AutomationSocket.peerIsCurrentUser(fd) else { throw AutomationError.unavailable }

        try AutomationSocket.writeLine(AutomationJSON.encode(request.json), to: fd, timeout: 5)
        let line = try AutomationSocket.readLine(from: fd, timeout: 30)
        guard let json = try AutomationJSON.decode(line) as? JSONObject,
              let responseID = json["id"],
              (try? AutomationJSON.encode(responseID)) == (try? AutomationJSON.encode(request.id))
        else { throw AutomationError("Invalid response from Slab.") }
        return try AutomationResponse(json: json)
    }
}
