# Changelog

## Version 5.0.0
Dozer works the same as before. The changes are in the platform and the libraries.

Requirements:
* macOS 26 Tahoe or later. Build with Xcode 26 or later.

Changed:
* The app is now DozerX.app. It comes as a DMG disk image (`DozerX-5.0.0.dmg`).
* Swift Package Manager replaces Carthage. SwiftGen is removed.
* Defaults 9.0.9, Settings 3.1.1 (was Preferences), KeyboardShortcuts 3.1.0 (was MASShortcut), LaunchAtLogin-Modern 1.1.0 and Sparkle 2.10.1.
* Updates come from the DozerX appcast.

Upgrade notes:
* Set the "Show/hide menu bar icons" keyboard shortcut again. The old shortcut is not copied.
* If you use "Launch at login", turn it on again in the settings.
* Hiding works on macOS 26. An invisible item next to the left dot pushes the icons off the screen, because macOS 26 does not move icons for a stretched dot. The left dot now stays visible while the icons are hidden.
* Hiding works on macOS 27. DozerX uses the macOS 27 menu bar allow-list, which is a private API (method from lylehust/Dozer). On macOS 27, DozerX must be in /Applications and needs the Accessibility permission. The allow-list works per app: if an app has icons on both sides of a dot, all its icons stay visible.
* The auto-hide check also finds menus from taller menu bars, for example on a Mac with a notch.

## Version 4.2.0
New features:
* Configure amount of seconds to hide the icons after #104. @blakedgordon
* Resize icons and padding capability added #101. @blakedgordon

Fixed:
* Fix both dozer icons from being hidden #105. @blakedgordon

Thank you @blakedgordon for the contributions🙌

## Version 4.1.0
New features:
* Hide status bar icons at launch #78. @aonez

Fixed:
* Reduce CPU usage when "Hide status bar icons after 10 seconds" is checked #78. @aonez

Thank you @aonez for the contributions🙌

## Version 4
New features:
* ”Remove”-icon. Additional icon to hide/show icons with `option+click`
* Auto-hide status bar icons #22
* ”No Icon”-mode. Hide/show only using keyboard shortcut

Other:
* Improved UI in preferences
