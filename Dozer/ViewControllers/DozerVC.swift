/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

import Cocoa
import Settings
import Sparkle

final class Dozer: NSViewController, SettingsPane {
    let paneIdentifier = Settings.PaneIdentifier.dozer
    let paneTitle: String = "DozerX"
    let toolbarItemIcon: NSImage = NSImage(named: NSImage.applicationIconName) ?? NSImage()

    override var nibName: NSNib.Name? { "Dozer" }

    @IBOutlet private var versionLabel: NSTextField!
    @IBOutlet private var checkForUpdates: NSButton!
    @IBOutlet private var quit: NSButton!

    override func viewDidLoad() {
        super.viewDidLoad()

        if let releaseVersionNumber = AppInfo.releaseVersionNumber,
            let buildVersionNumber = AppInfo.buildVersionNumber {
            versionLabel.stringValue = "\(releaseVersionNumber) (\(buildVersionNumber))"
        }

        checkForUpdates.target = appDelegate.updaterController
        checkForUpdates.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))

        quit.target = NSApp
        quit.action = #selector(NSApplication.terminate(_:))
    }
}
