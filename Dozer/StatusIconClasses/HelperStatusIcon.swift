/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// The hiding logic follows lylehust/Dozer 5.1.2 (MPL-2.0).

import Cocoa
import Defaults

private enum StatusIconLength {
    static var show: CGFloat {
        Defaults[.buttonPadding]
    }
    static let hide: CGFloat = 10_000
}

@MainActor
class HelperstatusIcon {
    var type: StatusIconType

    let statusIcon: NSStatusItem = NSStatusBar.system.statusItem(withLength: StatusIconLength.show)

    init() {
        type = .normal
        statusIcon.length = StatusIconLength.show

        guard let statusIconButton = statusIcon.button else {
            fatalError("helper status item button failed")
        }

        // Replaces the deprecated `NSStatusItem.highlightMode = false`.
        (statusIconButton.cell as? NSButtonCell)?.highlightsBy = []
        statusIconButton.target = self
        statusIconButton.action = #selector(statusIconClicked(_:))
        setIcon()
        statusIconButton.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    func show() {
        statusIcon.length = StatusIconLength.show
    }

    func hide() {
        statusIcon.length = StatusIconLength.hide
    }

    /// Shows or hides the item. The length does not change.
    ///
    /// On macOS 27, a very wide item does not move off the screen.
    /// So `isVisible` removes the item there.
    /// Use this only on macOS 27. On older macOS, `isVisible = false` takes the item out of
    /// the menu bar layout, and the wide item then cannot push the other icons.
    func setVisible(_ visible: Bool) {
        statusIcon.isVisible = visible
    }

    func toggle() {
        if isShown {
            hide()
        } else {
            show()
        }
    }

    func setIcon() {
        guard let statusIconButton = statusIcon.button else {
            fatalError("helper status item button failed")
        }
        let image = Icons().helperstatusIcon
        image.isTemplate = true
        statusIconButton.image = image
    }

    func setSize() {
        if statusIcon.length != StatusIconLength.hide {
            statusIcon.length = StatusIconLength.show
        }
        guard let statusIconButton = statusIcon.button else {
            fatalError("helper status item button failed")
        }
        let image = statusIconButton.image
        var size = DozerIcons.shared.iconFontSize
        if self.type == .remove {
            size /= 2
        }
        image?.size = NSSize(width: size, height: size)
        statusIconButton.image = image
    }

    @objc
    func statusIconClicked(_ sender: AnyObject?) {}

    var isShown: Bool {
        statusIcon.length == StatusIconLength.show
    }

    var isHidden: Bool {
        statusIcon.length == StatusIconLength.hide
    }

    /// The horizontal position of the item, or `nil` when the item has no window.
    ///
    /// Do not return 0 for a missing window. 0 is the left edge of the main display,
    /// so the left and right dots can then be mixed up.
    var xPositionOnScreen: CGFloat? {
        guard let dozerIconFrame = statusIcon.button?.window?.frame else {
            return nil
        }
        return dozerIconFrame.origin.x
    }
}
