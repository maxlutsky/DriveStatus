//
//  IORegistryDataSource.swift
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

import Foundation
import IOKit

/// Enumerates physical drives from IORegistry properties alone.
///
/// Reports no endurance data — every reading comes back with a `nil` lifetime
/// and ``DriveHealthStatus/unknown``. It exists so the list stays populated on
/// machines where no SMART source works, and as a way to confirm that a drive is
/// visible at all when a richer source returns nothing.
struct IORegistryDataSource: DriveDataSource {

    var kind: DriveDataSourceKind { .ioRegistry }

    func isAvailable() async -> Bool {
        await Task.detached(priority: .utility) {
            let services = IOKitSupport.services(ofClass: "IOBlockStorageDevice")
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

extension IORegistryDataSource {

    private static func scan() throws -> [DriveHealth] {
        let services = IOKitSupport.services(ofClass: "IOBlockStorageDevice")
        defer { services.forEach { IOObjectRelease($0) } }

        guard !services.isEmpty else {
            throw DriveHealthError.sourceUnavailable(.ioRegistry)
        }
        return services.compactMap(readDrive(from:))
    }

    private static func readDrive(from service: io_service_t) -> DriveHealth? {
        let deviceCharacteristics = IOKitSupport.property("Device Characteristics", of: service) as? [String: Any]
        let protocolCharacteristics = IOKitSupport.property("Protocol Characteristics", of: service) as? [String: Any]

        let interconnect = protocolCharacteristics?["Physical Interconnect"] as? String
            ?? IOKitSupport.inheritedString("Physical Interconnect", of: service)
            ?? ""
        let connection = DriveConnection(rawDescription: interconnect)

        // Disk images and other synthetic devices are not drives worth reporting.
        guard connection != .virtual else { return nil }

        let location = protocolCharacteristics?["Physical Interconnect Location"] as? String
            ?? IOKitSupport.inheritedString("Physical Interconnect Location", of: service)

        let model = deviceCharacteristics?["Product Name"] as? String
            ?? IOKitSupport.inheritedString("Model Number", of: service)
            ?? IOKitSupport.name(of: service)

        // Without whole media there is nothing inserted, which is how an empty
        // card reader presents itself. Not a drive worth listing.
        guard let media = IOKitSupport.wholeMedia(under: service) else { return nil }
        defer { IOObjectRelease(media) }

        let identity = DriveIdentity(
            modelName: model.trimmingCharacters(in: .whitespaces),
            serialNumber: (deviceCharacteristics?["Serial Number"] as? String)?
                .trimmingCharacters(in: .whitespaces),
            firmwareRevision: (deviceCharacteristics?["Product Revision Level"] as? String)?
                .trimmingCharacters(in: .whitespaces),
            bsdName: IOKitSupport.string("BSD Name", of: media),
            capacityBytes: IOKitSupport.integer("Size", of: media),
            connection: connection,
            medium: DriveMedium(rawDescription: deviceCharacteristics?["Medium Type"] as? String),
            isInternal: location?.caseInsensitiveCompare("External") != .orderedSame
        )

        return DriveHealth(
            identity: identity,
            lifetime: nil,
            status: .unknown,
            metrics: [],
            providedBy: .ioRegistry
        )
    }
}
