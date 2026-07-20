//
//  CommandRunner.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Darwin
import Foundation

/// Runs a command-line tool and collects its output.
enum CommandRunner {

    /// How long a tool may run before it is signalled.
    static let defaultTimeout: TimeInterval = 15

    /// Grace period between `SIGTERM` and `SIGKILL`.
    private static let terminationGrace: TimeInterval = 2

    /// Ceiling on collected output, so a runaway tool cannot exhaust memory.
    private static let maximumOutputBytes = 8 * 1024 * 1024

    /// Locates a tool by checking each candidate path in order.
    ///
    /// - Parameter candidatePaths: Absolute paths to try, most preferred first.
    /// - Returns: The first executable path found, or `nil`.
    static func locate(_ candidatePaths: [String]) -> URL? {
        let fileManager = FileManager.default
        return candidatePaths
            .first { fileManager.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    /// Runs a tool and returns everything it wrote to standard output.
    ///
    /// The exit status is deliberately ignored: `smartctl` sets status bits for
    /// advisory conditions while still writing valid output, so the caller
    /// decides whether the payload is usable.
    ///
    /// - Parameters:
    ///   - executableURL: Absolute path to the tool.
    ///   - arguments: Arguments to pass.
    ///   - timeout: Seconds to wait before signalling the tool.
    /// - Returns: Raw standard output.
    /// - Throws: ``DriveHealthError/readFailed(reason:)`` when the tool cannot be
    ///   launched, times out, or produces more output than will be accepted.
    static func run(
        _ executableURL: URL,
        arguments: [String],
        timeout: TimeInterval = defaultTimeout
    ) throws -> Data {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments

        let output = Pipe()
        process.standardOutput = output

        // Discard stderr through the null device rather than a Pipe. An unread
        // Pipe deadlocks: once the child fills the stderr buffer it blocks in
        // write(2) and stops producing stdout, while this side blocks reading
        // stdout. `smartctl` emits per-attribute warnings on stderr, so that
        // buffer is reachable in practice.
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw DriveHealthError.readFailed(reason: error.localizedDescription)
        }

        // Signalling by pid rather than capturing `process`, which is not
        // Sendable and cannot cross into these closures.
        let pid = process.processIdentifier
        let terminate = DispatchWorkItem { kill(pid, SIGTERM) }
        let forceKill = DispatchWorkItem { kill(pid, SIGKILL) }
        let queue = DispatchQueue.global(qos: .utility)
        queue.asyncAfter(deadline: .now() + timeout, execute: terminate)
        queue.asyncAfter(deadline: .now() + timeout + terminationGrace, execute: forceKill)

        defer {
            terminate.cancel()
            forceKill.cancel()
        }

        // Read incrementally so the total can be capped. `availableData` blocks
        // until there is something to read or the child closes the pipe.
        var data = Data()
        var exceededLimit = false
        let handle = output.fileHandleForReading
        while true {
            let chunk = handle.availableData
            if chunk.isEmpty { break }
            data.append(chunk)
            if data.count > maximumOutputBytes {
                exceededLimit = true
                kill(pid, SIGKILL)
                break
            }
        }
        process.waitUntilExit()

        if exceededLimit {
            throw DriveHealthError.readFailed(
                reason: "\(executableURL.lastPathComponent) produced more output than expected."
            )
        }
        if process.terminationReason == .uncaughtSignal {
            throw DriveHealthError.readFailed(
                reason: "\(executableURL.lastPathComponent) stopped responding and was ended."
            )
        }
        return data
    }
}
