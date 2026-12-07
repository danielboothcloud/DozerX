/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import KeyboardShortcuts
import Settings
import Sparkle

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Sparkle 2 updater. It starts at launch and checks for updates when the user allows it.
    let updaterController = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )

    func applicationDidFinishLaunching(_: Notification) {
        Log.icons.info("launch")
        // Do these steps before the first read of the settings.
        SettingsMigration.migrateButtonPadding()
        SettingsMigration.syncShortcutState()

        KeyboardShortcuts.onKeyUp(for: .toggleMenuItems) {
            DozerIcons.shared.toggle()
        }

        // Initialize Dozer Icons
        _ = DozerIcons.shared

        // If enabled hide menu bar icons at launch
        DozerIcons.shared.hideAtLaunch()

        _ = DozerIcons.toggleDockIcon(showIcon: false)
    }

    // Show all Dozer icons when opening Dozer from Finder etc.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        DozerIcons.shared.showAll()
        return true
    }

    lazy var settingsPanes: [SettingsPane] = [
        Dozer(),
        General()
    ]

    lazy var settingsWindowController = SettingsWindowController(
        panes: settingsPanes,
        style: .toolbarItems,
        animated: true,
        hidesToolbarForSingleItem: true
    )
}
