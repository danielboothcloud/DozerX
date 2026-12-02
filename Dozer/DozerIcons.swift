/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Defaults

@MainActor
public final class DozerIcons {
    static let shared = DozerIcons()
    private var dozerIcons: [HelperstatusIcon] = []
    /// Hides the icons to the left of the left dot on macOS 26. See `WallStatusItem`.
    private let wall: WallStatusItem
    /// Hides the icons on macOS 27 and later. It is nil on macOS 26.
    private let menuBar27: MenuBar27Hider?
    /// True while the icons to the left of the left dot are hidden.
    private var isMainGroupHidden = false
    private var timerToCheckUserInteraction: Timer?
    private var timerToHideDozerIcons: Timer?
    private var previousApp: NSRunningApplication?
    private var shortcutObservation: Task<Void, Never>?

    private static let normalDotNames = ["DozerX-Dot-1", "DozerX-Dot-2"]

    /// Gives a normal dot a fixed name that no other dot uses now.
    private static func freeNormalDotName(in icons: [HelperstatusIcon]) -> String {
        let usedNames = Set(icons.map(\.autosaveName))
        return normalDotNames.first { !usedNames.contains($0) } ?? normalDotNames[0]
    }

    private init() {
        let hider27 = MenuBar27Hider.makeIfSupported()
        menuBar27 = hider27
        RemoveStatusIcon.stretchesToHide = hider27 == nil
        let method = hider27 == nil ? "wall" : "allow-list"
        Log.icons.info("""
            macOS \(ProcessInfo.processInfo.operatingSystemVersionString, privacy: .public), \
            method=\(method, privacy: .public), \
            app=\(Bundle.main.bundlePath, privacy: .public)
            """)

        // Start positions: both dots at the right end of the menu bar, Dot-1 to the right
        // of Dot-2. The remove dot is to the left of them. The user can move them with
        // Command-drag, and macOS then saves the new positions.
        StatusItemPosition.setStartPosition(0, for: Self.normalDotNames[0])
        StatusItemPosition.setStartPosition(10, for: Self.normalDotNames[1])
        StatusItemPosition.setStartPosition(20, for: RemoveStatusIcon.autosaveName)

        var icons: [HelperstatusIcon] = []
        icons.append(NormalStatusIcon(autosaveName: Self.freeNormalDotName(in: icons)))

        if !Defaults[.noIconMode] || !Defaults[.isShortcutSet] {
            icons.append(NormalStatusIcon(autosaveName: Self.freeNormalDotName(in: icons)))
        }

        if Defaults[.removeDozerIconEnabled] {
            icons.append(RemoveStatusIcon())
        }

        // Create the wall after the dots. Then macOS places the dots first.
        wall = WallStatusItem()
        dozerIcons = icons
        for icon in icons {
            Log.icons.info("dot \(icon.autosaveName, privacy: .public) saved=\(icon.savedPosition ?? -1, privacy: .public)")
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
        guard Defaults[.hideAfterDelayEnabled] else {
            stopUserInteractionTimer()
            return
        }
        timerToCheckUserInteraction?.invalidate()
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
                let rightDozerIcon = get(dozerIcon: .normalRight)
                rightDozerIcon.remove()
                dozerIcons.removeAll { $0 === rightDozerIcon }
            }
        } else if !hideBothDozerIcons && Defaults[.isShortcutSet] || !Defaults[.isShortcutSet] {
            if normalStatusIconsCount == 1 {
                show()
                dozerIcons.append(NormalStatusIcon(autosaveName: Self.freeNormalDotName(in: dozerIcons)))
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
                for icon in dozerIcons where icon.type == .remove {
                    icon.remove()
                }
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
        perform(action: .hide, statusIcon: .remove)
        isMainGroupHidden = true
        // Hide the icons before the dot can collapse ("no icon" mode).
        if menuBar27 != nil {
            updateMenuBar27()
        } else {
            wall.hideIcons(leftOf: get(dozerIcon: .normalLeft))
        }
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
        perform(action: .hide, statusIcon: .remove)
        perform(action: .show, statusIcon: .normalLeft)
        if Defaults[.noIconMode] {
            perform(action: .show, statusIcon: .normalRight)
        }
        isMainGroupHidden = false
        showMainGroup()
        didShowStatusBarIcons()
        showIconAndMenu()
    }

    public func toggle() {
        if isMainGroupHidden {
            show()
        } else {
            hide()
        }
    }

    public func toggleRemove() {
        if get(dozerIcon: .remove).isShown {
            perform(action: .hide, statusIcon: .remove)
        } else {
            perform(action: .show, statusIcon: .remove)
        }
        updateMenuBar27()
    }

    /// Shows the icons between the left dot and the remove dot.
    private func showMainGroup() {
        if menuBar27 != nil {
            updateMenuBar27()
        } else {
            wall.showIcons()
        }
    }

    /// macOS 27: applies the allow-list for the current state.
    /// - Main group hidden: hide the icons to the left of the left dot.
    /// - Remove dot "hidden": hide the icons to the left of the remove dot.
    /// - Else: show all icons.
    private func updateMenuBar27() {
        guard let menuBar27 else {
            return
        }
        let removeDot = dozerIcons.first { $0.type == .remove }
        if isMainGroupHidden {
            menuBar27.hideItems(leftOf: get(dozerIcon: .normalLeft), dots: dozerIcons)
        } else if Defaults[.removeDozerIconEnabled], let removeDot, !removeDot.isShown {
            menuBar27.hideItems(leftOf: removeDot, dots: dozerIcons)
        } else {
            menuBar27.showAllItems()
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
        perform(action: .show, statusIcon: .remove)
        perform(action: .show, statusIcon: .normalLeft)
        perform(action: .show, statusIcon: .normalRight)
        isMainGroupHidden = false
        showMainGroup()
        didShowStatusBarIcons()
    }

    public func handleOptionClick() {
        showIconAndMenu()
        if !isMainGroupHidden {
            perform(action: .toggle, statusIcon: .remove)
            updateMenuBar27()
        } else {
            perform(action: .show, statusIcon: .normalLeft)
            perform(action: .show, statusIcon: .remove)
            isMainGroupHidden = false
            showMainGroup()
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
        guard Defaults[.hideAfterDelayEnabled] else {
            stopTimer()
            return
        }
        timerToHideDozerIcons?.invalidate()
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

    // MARK: Private methods
    /// Will fail silently if statusIcon does not exist
    private func perform(action: StatusIconAction, statusIcon: DozerIcon) {
        if statusIcon == .remove {
            guard Defaults[.removeDozerIconEnabled] else {
                return
            }
        }
        let theStatusIcon: HelperstatusIcon = get(dozerIcon: statusIcon)
        switch action {
        case .show:
            theStatusIcon.show()
        case .hide:
            theStatusIcon.hide()
        case .toggle:
            theStatusIcon.toggle()
        }
    }

    /// Will crash if trying to get ´DozerIcon´ which does not exist in the menu bar
    private func get(dozerIcon: DozerIcon) -> HelperstatusIcon {
        // Sort by saved position: a larger value is further to the left.
        // On macOS 26 the window frames of status items are not real screen positions.
        let normalIconsRightToLeft = dozerIcons
            .filter { $0.type == .normal }
            .sorted { ($0.savedPosition ?? 0) < ($1.savedPosition ?? 0) }
        switch dozerIcon {
        case .remove:
            guard let removeStatusIcon = dozerIcons.first(where: { $0.type == .remove }) else {
                fatalError("Failed getting remove status icon")
            }
            return removeStatusIcon
        case .normalLeft:
            guard let leftStatusIcon = normalIconsRightToLeft.last else {
                fatalError("Failed getting status icon on the left")
            }
            return leftStatusIcon
        case .normalRight:
            guard let rightStatusIcon = normalIconsRightToLeft.first else {
                fatalError("Failed getting status icon on the right")
            }
            return rightStatusIcon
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
                guard (menuTop...menuTop + 8).contains(window.y) else { continue }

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
