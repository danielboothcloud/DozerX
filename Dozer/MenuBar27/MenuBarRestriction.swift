/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// Adapted from Dozer/MenuBar27/MenuBarRestriction.swift in lylehust/Dozer (MPL-2.0).

import Cocoa

@objc
private protocol MenuBarAssertion: AnyObject {
    @objc(activateWithConfiguration:completionHandler:)
    func activate(with configuration: AnyObject, completionHandler: @escaping @Sendable (NSError?) -> Void)
    func invalidate()
}

/// Hides menu bar items on macOS 27 and later.
///
/// On macOS 27, a very wide status item is taken out of the menu bar layout.
/// It then pushes no other icons, so the old Dozer method hides nothing.
///
/// macOS 27 has an "assessment mode" allow-list in the private framework
/// `MenuBarClientCore`. While an assertion is active, MenuBarAgent shows only the
/// listed system items and the status items of the listed apps.
///
/// The framework is private. Dozer loads it by name at run time and checks each
/// class and selector first. If a check fails, `isAvailable` is false and Dozer
/// does not use it.
final class MenuBarRestriction {
    static let shared = MenuBarRestriction()

    /// MenuBarAgent draws the system items. Control Center owns some status items.
    private static let systemBundleIDs = [
        "com.apple.MenuBarAgent",
        "com.apple.controlcenter"
    ]

    /// These apps also own items that can be on the right of a dot. The allow-list
    /// works per app, so Dozer never allows them. Then their items hide like other icons.
    private static let hiddenBundleIDs: Set<String> = [
        "com.apple.systemuiserver",
        "com.apple.TextInputMenuAgent"
    ]

    private static let frameworkPath =
        "/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore"
    private static let configurationSelector =
        NSSelectorFromString("initWithAllowedSystemItems:allowedBundleIdentifiers:")

    private let assertionClass: NSObject.Type?
    private let configurationClass: NSObject.Type?
    private var active: MenuBarAssertion?

    var isAvailable: Bool { assertionClass != nil && configurationClass != nil }

    private init() {
        // Check each selector first. A message to a missing selector stops the app.
        guard dlopen(Self.frameworkPath, RTLD_NOW) != nil,
            let assertion = NSClassFromString("MBAssessmentModeAssertion") as? NSObject.Type,
            let configuration = NSClassFromString("MBAssessmentModeConfiguration") as? NSObject.Type,
            assertion.instancesRespond(to: #selector(MenuBarAssertion.activate(with:completionHandler:))),
            assertion.instancesRespond(to: #selector(MenuBarAssertion.invalidate)),
            configuration.instancesRespond(to: Self.configurationSelector)
        else {
            assertionClass = nil
            configurationClass = nil
            return
        }
        assertionClass = assertion
        configurationClass = configuration
    }

    /// Shows the system items and the items of `visibleBundleIDs`. Hides all other status items.
    func restrict(visibleBundleIDs: [String], completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        guard let assertionClass, let configurationClass else {
            completion(false)
            return
        }
        // The system item identifiers are small numbers, and Apple adds new ones.
        // So allow a large range, not a fixed list.
        let systemItems = (0..<64).map { NSNumber(value: $0) } as NSArray
        let allowList = Set(Self.systemBundleIDs)
            .union(visibleBundleIDs)
            .subtracting(Self.hiddenBundleIDs)

        guard let configuration = Self.makeConfiguration(
            configurationClass, systemItems: systemItems, bundleIDs: Array(allowList)
        ) else {
            completion(false)
            return
        }

        let assertion = AssertionBox(unsafeBitCast(assertionClass.init(), to: MenuBarAssertion.self))
        assertion.value.activate(with: configuration) { error in
            let message = error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self else {
                    return
                }
                if let message {
                    Log.icons.error("menu bar restriction failed: \(message, privacy: .public)")
                    completion(false)
                    return
                }
                // Remove the old assertion only after the new one is active,
                // so that no icon shows for a short time.
                self.active?.invalidate()
                self.active = assertion.value
                completion(true)
            }
        }
    }

    func release() {
        active?.invalidate()
        active = nil
    }

    /// Lets the completion handler keep the assertion. Only the main actor uses the value.
    private final class AssertionBox: @unchecked Sendable {
        let value: MenuBarAssertion

        init(_ value: MenuBarAssertion) {
            self.value = value
        }
    }

    private static func makeConfiguration(
        _ cls: NSObject.Type, systemItems: NSArray, bundleIDs: [String]
    ) -> AnyObject? {
        // alloc returns +1, and init uses it. So the result is already retained.
        let allocated = (cls as AnyObject).perform(NSSelectorFromString("alloc"))?.takeUnretainedValue()
        return allocated?
            .perform(configurationSelector, with: systemItems, with: bundleIDs as NSArray)?
            .takeRetainedValue()
    }
}
