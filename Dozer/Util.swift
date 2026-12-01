/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Defaults

extension NSButton {
    var isChecked: Bool {
        get {
            state == .on
        }
        set {
            state = newValue ? .on : .off
        }
    }
}

struct Icons {
    var helperstatusIcon: NSImage {
        let size = Defaults[.iconSize]
        return create(size, size)
    }

    var removeStatusIcon: NSImage {
        let size = Defaults[.iconSize] / 2
        return create(size, size)
    }

    /// Each status icon gets its own image copy, because each icon sets its own size.
    private func create(_ width: Int, _ height: Int) -> NSImage {
        guard let image = NSImage(resource: .helperStatusItemIcon).copy() as? NSImage else {
            fatalError("get image failed")
        }
        image.size = NSSize(width: width, height: height)
        return image
    }
}
