//
//  NVMeSMARTDataSource.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import CNVMeSMART
import Foundation
import IOKit

/// Reads the NVMe SMART log directly through IOKit's `IONVMeSMARTInterface`
/// plug-in.
///
/// This is the preferred source: it needs no root, no entitlement, and no
/// external tooling. It does need the App Sandbox disabled, because the sandbox
/// denies the user client this opens.
struct NVMeSMARTDataSource: DriveDataSource {

    var kind: DriveDataSourceKind { .nvmeSMART }

    func isAvailable() async -> Bool {
        await Task.detached(priority: .utility) {
            let services = IOKitSupport.services(withProperty: IOKitSupport.nvmeSMARTCapableKey, equalTo: true)
            defer { services.forEach { IOObjectRelease($0) } }
            return !services.isEmpty
        }.value
    }

    func loadDrives() async throws -> [DriveHealth] {
        try await Task.detached(priority: .userInitiated) {
            try Self.scan()
        }.value
    }
}

extension NVMeSMARTDataSource {

    /// NVMe reports throughput in 512,000-byte units, per the specification.
    private static let dataUnitBytes: UInt64 = 512_000

    // Byte sequences reproduced from Apple's NVMeSMARTLibExternal.h and
    // IOCFPlugIn.h (APSL 2.0), which define them as C function-like macros that
    // Swift cannot use. See ACKNOWLEDGEMENTS.md.
    //
    // Computed rather than stored: `CFUUID` is not `Sendable`, so a static
    // constant would not compile under strict concurrency. The underlying
    // constant UUIDs are cached by CoreFoundation, so this stays cheap.
    private static var userClientTypeID: CFUUID {
        CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xAA, 0x0F, 0xA6, 0xF9, 0xC2, 0xD6, 0x45, 0x7F,
            0xB1, 0x0B, 0x59, 0xA1, 0x32, 0x53, 0x29, 0x2F
        )
    }

    private static var smartInterfaceID: CFUUID {
        CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xCC, 0xD1, 0xDB, 0x19, 0xFD, 0x9A, 0x4D, 0xAF,
            0xBF, 0x95, 0x12, 0x45, 0x4B, 0x23, 0x0A, 0xB6
        )
    }

    private static var plugInInterfaceID: CFUUID {
        CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xC2, 0x44, 0xE8, 0x58, 0x10, 0x9C, 0x11, 0xD4,
            0x91, 0xD4, 0x00, 0x50, 0xE4, 0xC6, 0x42, 0x6F
        )
    }

    /// Blocking IOKit work, always called from a detached task.
    private static func scan() throws -> [DriveHealth] {
        let services = IOKitSupport.services(withProperty: IOKitSupport.nvmeSMARTCapableKey, equalTo: true)
        defer { services.forEach { IOObjectRelease($0) } }

        guard !services.isEmpty else {
            throw DriveHealthError.sourceUnavailable(.nvmeSMART)
        }

        let drives = services.compactMap(readDrive(from:))

        // Services exist but none would open: on macOS this is the sandbox
        // denying the user client rather than a hardware problem.
        guard !drives.isEmpty else { throw DriveHealthError.accessDenied }
        return drives
    }

    private static func readDrive(from service: io_service_t) -> DriveHealth? {
        var pluginInterface: UnsafeMutablePointer<UnsafeMutablePointer<IOCFPlugInInterface>?>?
        var score: Int32 = 0
        let created = IOCreatePlugInInterfaceForService(
            service,
            userClientTypeID,
            plugInInterfaceID,
            &pluginInterface,
            &score
        )
        guard created == KERN_SUCCESS,
              let plugin = pluginInterface,
              let pluginVTable = plugin.pointee
        else { return nil }
        defer { _ = IODestroyPlugInInterface(plugin) }

        var rawInterface: LPVOID?
        let queried = pluginVTable.pointee.QueryInterface(
            plugin,
            CFUUIDGetUUIDBytes(smartInterfaceID),
            &rawInterface
        )
        guard queried == S_OK, let rawInterface else { return nil }

        let smart = rawInterface.assumingMemoryBound(to: UnsafeMutablePointer<IONVMeSMARTInterface>.self)
        defer { _ = smart.pointee.pointee.Release(smart) }

        var smartData = NVMeSMARTData()
        guard smart.pointee.pointee.SMARTReadData(smart, &smartData) == kIOReturnSuccess else {
            return nil
        }

        var identifyData = NVMeIdentifyControllerStruct()
        let identifyResult = smart.pointee.pointee.GetIdentifyData(smart, &identifyData, 0)
        let identify = identifyResult == kIOReturnSuccess ? identifyData : nil

        return makeHealth(service: service, smart: smartData, identify: identify)
    }

    private static func makeHealth(
        service: io_service_t,
        smart: NVMeSMARTData,
        identify: NVMeIdentifyControllerStruct?
    ) -> DriveHealth {
        let identity = makeIdentity(service: service, identify: identify)

        let lifetime = DriveLifetime(
            percentageUsed: Int(smart.PERCENTAGE_USED),
            availableSparePercentage: Int(smart.AVAILABLE_SPARE),
            availableSpareThresholdPercentage: Int(smart.AVAILABLE_SPARE_THRESHOLD)
        )

        let mediaErrors = smart.MEDIA_ERRORS.0
        let status = DriveHealthStatus.evaluate(
            lifetime: lifetime,
            criticalWarning: smart.CRITICAL_WARNING,
            mediaErrors: mediaErrors
        )

        // The NVMe composite temperature is reported in Kelvin.
        let celsius = Double(smart.TEMPERATURE) - 273.15

        let metrics: [DriveMetric] = [
            DriveMetric(kind: .temperature, value: .celsius(celsius)),
            DriveMetric(kind: .powerOnHours, value: .hours(smart.POWER_ON_HOURS.0)),
            DriveMetric(kind: .powerCycles, value: .count(smart.POWER_CYCLES.0)),
            DriveMetric(kind: .dataWritten, value: .bytes(smart.DATA_UNITS_WRITTEN.0 &* dataUnitBytes)),
            DriveMetric(kind: .dataRead, value: .bytes(smart.DATA_UNITS_READ.0 &* dataUnitBytes)),
            DriveMetric(kind: .unsafeShutdowns, value: .count(smart.UNSAFE_SHUTDOWNS.0)),
            DriveMetric(kind: .availableSpare, value: .percentage(Int(smart.AVAILABLE_SPARE))),
            DriveMetric(kind: .mediaErrors, value: .count(mediaErrors)),
            DriveMetric(kind: .errorLogEntries, value: .count(smart.NUM_ERROR_INFO_LOG_ENTRIES.0))
        ]

        return DriveHealth(
            identity: identity,
            lifetime: lifetime,
            status: status,
            metrics: metrics,
            providedBy: .nvmeSMART
        )
    }

    private static func makeIdentity(
        service: io_service_t,
        identify: NVMeIdentifyControllerStruct?
    ) -> DriveIdentity {
        let media = IOKitSupport.wholeMedia(under: service)
        defer { if let media { IOObjectRelease(media) } }

        let model = identify.map { IOKitSupport.asciiField($0.MODEL_NUMBER) }
            ?? IOKitSupport.inheritedString("Model Number", of: service)
            ?? IOKitSupport.name(of: service)

        let serial = identify.map { IOKitSupport.asciiField($0.SERIAL_NUMBER) }
            ?? IOKitSupport.inheritedString("Serial Number", of: service)

        let firmware = identify.map { IOKitSupport.asciiField($0.FW_REVISION) }
            ?? IOKitSupport.inheritedString("Firmware Revision", of: service)

        let interconnect = IOKitSupport.inheritedString("Physical Interconnect", of: service) ?? "NVMe"
        let location = IOKitSupport.inheritedString("Physical Interconnect Location", of: service)

        return DriveIdentity(
            modelName: model.isEmpty ? "NVMe Drive" : model,
            serialNumber: serial.flatMap { $0.isEmpty ? nil : $0 },
            firmwareRevision: firmware.flatMap { $0.isEmpty ? nil : $0 },
            bsdName: media.flatMap { IOKitSupport.string("BSD Name", of: $0) },
            capacityBytes: media.flatMap { IOKitSupport.integer("Size", of: $0) },
            connection: DriveConnection(rawDescription: interconnect),
            isInternal: location?.caseInsensitiveCompare("External") != .orderedSame
        )
    }
}
