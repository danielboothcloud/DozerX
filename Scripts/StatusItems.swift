/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// Debug helper. It lists the menu bar items on the screen with their real
// positions, from left to right. It needs no permissions.
// Based on Scripts/statusitems.swift in pawiromitchel/Dozer (MPL-2.0).
//
// Run:  swift Scripts/StatusItems.swift
//
// On macOS 26, Control Center owns all status item windows. Use the width to find
// the Dozer items: a dot is about 25 pt wide, and the wall is about 5016 pt wide.
import AppKit
import CoreGraphics

let version = ProcessInfo.processInfo.operatingSystemVersionString
let screens = NSScreen.screens.map { "\(Int($0.frame.width))x\(Int($0.frame.height))" }
print("macOS \(version), screens: \(screens.joined(separator: ", "))")

let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let items = windows.compactMap { info -> (String, CGRect)? in
    guard (info[kCGWindowLayer as String] as? Int) == statusLevel,
        let dict = info[kCGWindowBounds as String] as? NSDictionary,
        let bounds = CGRect(dictionaryRepresentation: dict as CFDictionary)
    else {
        return nil
    }
    return (info[kCGWindowOwnerName as String] as? String ?? "?", bounds)
}

for (owner, bounds) in items.sorted(by: { $0.1.minX < $1.1.minX }) {
    let name = owner.padding(toLength: 26, withPad: " ", startingAt: 0)
    print(name, "x:", Int(bounds.minX), "w:", Int(bounds.width), "h:", Int(bounds.height))
}
print("\(items.count) items")
