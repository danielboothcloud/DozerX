/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Defaults

enum StatusIconLength {
    static var show: CGFloat {
        Defaults[.buttonPadding]
    }
    /// Pushes every status item to the left of this item off the screen.
    static let expanded: CGFloat = 10_000
}

/// A Dozer dot in the menu bar.
///
/// On macOS 26 a normal dot never stretches. macOS 26 does not draw a stretched item
/// that has an image, and the dot then disappears without pushing other icons.
/// `WallStatusItem` does the stretching for the normal dots.
@MainActor
class HelperstatusIcon {
    var type: StatusIconType

    let statusIcon: NSStatusItem = NSStatusBar.system.statusItem(withLength: StatusIconLength.show)

    private(set) var isShown = true

    /// - Parameter autosaveName: A fixed name. macOS saves the position of the item
    ///   under this name. Without a fixed name, macOS uses a name from the creation order,
    ///   and the saved positions change when the order changes.
    init(autosaveName: String) {
        type = .normal
        statusIcon.autosaveName = autosaveName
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
        isShown = true
        applyState()
    }

    func hide() {
        isShown = false
        applyState()
    }

    func toggle() {
        if isShown {
            hide()
        } else {
            show()
        }
    }

    /// Sets the image and the length for the current state.
    /// A hidden normal dot ("no icon" mode) has no image and no length.
    func applyState() {
        if isShown {
            setIcon()
            statusIcon.length = StatusIconLength.show
        } else {
            statusIcon.button?.image = nil
            statusIcon.length = 0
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

    /// Applies a new icon size or button padding.
    func setSize() {
        applyState()
    }

    @objc
    func statusIconClicked(_ sender: AnyObject?) {}

    var autosaveName: String {
        statusIcon.autosaveName ?? ""
    }

    var xPositionOnScreen: CGFloat {
        guard let dozerIconFrame = statusIcon.button?.window?.frame else {
            return 0
        }
        let dozerIconXPosition = dozerIconFrame.origin.x
        return dozerIconXPosition
    }
}
