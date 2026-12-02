/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Defaults

/// The optional "remove" dot. It stretches itself to hide the icons to its left.
class RemoveStatusIcon: HelperstatusIcon {
    static let autosaveName = "DozerX-Remove"
    /// False on macOS 27. There the allow-list hides the icons, and a very wide item
    /// is taken out of the menu bar. So the dot keeps its normal size.
    static var stretchesToHide = true

    init() {
        super.init(autosaveName: Self.autosaveName)
        type = .remove
        // macOS 26 does not resize an item while the user presses it.
        // This dot resizes itself, so it acts on mouse-up.
        statusIcon.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    override func statusIconClicked(_: AnyObject?) {
        guard let currentEvent = NSApp.currentEvent else {
            return
        }

        switch currentEvent.type {
        case .leftMouseDown, .leftMouseUp:
            DozerIcons.shared.toggleRemove()
        case .rightMouseDown, .rightMouseUp:
            appDelegate.settingsWindowController.show(pane: .general)
        default:
            break
        }
    }

    /// When stretched, the dot has no image. The image is off the screen then, and
    /// macOS 26 can drop a stretched item that has an image from the layout.
    override func applyState() {
        if isShown || !Self.stretchesToHide {
            setIcon()
            statusIcon.length = StatusIconLength.show
        } else {
            statusIcon.button?.image = nil
            statusIcon.length = StatusIconLength.expanded
        }
    }

    override func setIcon() {
        guard let statusIconButton = statusIcon.button else {
            fatalError("helper status item button failed")
        }
        let image = Icons().removeStatusIcon
        image.isTemplate = true
        statusIconButton.image = image
    }
}
