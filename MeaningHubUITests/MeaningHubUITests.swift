//
//  MeaningHubUITests.swift
//  MeaningHubUITests
//
//  Created by Mehsam Saeed on 18/05/2026.
//

import XCTest

final class MeaningHubUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSearchFlowRendersResultCard() throws {
        let app = XCUIApplication()
        app.launch()
        sleep(2)

        let searchField = app.textFields["search_text_field"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("hello")

        let searchButton = app.buttons["search_button"]
        XCTAssertTrue(searchButton.exists)
        searchButton.tap()

        XCTAssertTrue(app.buttons["Open Details"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
