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

/// The positions that macOS saves for status items.
///
/// On macOS 26 the app cannot read the real screen position of its own status items:
/// their window frames start at x = 0. So Dozer uses the saved positions.
/// macOS saves a position under `NSStatusItem Preferred Position <autosave name>`.
/// The value is the distance from the right end of the menu bar,
/// so a larger value is further to the left. macOS updates the value when
/// the user moves the item with Command-drag.
@MainActor
enum StatusItemPosition {
    static func key(_ name: String) -> String {
        "NSStatusItem Preferred Position \(name)"
    }

    static func saved(_ name: String) -> Double? {
        guard !name.isEmpty else {
            return nil
        }
        return (UserDefaults.standard.object(forKey: key(name)) as? NSNumber)?.doubleValue
    }

    static func set(_ position: Double, for name: String) {
        UserDefaults.standard.set(position, forKey: key(name))
    }

    /// Writes a start position if macOS has no saved position for the item.
    /// Call this before you create the item.
    /// Without a start position, macOS puts a new item at the far left.
    /// On a full menu bar, it is then off the screen or behind the notch.
    static func setStartPosition(_ position: Double, for name: String) {
        if saved(name) == nil {
            set(position, for: name)
        }
    }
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

    /// Takes the dot out of the menu bar.
    func remove() {
        NSStatusBar.system.removeStatusItem(statusIcon)
    }

    var autosaveName: String {
        statusIcon.autosaveName ?? ""
    }

    /// The saved position of the dot. A larger value is further to the left.
    var savedPosition: Double? {
        StatusItemPosition.saved(autosaveName)
    }
}
