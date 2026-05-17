//
//  AIHackerHouseUITestsLaunchTests.swift
//  AIHackerHouseUITests
//
//  Created by wind on 2026/5/17.
//

import XCTest

final class AIHackerHouseUITestsLaunchTests: XCTestCase {

    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        true
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunch() throws {
        throw XCTSkip("MVP validation uses manual Xcode checklist because UI automation requires Accessibility authorization.")
        let app = XCUIApplication()
        app.launch()

        // Insert steps here to perform after app launch but before taking a screenshot,
        // such as logging into a test account or navigating somewhere in the app

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Launch Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
