/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa

/// An invisible status item that hides the icons to the left of the left Dozer dot.
///
/// To hide, Dozer puts the wall directly to the left of the left dot and makes it
/// very wide. This pushes all the icons to its left off the screen. To show, Dozer
/// removes the wall from the menu bar. A wall with length 0 still takes about 16 pt,
/// so Dozer does not shrink it.
///
/// macOS forgets the position of a removed item. So before each hide, Dozer writes
/// the wall position into the preference that macOS uses to place the item.
@MainActor
final class WallStatusItem {
    private static let autosaveName = "DozerX-Wall"

    private let item: NSStatusItem
    private(set) var isHidingIcons = false

    init() {
        item = NSStatusBar.system.statusItem(withLength: StatusIconLength.expanded)
        // Not in the menu bar until the first hide.
        item.isVisible = false
        item.autosaveName = Self.autosaveName
        item.behavior = []
        item.button?.image = nil
        item.button?.setAccessibilityElement(false)
    }

    func hideIcons(leftOf dot: HelperstatusIcon) {
        if let position = Self.position(leftOf: dot.statusIcon) {
            UserDefaults.standard.set(position, forKey: Self.positionKey(Self.autosaveName))
        }
        item.length = StatusIconLength.expanded
        item.isVisible = true
        isHidingIcons = true
    }

    func showIcons() {
        item.isVisible = false
        isHidingIcons = false
    }

    /// macOS saves the position of each status item under this key.
    /// The value is the distance from the right end of the menu bar,
    /// so a larger value is further to the left.
    private static func positionKey(_ name: String) -> String {
        "NSStatusItem Preferred Position \(name)"
    }

    /// The position directly to the left of `dotItem`.
    /// Use the saved position of the dot if it exists. Else, calculate it from the
    /// frame of the dot. A calculated value can be a few points wrong, so the margin
    /// is larger. The margin is still much smaller than the width of an icon.
    private static func position(leftOf dotItem: NSStatusItem) -> Double? {
        if let name = dotItem.autosaveName, !name.isEmpty,
            let saved = UserDefaults.standard.object(forKey: positionKey(name)) as? NSNumber {
            return saved.doubleValue + 1
        }
        if let window = dotItem.button?.window, window.isVisible, let screen = window.screen {
            return Double(screen.frame.maxX - window.frame.maxX) + 6
        }
        return nil
    }
}
