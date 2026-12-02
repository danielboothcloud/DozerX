/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa

/// Hides the icons to the left of a Dozer dot on macOS 27 and later.
///
/// Requirements on macOS 27:
/// - Accessibility permission, to read the positions of the menu bar items.
/// - The app is in `/Applications`. MenuBarAgent ignores the allow-list of apps in other folders.
///
/// The allow-list works per app. If an app has items on both sides of a dot, all its items stay visible.
@MainActor
final class MenuBar27Hider {
    /// Returns a hider on macOS 27 and later.
    /// It does not load the private framework. `hideItems` loads it at the first hide.
    static func makeIfSupported() -> MenuBar27Hider? {
        let macOS27 = OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)
        guard ProcessInfo.processInfo.isOperatingSystemAtLeast(macOS27) else {
            return nil
        }
        return MenuBar27Hider()
    }

    /// The last scan made while no restriction was active. A scan during a
    /// restriction does not find the hidden items, so Dozer uses this scan then.
    private var lastFullScan: [MenuBarItem] = []
    private var isRestricted = false
    /// True after `hideItems`, false after `showAllItems`.
    private var wantsRestriction = false
    /// Each request gets a new number. A scan result for an old request is ignored.
    private var requestNumber = 0
    private var hasWarnedAboutApplicationsFolder = false
    private var hasWarnedAboutAccessibility = false

    private init() {}

    /// Hides all items to the left of `boundary`.
    ///
    /// - Parameters:
    ///   - boundary: The dot. Items to its left hide.
    ///   - dots: All Dozer dots that are now in the menu bar.
    func hideItems(leftOf boundary: HelperstatusIcon, dots: [HelperstatusIcon]) {
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else {
            Log.icons.error("macOS 27: the app is not in /Applications")
            warnMustRunFromApplications()
            return
        }
        guard MenuBarItemScanner.isTrusted else {
            Log.icons.error("macOS 27: no Accessibility permission")
            MenuBarItemScanner.requestTrust()
            warnAccessibilityRequired()
            return
        }

        wantsRestriction = true
        requestNumber += 1
        let request = requestNumber
        let useCache = isRestricted && !lastFullScan.isEmpty
        let cachedScan = lastFullScan

        Task { [weak self] in
            guard let restriction = await MenuBarRestriction.load() else {
                Log.icons.error("macOS 27: MenuBarClientCore is not available, icons cannot hide")
                return
            }
            let items = useCache ? cachedScan : await Task.detached { MenuBarItemScanner.scan() }.value
            guard let self, request == self.requestNumber else {
                return
            }
            if !useCache {
                self.lastFullScan = items
            }
            self.restrict(items: items, leftOf: boundary, dots: dots, restriction: restriction)
        }
    }

    /// Shows all items again.
    func showAllItems() {
        wantsRestriction = false
        requestNumber += 1
        MenuBarRestriction.loaded?.release()
        isRestricted = false
        Log.icons.info("macOS 27: show all items")
    }

    private func restrict(
        items: [MenuBarItem],
        leftOf boundary: HelperstatusIcon,
        dots: [HelperstatusIcon],
        restriction: MenuBarRestriction
    ) {
        guard let boundaryX = Self.position(of: boundary, dots: dots, items: items) else {
            Log.icons.error("macOS 27: the position of the dot is not known, \(items.count) items")
            return
        }

        // The items at or to the right of the dot stay visible.
        var allowed = Set(items.filter { $0.x >= boundaryX - 1 }.map(\.bundleID))
        allowed.insert(AppInfo.bundleIdentifier)
        let hiddenCount = items.filter { $0.x < boundaryX - 1 }.count
        Log.icons.info("""
            macOS 27: hide \(hiddenCount) items left of x=\(Int(boundaryX)), \
            allowed=\(allowed.sorted().joined(separator: ","), privacy: .public)
            """)

        restriction.restrict(visibleBundleIDs: Array(allowed)) { [weak self] succeeded in
            guard let self, succeeded else {
                return
            }
            if self.wantsRestriction {
                self.isRestricted = true
            } else {
                // The user clicked "show" before macOS finished. Show all items again.
                restriction.release()
            }
        }
    }

    /// Finds the screen position of a Dozer dot in the scan.
    ///
    /// The scan does not tell which Dozer item is which dot. The saved positions give
    /// the order of the dots: a larger value is further to the left. So the order of
    /// the dots from left to right is the same as the order of the Dozer items in the scan.
    private static func position(
        of boundary: HelperstatusIcon, dots: [HelperstatusIcon], items: [MenuBarItem]
    ) -> CGFloat? {
        let ownProcessID = ProcessInfo.processInfo.processIdentifier
        let ownItems = items.filter { $0.processID == ownProcessID }.map(\.x).sorted()
        let dotsLeftToRight = dots.sorted { ($0.savedPosition ?? 0) > ($1.savedPosition ?? 0) }
        Log.icons.info("""
            macOS 27: own items x=\(ownItems.map { String(Int($0)) }.joined(separator: ","), privacy: .public) \
            dots=\(dotsLeftToRight.map(\.autosaveName).joined(separator: ","), privacy: .public)
            """)

        guard let index = dotsLeftToRight.firstIndex(where: { $0 === boundary }) else {
            return nil
        }
        if ownItems.count == dotsLeftToRight.count {
            return ownItems[index]
        }
        // A dot can be missing from the scan, for example a hidden dot in "no icon" mode.
        // Dozer puts the boundary dot on the left of the other dots, so use the leftmost item.
        if index == 0, let leftmost = ownItems.first {
            return leftmost
        }
        return nil
    }

    private func warnMustRunFromApplications() {
        guard !hasWarnedAboutApplicationsFolder else {
            return
        }
        hasWarnedAboutApplicationsFolder = true
        showAlert(
            title: "Move DozerX to the Applications folder",
            message: "On macOS 27, DozerX can hide menu bar icons only when it is in /Applications."
        )
    }

    private func warnAccessibilityRequired() {
        guard !hasWarnedAboutAccessibility else {
            return
        }
        hasWarnedAboutAccessibility = true
        showAlert(
            title: "DozerX needs Accessibility permission",
            message: """
                On macOS 27, DozerX reads the positions of the menu bar icons with Accessibility. \
                Turn on DozerX in System Settings > Privacy & Security > Accessibility. \
                Then click a Dozer dot again.
                """
        )
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
