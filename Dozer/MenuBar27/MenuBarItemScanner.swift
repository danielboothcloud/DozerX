/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// Ported from Dozer/MenuBar27/MenuBarItemScanner.swift in lylehust/Dozer 5.1.2 (MPL-2.0).

import ApplicationServices
import Cocoa

/// One status item in the menu bar, as Accessibility reports it.
struct MenuBarItem {
    let bundleID: String
    let x: CGFloat
    /// The Accessibility identifier, for example `com.apple.menuextra.wifi`.
    let identifier: String?

    /// The Apple system item, for example Wi-Fi. Nil for an app item.
    var systemItem: MenuBarSystemItem? {
        identifier.flatMap(MenuBarSystemItem.init(menuExtraIdentifier:))
    }
}

/// The Apple system items that the macOS 27 allow-list controls one by one.
///
/// The raw values are the values of `MBSystemItemIdentifier` in the private framework
/// `MenuBarClientCore`. The values and the identifiers come from BarClearer
/// (github.com/Longwind1984/BarClearer, MIT license). The values are not verified
/// on macOS 27 by DozerX.
enum MenuBarSystemItem: Int, CaseIterable {
    case battery = 0
    case bluetooth = 1
    case clock = 2
    case displays = 3
    case keyboard = 4
    case volume = 5
    case wifi = 6
    case screenMirroring = 7
    case controlCenter = 8

    /// These items always stay visible, so that the user can always use them.
    static let alwaysVisible: Set<MenuBarSystemItem> = [.clock, .controlCenter]

    init?(menuExtraIdentifier raw: String) {
        switch raw.lowercased() {
        case "com.apple.menuextra.battery":
            self = .battery
        case "com.apple.menuextra.bluetooth":
            self = .bluetooth
        case "com.apple.menuextra.clock":
            self = .clock
        case "com.apple.menuextra.display", "com.apple.menuextra.displays":
            self = .displays
        case "com.apple.menuextra.keyboardbrightness", "com.apple.menuextra.keyboard":
            self = .keyboard
        case "com.apple.menuextra.sound", "com.apple.menuextra.volume":
            self = .volume
        case "com.apple.menuextra.wifi", "com.apple.menuextra.airport":
            self = .wifi
        case "com.apple.menuextra.airplay", "com.apple.menuextra.screenmirroring":
            self = .screenMirroring
        case "com.apple.menuextra.controlcenter", "com.apple.menuextra.bento", "com.apple.menuextra.bentobox":
            self = .controlCenter
        default:
            return nil
        }
    }
}

/// Reads the menu bar items and their positions with Accessibility.
///
/// On macOS 27 the app cannot read the screen position of status items from their
/// windows. Accessibility is the only way to find which item belongs to which app,
/// and where it is.
enum MenuBarItemScanner {
    /// An app that does not answer must not stop the scan.
    private static let messagingTimeout: Float = 0.4

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt for the Accessibility permission.
    static func requestTrust() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Returns the status items of the other apps, from left to right.
    ///
    /// The scan skips this app. An Accessibility request to this app from its own main
    /// thread waits until the timeout. Dozer always allows its own items, so it does not
    /// need them in the scan.
    static func scan() -> [MenuBarItem] {
        let ownProcessID = ProcessInfo.processInfo.processIdentifier
        var items: [MenuBarItem] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy != .prohibited,
                app.processIdentifier != ownProcessID,
                let bundleID = app.bundleIdentifier
            else {
                continue
            }
            for element in extrasMenuBarItems(of: app.processIdentifier) {
                if let x = position(of: element) {
                    items.append(MenuBarItem(bundleID: bundleID, x: x, identifier: identifier(of: element)))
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

    private static func identifier(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXIdentifierAttribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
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
