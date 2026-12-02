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
    static let autosaveName = "DozerX-Wall"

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
        // Directly to the left of the dot. The next item to the left is at least
        // one icon width away, so 1 is enough.
        let dotPosition = dot.savedPosition
        let position = (dotPosition ?? 10) + 1
        StatusItemPosition.set(position, for: Self.autosaveName)
        Log.icons.info("""
            hide: dot=\(dot.autosaveName, privacy: .public) \
            savedDot=\(dotPosition ?? -1, privacy: .public) \
            wallPosition=\(position, privacy: .public)
            """)
        item.length = StatusIconLength.expanded
        item.isVisible = true
        isHidingIcons = true
    }

    func showIcons() {
        item.isVisible = false
        isHidingIcons = false
        Log.icons.info("show")
    }
}
