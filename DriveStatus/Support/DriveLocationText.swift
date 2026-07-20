//
//  DriveLocationText.swift
//  DriveStatus
//
//  Created by Max Lutsky.
//

import DriveHealthKit
import Foundation

/// Turns a drive's location into display text.
///
/// Exists so "Internal" and "External" live in the String Catalog once, rather
/// than as literals repeated at each place a drive is described.
enum DriveLocationText {

    /// Returns the localized location of a drive.
    ///
    /// - Parameter identity: The drive being described.
    /// - Returns: Localized text for an internal or external drive.
    static func of(_ identity: DriveIdentity) -> String {
        identity.isInternal
            ? String(localized: "Internal", comment: "A drive built into the Mac")
            : String(localized: "External", comment: "A drive attached to the Mac")
    }
}
