import Foundation

/// Runs the user's own, unmodified Claude Code: https://code.claude.com/docs/en/headless
///
/// Sign-in happens only inside Claude Code. Refinr never reads its credentials.
struct ClaudeCodeProvider: AIProvider {
    private static let invisible = "\u{200B}"

    func models(key: String) async throws -> [AIModel] {
        guard let claude = await Self.find() else {
            throw ProviderError.notSetUp("Install Claude Code first.")
        }
        // Only the exit code is used. The output includes account details, so it's thrown away.
        guard try await Self.run(claude, ["auth", "status"]).status == 0 else {
            throw ProviderError.notSetUp("Open Claude Code and sign in.")
        }
        // Claude Code's own names for the newest model of each kind.
        return ["Opus", "Sonnet", "Haiku"].map { AIModel(id: $0.lowercased(), name: $0) }
    }

    func enhance(_ text: String, model: String, key: String) async throws -> String {
        guard let claude = await Self.find() else {
            throw ProviderError.notSetUp("Install Claude Code first.")
        }
        let result = try await Self.run(
            claude, Self.arguments(model: model),
            input: EnhancementPrompt.userMessage(for: Self.disarm(text))
        )
        return try Self.reply(from: result).replacingOccurrences(of: "@" + Self.invisible, with: "@")
    }

    /// Claude Code attaches any file mentioned as "@path", even with all tools off.
    /// An invisible character after each "@" stops that.
    static func disarm(_ text: String) -> String {
        text.replacingOccurrences(of: "@", with: "@" + invisible)
    }

    static func arguments(model: String) -> [String] {
        [
            "-p", "--model", model, "--output-format", "json",
            "--system-prompt", EnhancementPrompt.system,
            // No tools of any kind, so selected text can't run commands or touch files.
            "--tools", "", "--disallowedTools", "*", "--strict-mcp-config", "--no-chrome",
            "--permission-prompts", "none",
            // Ignore the user's hooks, plugins, skills, CLAUDE.md and settings.
            "--safe-mode", "--setting-sources", "", "--disable-slash-commands",
            "--no-session-persistence",
        ]
    }

    static func reply(from result: Output) throws -> String {
        guard let json = (try? JSONSerialization.jsonObject(with: result.stdout)) as? JSON else {
            if result.stderr.contains("unknown option") {
                throw ProviderError.notSetUp("Update Claude Code to the latest version.")
            }
            throw ProviderError.other("Claude Code stopped unexpectedly. Check that it works in Terminal.")
        }
        let text = json["result"] as? String ?? ""
        guard json["is_error"] as? Bool == true else {
            switch json["stop_reason"] as? String {
            case "refusal": throw ProviderError.refused
            case "max_tokens": throw ProviderError.replyTooLong
            default: return text
            }
        }
        switch json["api_error_status"] as? Int {
        case 401, 403: throw ProviderError.notSetUp("Open Claude Code and sign in.")
        case 402, 429: throw ProviderError.usageLimit
        case 404: throw ProviderError.modelUnavailable
        default:
            if text.contains("/login") { throw ProviderError.notSetUp("Open Claude Code and sign in.") }
            throw ProviderError.other(text.isEmpty ? "Claude Code returned an error." : String(text.prefix(200)))
        }
    }

    // MARK: - Running the program

    struct Output {
        let status: Int32
        let stdout: Data
        let stderr: String
    }

    /// Apps don't get the PATH from Terminal, so look in the usual places, then ask the shell.
    private static func find() async -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let usual = [
            "\(home)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude",
            "\(home)/.claude/local/claude", "\(home)/.npm-global/bin/claude", "\(home)/.bun/bin/claude",
        ]
        if let path = usual.first(where: FileManager.default.isExecutableFile) {
            return URL(fileURLWithPath: path)
        }
        let shell = URL(fileURLWithPath: "/bin/zsh")
        guard let result = try? await run(shell, ["-lc", "command -v claude"], timeout: 5),
              let path = String(data: result.stdout, encoding: .utf8)?
                .split(separator: "\n").last.map(String.init),
              path.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: path)
        else { return nil }
        return URL(fileURLWithPath: path)
    }

    private static func run(
        _ program: URL, _ arguments: [String], input: String = "", timeout: Double = 120
    ) async throws -> Output {
        // An empty folder of our own, so no project's files or settings are picked up.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Refinr-Claude-Code")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        process.currentDirectoryURL = folder
        let current = ProcessInfo.processInfo.environment
        var environment = current.filter {
            ["HOME", "USER", "LOGNAME", "TMPDIR", "LANG", "CLAUDE_CONFIG_DIR"].contains($0.key)
        }
        // Claude Code installed with npm needs to find Node.
        environment["PATH"] = program.deletingLastPathComponent().path
            + ":/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        process.environment = environment

        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        // If the program quits early, writing to it should fail instead of crashing Refinr.
        _ = fcntl(stdin.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

        try Task.checkCancellation()
        try process.run()
        let didTimeOut = Flag()
        let timer = DispatchWorkItem {
            didTimeOut.set()
            process.terminate()
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timer)
        defer { timer.cancel() }

        return try await withTaskCancellationHandler {
            async let written: Void = background {
                try? stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
                try? stdin.fileHandleForWriting.close()
            }
            async let out = background { stdout.fileHandleForReading.readDataToEndOfFile() }
            async let err = background { stderr.fileHandleForReading.readDataToEndOfFile() }
            let (_, outData, errData) = await (written, out, err)
            await background { process.waitUntilExit() }
            try Task.checkCancellation()
            if didTimeOut.isSet { throw ProviderError.timedOut }
            return Output(
                status: process.terminationStatus, stdout: outData,
                stderr: String(data: errData, encoding: .utf8) ?? ""
            )
        } onCancel: {
            process.terminate()
        }
    }

    /// Runs blocking work off the main thread.
    private static func background<T>(_ work: @escaping () -> T) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async { continuation.resume(returning: work()) }
        }
    }

    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        var isSet: Bool { lock.withLock { value } }
        func set() { lock.withLock { value = true } }
    }
}
