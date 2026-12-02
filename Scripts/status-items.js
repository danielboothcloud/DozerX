// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

// Debug helper. It lists the menu bar items on the screen with their real
// positions, from left to right. It needs no permissions and no Xcode.
//
// Run:  osascript -l JavaScript Scripts/status-items.js
//
// On macOS 26, Control Center owns all status item windows. Use the width to find
// the Dozer items: a dot is about 25 pt wide, and the wall is about 5016 pt wide.
// The script also lists other windows at the top of the screen (y = 0), in case
// status items use a different window layer.
/* global ObjC, $ */
ObjC.import("CoreGraphics");

// osascript prints the value of the last expression in the script.
(function () {
    var statusLayer = 25; // kCGStatusWindowLevel
    var onScreenOnly = 1; // kCGWindowListOptionOnScreenOnly
    var nullWindowID = 0; // kCGNullWindowID
    var windows = ObjC.deepUnwrap(
        ObjC.castRefToObject($.CGWindowListCopyWindowInfo(onScreenOnly, nullWindowID))
    ) || [];

    var items = windows
        .filter(function (w) {
            var b = w.kCGWindowBounds || {};
            return w.kCGWindowLayer === statusLayer || (b.Y < 1 && b.Height > 0 && b.Height < 60);
        })
        .map(function (w) {
            var b = w.kCGWindowBounds;
            return {
                x: Math.round(b.X),
                y: Math.round(b.Y),
                w: Math.round(b.Width),
                h: Math.round(b.Height),
                layer: w.kCGWindowLayer,
                owner: w.kCGWindowOwnerName || "?"
            };
        })
        .sort(function (a, b) { return a.x - b.x; });

    var lines = items.map(function (i) {
        return "x: " + i.x + "  w: " + i.w + "  h: " + i.h + "  y: " + i.y +
            "  layer: " + i.layer + "  " + i.owner;
    });
    lines.push(items.length + " items");
    return lines.join("\n");
})();
