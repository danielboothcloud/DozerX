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
* The hiding logic follows lylehust/Dozer 5.1.2. On macOS 26 and earlier, the left dot stretches and pushes the icons off the screen, as before.
* Hiding works on macOS 27. DozerX uses the macOS 27 menu bar allow-list, which is a private API. On macOS 27, DozerX must be in /Applications and needs the Accessibility permission. The allow-list works per app: if an app has icons on both sides of a dot, all its icons stay visible.
* On macOS 27, Apple system items (Wi-Fi, Bluetooth, battery, sound, displays, keyboard brightness, Screen Mirroring) also hide when they are to the left of the left dot. The clock and Control Center always stay visible.
* While the icons are hidden on macOS 27, macOS also hides Now Playing and the microphone and screen recording indicators, and a click on the clock does nothing. This is part of the macOS 27 allow-list.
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
