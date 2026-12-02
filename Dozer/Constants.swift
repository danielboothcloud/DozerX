/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Defaults
import KeyboardShortcuts
import os
import Settings

/// Read the log with:
/// `log stream --predicate 'subsystem == "com.mortennn.Dozer"' --info`
enum Log {
    static let icons = Logger(subsystem: "com.mortennn.Dozer", category: "icons")
}

// The key names must not change. They keep the settings of existing users.
extension Defaults.Keys {
    static let hideOnLogin = Key<Bool>("hideOnLogin", default: false)
    static let hideAtLaunchEnabled = Key<Bool>("hideAtLaunchEnabled", default: false)
    static let hideAfterDelayEnabled = Key<Bool>("hideAfterDelayEnabled", default: false)
    static let hideAfterDelay = Key<TimeInterval>("hideAfterDelay", default: 10)
    static let noIconMode = Key<Bool>("noIconMode", default: false)
    static let removeDozerIconEnabled = Key<Bool>("removeStatusIconEnabled", default: false)
    static let showIconAndMenuEnabled = Key<Bool>("showIconAndMenuEnabled", default: false)
    static let iconSize = Key<Int>("fontSize", default: 10)
    static let buttonPadding = Key<CGFloat>("buttonPadding", default: 25)
    static let animationEnabled = Key<Bool>("animationEnabeld", default: false)
    static let isShortcutSet = Key<Bool>("isShortcutSet", default: false)
}

extension KeyboardShortcuts.Name {
    static let toggleMenuItems = Self("toggleMenuItems")
}

extension Settings.PaneIdentifier {
    static let dozer = Self("dozer")
    static let general = Self("general")
}

enum AppInfo {
    static let bundleIdentifier: String = Bundle.main.bundleIdentifier ?? "com.mortennn.Dozer"
    static var releaseVersionNumber: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }
    static var buildVersionNumber: String? {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String
    }
}

enum StatusIconAction {
    case show
    case hide
    case toggle
}

enum StatusIconType {
    case normal
    case remove
}

enum DozerIcon {
    case remove
    case normalLeft
    case normalRight
}

enum SettingsMigration {
    /// Defaults 4 stored `CGFloat` values as JSON text. Defaults 9 stores them as numbers.
    /// Convert the old text value one time, so that users keep their button padding.
    static func migrateButtonPadding() {
        let userDefaults = UserDefaults.standard
        let keyName = Defaults.Keys.buttonPadding.name
        guard let text = userDefaults.object(forKey: keyName) as? String else {
            return
        }
        if let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            userDefaults.set(value, forKey: keyName)
        } else {
            userDefaults.removeObject(forKey: keyName)
        }
    }

    /// MASShortcut stored the shortcut in a different format. The shortcut is not migrated.
    /// Set `isShortcutSet` from the real shortcut, so that "no icon" mode cannot hide
    /// all Dozer icons when no shortcut exists.
    @MainActor
    static func syncShortcutState() {
        Defaults[.isShortcutSet] = KeyboardShortcuts.getShortcut(for: .toggleMenuItems) != nil
    }
}
