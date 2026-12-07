/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// The hiding logic follows lylehust/Dozer 5.1.2 (MPL-2.0):
// - macOS 26 and earlier: the left dot becomes 10,000 pt wide and pushes the icons
//   to its left off the screen.
// - macOS 27 and later: the MenuBarAgent allow-list hides the icons to the left of the
//   left dot. This needs the Accessibility permission and the app in /Applications.

import Cocoa
import Defaults

@MainActor
public final class DozerIcons {
    static let shared = DozerIcons()
    private var dozerIcons: [HelperstatusIcon] = []
    private var timerToCheckUserInteraction: Timer?
    private var timerToHideDozerIcons: Timer?
    private var previousApp: NSRunningApplication?
    private var shortcutObservation: Task<Void, Never>?

    /// True while a macOS 27 menu bar restriction hides items.
    private var isRestricted = false
    private var hasWarnedAboutAccessibility = false
    private var hasWarnedAboutLocation = false

    private static var isMacOS27OrLater: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)
        )
    }

    private init() {
        Log.icons.info("""
            start: macOS \(ProcessInfo.processInfo.operatingSystemVersionString, privacy: .public), \
            app=\(Bundle.main.bundlePath, privacy: .public)
            """)

        dozerIcons.append(NormalStatusIcon())

        if !hideBothDozerIcons || !Defaults[.isShortcutSet] {
            dozerIcons.append(NormalStatusIcon())
        }

        if enableRemoveDozerIcon {
            dozerIcons.append(RemoveStatusIcon())
        }

        if hideStatusBarIconsAfterDelay {
            startTimer()
        }

        // Defaults 4 called the observer one time at once (`.initial`). Do the same here.
        triggerHideBothDozerIcons()
        shortcutObservation = Task { [weak self] in
            for await _ in Defaults.updates(.isShortcutSet, initial: false) {
                self?.triggerHideBothDozerIcons()
            }
        }
    }

    private func startUserInteractionTimer() {
        // Stop the old timer first. The run loop keeps a scheduled timer, so a timer
        // that is only replaced continues to run.
        stopUserInteractionTimer()

        guard Defaults[.hideAfterDelayEnabled] else {
            return
        }

        timerToCheckUserInteraction = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else {
                    return
                }
                if self.isUserInteractingWithStatusBar() {
                    self.resetTimer()
                }
            }
        }
    }

    private func stopUserInteractionTimer() {
        timerToCheckUserInteraction?.invalidate()
        timerToCheckUserInteraction = nil
    }

    // MARK: Observe changes to settings
    public var hideStatusBarIconsAtLaunch: Bool = Defaults[.hideAtLaunchEnabled] {
        didSet {
            Defaults[.hideAtLaunchEnabled] = self.hideStatusBarIconsAtLaunch
        }
    }

    public var hideStatusBarIconsAfterDelay: Bool = Defaults[.hideAfterDelayEnabled] {
        didSet {
            Defaults[.hideAfterDelayEnabled] = self.hideStatusBarIconsAfterDelay
            if hideStatusBarIconsAfterDelay {
                startTimer()
            } else {
                stopTimer()
            }
        }
    }

    public var hideBothDozerIcons: Bool = Defaults[.noIconMode] {
        didSet {
            Defaults[.noIconMode] = self.hideBothDozerIcons
            triggerHideBothDozerIcons()
        }
    }

    public func triggerHideBothDozerIcons() {
        let normalStatusIconsCount = dozerIcons.filter { $0.type == .normal }.count
        if hideBothDozerIcons && Defaults[.isShortcutSet] {
            if normalStatusIconsCount == 2 {
                // Remove by identity, not by screen position.
                if let rightDozerIcon = get(dozerIcon: .normalRight) {
                    dozerIcons.removeAll { $0 === rightDozerIcon }
                }
            }
        } else if !hideBothDozerIcons && Defaults[.isShortcutSet] || !Defaults[.isShortcutSet] {
            if normalStatusIconsCount == 1 {
                show()
                dozerIcons.append(NormalStatusIcon())
            }
        }
        show()
    }

    public var enableRemoveDozerIcon: Bool = Defaults[.removeDozerIconEnabled] {
        didSet {
            Defaults[.removeDozerIconEnabled] = self.enableRemoveDozerIcon
            if enableRemoveDozerIcon {
                dozerIcons.append(RemoveStatusIcon())
            } else {
                dozerIcons.removeAll { $0.type == .remove }
            }
            showAll()
        }
    }

    public var enableIconAndMenu: Bool = Defaults[.showIconAndMenuEnabled] {
        didSet {
            Defaults[.showIconAndMenuEnabled] = self.enableIconAndMenu
            if self.enableIconAndMenu == false {
                _ = DozerIcons.toggleDockIcon(showIcon: false)
                appDelegate.settingsWindowController.show(pane: .general)
            }
        }
    }

    public var iconFontSize: Int = Defaults[.iconSize] {
        didSet {
            Defaults[.iconSize] = self.iconFontSize
            for icon in dozerIcons {
                icon.setSize()
            }
        }
    }

    public var buttonPadding: CGFloat = Defaults[.buttonPadding] {
        didSet {
            Defaults[.buttonPadding] = self.buttonPadding
            for icon in dozerIcons {
                icon.setSize()
            }
        }
    }

    // MARK: Public methods
    public func hide() {
        // macOS 27 only: the allow-list hides the items there.
        // Older macOS versions use the length method.
        if Self.isMacOS27OrLater, hideUsingMenuBarRestriction() {
            didHideStatusBarIcons()
            hideIconAndMenu()
            return
        }
        perform(action: .hide, statusIcon: .remove)
        perform(action: .hide, statusIcon: .normalLeft)
        if Defaults[.noIconMode] && Defaults[.isShortcutSet] {
            perform(action: .hide, statusIcon: .normalRight)
        }
        didHideStatusBarIcons()
        hideIconAndMenu()
    }

    public func hideAtLaunch() {
        guard hideStatusBarIconsAtLaunch else {
            return
        }
        // Wait a short time, so that the status items have a position in the menu bar.
        Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.hide()
            }
        }
    }

    public func show() {
        resetTimer()
        releaseMenuBarRestriction()
        perform(action: .hide, statusIcon: .remove)
        perform(action: .show, statusIcon: .normalLeft)
        if Defaults[.noIconMode] {
            perform(action: .show, statusIcon: .normalRight)
        }
        didShowStatusBarIcons()
        showIconAndMenu()
    }

    public func toggle() {
        // On macOS 27 the dots stay in the menu bar while the items are hidden.
        // So the state of the left dot does not show the state. Use `isRestricted`.
        if Self.isMacOS27OrLater, MenuBarRestriction.shared.isAvailable {
            if isRestricted {
                show()
            } else {
                hide()
            }
            return
        }
        if get(dozerIcon: .normalLeft)?.isShown == true {
            hide()
        } else {
            show()
        }
    }

    public func toggleRemove() {
        if get(dozerIcon: .remove)?.isShown == true {
            perform(action: .hide, statusIcon: .remove)
        } else {
            perform(action: .show, statusIcon: .remove)
        }
    }

    public func showIconAndMenu() {
        if let frontmostApp = NSWorkspace.shared.frontmostApplication,
            frontmostApp.bundleIdentifier != AppInfo.bundleIdentifier {
            previousApp = frontmostApp
        }
        if Defaults[.showIconAndMenuEnabled] {
            _ = DozerIcons.toggleDockIcon(showIcon: true)
            NSApp.activate()
        }
    }

    public func hideIconAndMenu() {
        if Defaults[.showIconAndMenuEnabled] {
            _ = DozerIcons.toggleDockIcon(showIcon: false)
            if NSWorkspace.shared.frontmostApplication?.bundleIdentifier == AppInfo.bundleIdentifier {
                previousApp?.activate(from: .current, options: [])
            }
        }
    }

    /// Force show all Dozer icons
    public func showAll() {
        releaseMenuBarRestriction()
        perform(action: .show, statusIcon: .remove)
        perform(action: .show, statusIcon: .normalLeft)
        perform(action: .show, statusIcon: .normalRight)
        didShowStatusBarIcons()
    }

    public func handleOptionClick() {
        showIconAndMenu()
        if get(dozerIcon: .normalLeft)?.isShown == true {
            perform(action: .toggle, statusIcon: .remove)
        } else {
            perform(action: .show, statusIcon: .normalLeft)
            perform(action: .show, statusIcon: .remove)
        }
        stopUserInteractionTimer()
        startUserInteractionTimer()
        resetTimer()
    }

    // MARK: Show/hide lifecycle
    private func didShowStatusBarIcons() {
        startUserInteractionTimer()
    }

    private func didHideStatusBarIcons() {
        stopTimer()
        stopUserInteractionTimer()
    }

    private func willHideStatusBarIcons() {
        guard Defaults[.hideAfterDelayEnabled] else {
            return
        }

        // don't hide on user interaction with menu bar
        guard !isUserInteractingWithStatusBar() else {
            resetTimer()
            return
        }

        hide()
    }

    // MARK: timerToHideDozerIcons methods
    private func startTimer() {
        stopTimer()

        guard Defaults[.hideAfterDelayEnabled] else {
            return
        }

        timerToHideDozerIcons = Timer.scheduledTimer(withTimeInterval: Defaults[.hideAfterDelay], repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.willHideStatusBarIcons()
            }
        }
    }

    private func stopTimer() {
        timerToHideDozerIcons?.invalidate()
        timerToHideDozerIcons = nil
    }

    func resetTimer() {
        stopTimer()
        startTimer()
    }

    // MARK: macOS 27 menu bar restriction

    /// Hides all items to the left of the left dot with the macOS 27 allow-list.
    ///
    /// Returns false if this Mac cannot do it. The caller then uses the length method.
    private func hideUsingMenuBarRestriction() -> Bool {
        let restriction = MenuBarRestriction.shared
        guard restriction.isAvailable else {
            return false
        }

        // MenuBarAgent uses the allow-list only for apps in /Applications.
        // For an app in another folder, it shows all items.
        let inApplications = Bundle.main.bundlePath.hasPrefix("/Applications/")
        let trusted = MenuBarItemScanner.isTrusted
        let leftX = get(dozerIcon: .normalLeft)?.xPositionOnScreen
        Log.icons.info("""
            macOS 27 hide: inApplications=\(inApplications, privacy: .public) \
            trusted=\(trusted, privacy: .public) leftDotX=\(leftX.map { Int($0) } ?? -1, privacy: .public)
            """)

        guard inApplications else {
            warnMustRunFromApplications()
            return false
        }

        guard trusted else {
            MenuBarItemScanner.requestTrust()
            warnAccessibilityRequired()
            return false
        }

        guard let leftSeparatorX = leftX else {
            return false
        }

        let items = MenuBarItemScanner.scan()
        guard !items.isEmpty else {
            Log.icons.error("macOS 27 hide: the scan found no menu bar items")
            return false
        }

        // Everything at or to the right of the left dot stays visible. The allow-list
        // works per app, so an app with items on both sides keeps all its items.
        // Apple system items (Wi-Fi, Bluetooth, battery and more) have their own list.
        // They hide when they are to the left of the dot. The clock and Control Center
        // always stay visible.
        let appItems = items.filter { $0.systemItem == nil }
        var allowed = Set(appItems.filter { $0.x >= leftSeparatorX }.map(\.bundleID))
        allowed.insert(AppInfo.bundleIdentifier)
        let hiddenSystemItems = Set(items.filter { $0.x < leftSeparatorX }.compactMap(\.systemItem))
            .subtracting(MenuBarSystemItem.alwaysVisible)
        let systemItemPositions = items.compactMap { item in
            item.systemItem.map { "\($0)@\(Int(item.x))" }
        }
        Log.icons.info("""
            macOS 27 hide: \(items.count) items, \
            hidden=\(items.filter { $0.x < leftSeparatorX }.count), \
            allowed=\(allowed.sorted().joined(separator: ","), privacy: .public), \
            systemItems=\(systemItemPositions.joined(separator: ","), privacy: .public), \
            hiddenSystemItems=\(hiddenSystemItems.map { "\($0)" }.sorted().joined(separator: ","), privacy: .public)
            """)

        isRestricted = true
        restriction.restrict(
            visibleBundleIDs: Array(allowed),
            hiddenSystemItems: hiddenSystemItems
        ) { [weak self] succeeded in
            guard let self, !succeeded else {
                return
            }
            self.isRestricted = false
            for icon in self.dozerIcons {
                icon.setVisible(true)
            }
        }

        // One dot is enough while the items are hidden. Keep one dot in the menu bar,
        // so that the user can click it.
        // Only macOS 27 uses `isVisible`. On older macOS, it takes the item out of the
        // menu bar layout, and the length method then cannot push the other icons.
        get(dozerIcon: .normalLeft)?.setVisible(false)
        if Defaults[.noIconMode] && Defaults[.isShortcutSet] {
            get(dozerIcon: .normalRight)?.setVisible(false)
        }
        return true
    }

    private func releaseMenuBarRestriction() {
        guard isRestricted else {
            return
        }
        MenuBarRestriction.shared.release()
        isRestricted = false
        Log.icons.info("macOS 27 show")
        // Use all dots, not `get(dozerIcon:)`. A hidden status item has no window,
        // so the position lookup cannot find it.
        for icon in dozerIcons {
            icon.setVisible(true)
        }
    }

    private func warnAccessibilityRequired() {
        guard !hasWarnedAboutAccessibility else {
            return
        }
        hasWarnedAboutAccessibility = true
        presentWarning(
            title: "DozerX needs Accessibility access",
            message: """
                macOS 27 hides menu bar items through Accessibility. \
                Give DozerX access in System Settings > Privacy & Security > Accessibility. \
                Then click a DozerX dot again.
                """,
            settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        )
    }

    private func warnMustRunFromApplications() {
        guard !hasWarnedAboutLocation else {
            return
        }
        hasWarnedAboutLocation = true
        presentWarning(
            title: "Move DozerX to Applications",
            message: """
                macOS 27 lets only an app in the Applications folder hide menu bar items. \
                Move DozerX there and open it again.
                """,
            settingsURL: nil
        )
    }

    private func presentWarning(title: String, message: String, settingsURL: String?) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        if let settingsURL, let url = URL(string: settingsURL) {
            alert.addButton(withTitle: "Open Settings")
            alert.addButton(withTitle: "Later")
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(url)
            }
        } else {
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    // MARK: Private methods
    /// Will fail silently if statusIcon does not exist
    private func perform(action: StatusIconAction, statusIcon: DozerIcon) {
        if statusIcon == .remove {
            guard Defaults[.removeDozerIconEnabled] else {
                return
            }
        }
        guard let theStatusIcon = get(dozerIcon: statusIcon) else {
            return
        }
        switch action {
        case .show:
            theStatusIcon.show()
        case .hide:
            theStatusIcon.hide()
        case .toggle:
            theStatusIcon.toggle()
        }
    }

    /// The normal dots with a known screen position.
    ///
    /// `xPositionOnScreen` is nil when a status item has no window. This occurs while a
    /// dot is hidden or while the display changes.
    private var positionedNormalIcons: [HelperstatusIcon] {
        dozerIcons.filter { $0.type == .normal && $0.xPositionOnScreen != nil }
    }

    /// Returns the requested dot, or nil when it is not in the menu bar now.
    private func get(dozerIcon: DozerIcon) -> HelperstatusIcon? {
        switch dozerIcon {
        case .remove:
            return dozerIcons.first { $0.type == .remove }
        case .normalLeft:
            return positionedNormalIcons.min { ($0.xPositionOnScreen ?? 0) < ($1.xPositionOnScreen ?? 0) }
        case .normalRight:
            return positionedNormalIcons.max { ($0.xPositionOnScreen ?? 0) < ($1.xPositionOnScreen ?? 0) }
        }
    }

    /// hide and show dock icon and thus its menu bar: to free up space to show more menu bar icons
    public class func toggleDockIcon(showIcon state: Bool) -> Bool {
        if state {
            return NSApp.setActivationPolicy(.regular)
        } else {
            return NSApp.setActivationPolicy(.accessory)
        }
    }

    /// Determines if the user is interacting with the menu bar based on level, owner and y-coordinate
    ///
    /// - Returns: Returns whether the user is interacting with the menu bar or not
    private func isUserInteractingWithStatusBar() -> Bool {
        guard let windowInfoList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let windows = windowInfoList.compactMap(Window.init)

        // Ignore the windows of this app. If the settings window is close to the menu bar, it does not stop auto hide.
        let ownProcessID = Int(ProcessInfo.processInfo.processIdentifier)
        let statusBarAppsWindowInfo = windows.filter { $0.isStatusIcon && $0.ownerProcessID != ownProcessID }

        for window in windows where !window.isStatusIcon {
            for statusBarApp in statusBarAppsWindowInfo {
                guard statusBarApp.owner == window.owner else { continue }
                // A menu opens just below its status icon.
                let menuTop = statusBarApp.y + statusBarApp.height
                guard (menuTop...menuTop + 15).contains(window.y) else { continue }

                return true
            }
        }

        return false
    }

    /// Wrapper class for CGWindowList
    private struct Window {
        /// `kCGStatusWindowLevel`: the window level of menu bar status items.
        private static let statusWindowLevel = Int(CGWindowLevelForKey(.statusWindow))
        /// Status items are 22 pt high on a standard menu bar and taller on a menu bar with a notch.
        private static let statusIconHeights = 22...44

        let x: Int
        let y: Int
        let width: Int
        let height: Int
        let level: Int
        let owner: String
        let ownerProcessID: Int

        init?(_ windowInfo: [String: Any]) {
            guard
                let level = windowInfo[kCGWindowLayer as String] as? Int,
                let owner = windowInfo[kCGWindowOwnerName as String] as? String,
                let ownerProcessID = windowInfo[kCGWindowOwnerPID as String] as? Int,
                let boundsInfo = windowInfo[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsInfo)
            else {
                return nil
            }

            self.level = level
            self.owner = owner
            self.ownerProcessID = ownerProcessID
            x = Int(bounds.origin.x)
            y = Int(bounds.origin.y)
            width = Int(bounds.width)
            height = Int(bounds.height)
        }

        var isStatusIcon: Bool {
            level == Self.statusWindowLevel && Self.statusIconHeights.contains(height)
        }
    }
}
