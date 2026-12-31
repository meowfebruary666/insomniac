import Foundation
import ios_system

/// The Unix tools of a terminal. An app on an iPhone cannot start other programs, so these are built in: ls, grep, curl, ssh and
/// many more, from https://github.com/holzschu/ios_system. They work in insomniac's own folder, which the Files app shows too.
final class Shell {
    /// What a tool wrote, and how it ended.
    var wrote: (Data) -> Void = { _ in }
    var ended: (Int32) -> Void = { _ in }

    /// The tools know a terminal by the address of its name, so that has to stay where it is.
    private let name: UnsafeMutablePointer<CChar>
    private var input: Int32 = -1
    private var keys: Int32 = -1
    private let lock = NSLock()
    private(set) var running = false

    static let home = URL.documentsDirectory
    private static let ready: Void = {
        initializeEnvironment()
        for (key, value) in ["HOME": home.path, "TERM": "xterm-256color", "COLORTERM": "truecolor", "LANG": "en_US.UTF-8", "LC_CTYPE": "UTF-8", "CLICOLOR": "1", "TERM_PROGRAM": "insomniac"] { setenv(key, value, 1) }
        // An iPhone has no list of certificates that curl could read, and without one it opens no https page.
        if let list = Bundle.main.path(forResource: "cacert", ofType: "pem") { for key in ["SSL_CERT_FILE", "CURL_CA_BUNDLE"] { setenv(key, list, 1) } }
        setlocale(LC_CTYPE, "UTF-8")
        _ = ios_setMiniRoot(home.path)
        // Writing to a tool that is already gone must not end the app.
        signal(SIGPIPE, SIG_IGN)
        try? FileManager.default.removeItem(at: kept)
        try? FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
    }()
    static var tools: [String] {
        _ = ready
        return (commandsAsArray() as? [String] ?? []).filter { !$0.isEmpty }.sorted()
    }

    init(_ id: UUID) {
        name = strdup("insomniac-\(id.uuidString)")
        _ = Self.ready
    }
    deinit { free(name) }

    /// Where the terminal is, with ~ for the home folder.
    private(set) var folder = Shell.home
    var place: String { Self.short(folder) }
    static func short(_ url: URL) -> String {
        let path = url.resolvingSymlinksInPath().path, base = home.resolvingSymlinksInPath().path
        return path == base ? "~" : path.hasPrefix(base + "/") ? "~" + path.dropFirst(base.count) : path
    }
    func open(in name: String) {
        let url = Self.home.appending(path: name.replacingOccurrences(of: "~/", with: ""))
        var isFolder: ObjCBool = false
        if !name.isEmpty, FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue { folder = url }
    }

    /// Runs one line. What it writes comes in pieces, on a thread of its own.
    func run(_ line: String, columns: Int, rows: Int) {
        var inside: [Int32] = [-1, -1], outside: [Int32] = [-1, -1], typed: [Int32] = [-1, -1]
        guard !running, pipe(&inside) == 0, pipe(&outside) == 0, pipe(&typed) == 0,
              let input = fdopen(inside[0], "r"), let output = fdopen(outside[1], "w"), let tty = fdopen(typed[0], "r") else {
            (inside + outside + typed).filter { $0 >= 0 }.forEach { close($0) }
            return ended(1)
        }
        // What is typed after a tool ended goes nowhere, without a signal.
        for end in [inside[1], typed[1]] { _ = fcntl(end, F_SETNOSIGPIPE, 1) }
        setvbuf(output, nil, _IOLBF, 0)
        lock.withLock { (self.input, keys, running) = (inside[1], typed[1], true) }
        let read = outside[0], done = DispatchSemaphore(value: 0), name = name, folder = folder
        Thread.detachNewThread { [weak self] in
            var bytes = [UInt8](repeating: 0, count: 16384)
            while true {
                let count = Darwin.read(read, &bytes, bytes.count)
                if count > 0 { self?.wrote(Data(bytes[0..<count])) } else if count == 0 || errno != EINTR { break }
            }
            close(read)
            done.signal()
        }
        // A new thread every time: the tools keep their streams per thread, and an old one would still have the last ones.
        let thread = Thread { [weak self] in
            ios_switchSession(name)
            ios_setContext(name)
            if FileManager.default.currentDirectoryPath != folder.path { ios_setDirectoryURL(folder) }
            setenv("COLUMNS", String(columns), 1)
            setenv("LINES", String(rows), 1)
            ios_setWindowSize(Int32(columns), Int32(rows), name)
            ios_setStreams(input, output, output)
            ios_settty(tty)
            let id = ios_fork()
            // File names on Apple's disks are written with their accents apart.
            var status = ios_system(line.decomposedStringWithCanonicalMapping)
            ios_waitpid(id)
            ios_releaseThreadId(id)
            if status == 0 { status = ios_getCommandStatus() }
            let now = URL(filePath: FileManager.default.currentDirectoryPath)
            self?.lock.withLock {
                if let self {
                    close(self.input)
                    close(self.keys)
                    (self.input, self.keys, self.running) = (-1, -1, false)
                }
            }
            if self == nil { close(inside[1]); close(typed[1]) }
            fflush(output)
            fclose(output)
            fclose(input)
            fclose(tty)
            // A tool that left something running in the background may never close its end.
            _ = done.wait(timeout: .now() + 2)
            self?.folder = now
            self?.ended(status)
        }
        thread.stackSize = 8 << 20
        thread.start()
    }
    func type(_ text: String) {
        // Asking for a password reads from the terminal itself, everything else from the input.
        lock.withLock {
            let to = ios_activePager() != 0 ? keys : input
            guard to >= 0 else { return }
            var bytes = Array(text.utf8)[...]
            while !bytes.isEmpty {
                let count = bytes.withUnsafeBytes { write(to, $0.baseAddress, $0.count) }
                if count > 0 { bytes = bytes.dropFirst(count) } else if errno != EINTR { break }
            }
        }
    }
    /// Ctrl+D.
    func end() { lock.withLock { if input >= 0 { close(input); input = -1 } } }
    /// Ctrl+C.
    func stop() {
        guard running else { return }
        ios_switchSession(name)
        ios_setContext(name)
        _ = ios_kill()
        // Something that waits for words has to notice that none will come.
        end()
    }

    // MARK: Files

    private static let kept = FileManager.default.temporaryDirectory.appending(path: "terminal")
    /// Puts what one of insomniac's own words said where a tool can read it.
    func keep(_ text: String) -> String {
        let url = Self.kept.appending(path: "said-\(UUID().uuidString.prefix(8)).txt")
        try? text.write(to: url, atomically: true, encoding: .utf8)
        DispatchQueue.main.asyncAfter(deadline: .now() + 600) { try? FileManager.default.removeItem(at: url) }
        return url.path
    }
    /// The files a half-written name could mean.
    func files(_ word: String) -> [String] {
        let plain = word.replacingOccurrences(of: "\\ ", with: " "), cut = plain.lastIndex(of: "/").map { plain.index(after: $0) } ?? plain.startIndex
        let before = String(plain[..<cut]), start = plain[cut...]
        let from = before.hasPrefix("~/") ? Self.home.appending(path: String(before.dropFirst(2))) : before.hasPrefix("/") ? URL(filePath: before) : folder.appending(path: before)
        let names = (try? FileManager.default.contentsOfDirectory(at: from, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return names.filter { $0.lastPathComponent.hasPrefix(start) && (start.hasPrefix(".") || !$0.lastPathComponent.hasPrefix(".")) }
            .map { (before + $0.lastPathComponent).replacingOccurrences(of: " ", with: "\\ ") + ((try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true ? "/" : "") }.sorted()
    }
}

/// How busy this iPhone is.
@MainActor
enum System {
    private static var before: (busy: Double, all: Double)?
    /// The same as numbers from 0 to 1. Asking is quick, but every second is enough.
    static var busy: Double { fresh(); return last.busy }
    static var filled: Double { fresh(); return last.filled }
    private static var last = (at: Date.distantPast, busy: 0.0, filled: 0.0)
    private static func fresh() {
        guard last.at.timeIntervalSinceNow < -1 else { return }
        let parts = memory().split(separator: " ").compactMap { Double($0) }
        last = (.now, (Double(processor().dropLast()) ?? 0) / 100, parts.count == 2 && parts[1] > 0 ? parts[0] / parts[1] : 0)
    }
    static func processor() -> String {
        var info = host_cpu_load_info(), count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let went = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) } }
        guard went == KERN_SUCCESS else { return "–" }
        let ticks = info.cpu_ticks, all = Double(ticks.0) + Double(ticks.1) + Double(ticks.2) + Double(ticks.3), busy = all - Double(ticks.2)
        defer { before = (busy, all) }
        // The first time there is nothing to compare with, so it says how it was since the phone started.
        let last = before ?? (0, 0)
        guard all > last.all else { return "0%" }
        return "\(Int((busy - last.busy) / (all - last.all) * 100))%"
    }
    static func memory() -> String {
        var info = vm_statistics64(), count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let went = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) } }
        let whole = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        guard went == KERN_SUCCESS else { return String(format: "%.0f GB", whole) }
        let pages = Double(info.active_count) + Double(info.wire_count) + Double(info.compressor_page_count)
        return String(format: "%.1f of %.0f GB", pages * Double(getpagesize()) / 1_073_741_824, whole.rounded(.up))
    }
    static func disk() -> String {
        let all = try? URL.documentsDirectory.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        guard let whole = all?.volumeTotalCapacity, let free = all?.volumeAvailableCapacityForImportantUsage else { return "–" }
        return "\((Int64(whole) - free) / 1_000_000_000) of \(whole / 1_000_000_000) GB"
    }
}
