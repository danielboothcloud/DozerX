/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// Adapted from Dozer/MenuBar27/MenuBarItemScanner.swift in lylehust/Dozer (MPL-2.0).

import ApplicationServices
import Cocoa

/// One status item in the menu bar, as Accessibility reports it.
nonisolated struct MenuBarItem: Sendable {
    let bundleID: String
    let processID: pid_t
    let x: CGFloat
}

/// Reads the menu bar items and their positions with Accessibility.
///
/// On macOS 27 the app cannot read the screen position of status items from their
/// windows. Accessibility is the only way to find which item belongs to which app,
/// and where it is.
nonisolated enum MenuBarItemScanner {
    /// An app that does not answer must not stop the scan.
    private static let messagingTimeout: Float = 0.4

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt for the Accessibility permission.
    static func requestTrust() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Returns all status items, from left to right.
    /// Do not call this on the main thread: the scan also reads the items of this app.
    static func scan() -> [MenuBarItem] {
        var items: [MenuBarItem] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy != .prohibited, let bundleID = app.bundleIdentifier else {
                continue
            }
            let processID = app.processIdentifier
            for element in extrasMenuBarItems(of: processID) {
                if let x = position(of: element) {
                    items.append(MenuBarItem(bundleID: bundleID, processID: processID, x: x))
                }
            }
        }
        return items.sorted { $0.x < $1.x }
    }

    private static func extrasMenuBarItems(of processID: pid_t) -> [AXUIElement] {
        let application = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(application, messagingTimeout)

        var barValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            application, kAXExtrasMenuBarAttribute as CFString, &barValue
        ) == .success,
            let bar = barValue,
            CFGetTypeID(bar) == AXUIElementGetTypeID()
        else {
            return []
        }

        var childrenValue: CFTypeRef?
        // The type ID check above makes this cast safe.
        let barElement = bar as! AXUIElement
        guard AXUIElementCopyAttributeValue(
            barElement, kAXChildrenAttribute as CFString, &childrenValue
        ) == .success,
            let children = childrenValue as? [AXUIElement]
        else {
            return []
        }
        return children
    }

    private static func position(of element: AXUIElement) -> CGFloat? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &value) == .success,
            let axValue = value,
            CFGetTypeID(axValue) == AXValueGetTypeID()
        else {
            return nil
        }
        var point = CGPoint.zero
        // The type ID check above makes this cast safe.
        guard AXValueGetValue(axValue as! AXValue, .cgPoint, &point) else {
            return nil
        }
        return point.x
    }
}
