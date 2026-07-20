//
//  CommandRunner.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation

/// Runs a command-line tool and collects its output.
enum CommandRunner {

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
    /// - Returns: Raw standard output.
    /// - Throws: ``DriveHealthError/readFailed(reason:)`` when the tool cannot be launched.
    static func run(_ executableURL: URL, arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            throw DriveHealthError.readFailed(reason: error.localizedDescription)
        }

        // Read before waiting so a large payload cannot fill the pipe buffer
        // and deadlock the child.
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return data
    }
}
