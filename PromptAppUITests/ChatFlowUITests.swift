import XCTest

/// The whole loop with the fake model: type, send and get a streamed reply; ask for a card and get
/// one; the mic fills the box; the conversation shows up in the list.
final class ChatFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Buttons by exact identifier: `app.buttons["send"]` also matches the keyboard's Send key.
    @MainActor
    private func button(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(identifier: id).firstMatch
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-echo", "-in-memory", "-fake-speech"]
        app.launch()
        return app
    }

    @MainActor
    func testTypeSendAndGetAReply() {
        let app = launch()
        let box = app.textFields["composer"].exists ? app.textFields["composer"] : app.textViews["composer"]
        box.tap()
        box.typeText("hello there")
        button("send", in: app).tap()

        XCTAssertTrue(app.staticTexts["Echo: hello there"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["hello there"].exists, "the person's message stays in the thread")
    }

    @MainActor
    func testAskingForANoteShowsACard() {
        let app = launch()
        button("example", in: app).tap()
        button("send", in: app).tap()
        XCTAssertTrue(app.staticTexts["Dentist"].waitForExistence(timeout: 8))
        sleep(1)  // let the streamed text finish
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "reply-with-card"
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testMicFillsTheBox() {
        let app = launch()
        button("mic", in: app).tap()
        sleep(2)
        button("mic", in: app).tap()
        XCTAssertTrue(button("send", in: app).waitForExistence(timeout: 2))
        XCTAssertTrue(button("send", in: app).isEnabled, "what was heard is in the box, ready to send")
    }

    @MainActor
    func testConversationShowsUpInTheList() {
        let app = launch()
        button("example", in: app).tap()
        button("send", in: app).tap()
        XCTAssertTrue(app.staticTexts["Dentist"].waitForExistence(timeout: 8))
        button("conversations", in: app).tap()
        XCTAssertTrue(app.navigationBars["Conversations"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.cells.count, 1)
    }

    @MainActor
    func testSettingsSendsATestMessage() {
        let app = launch()
        button("settings", in: app).tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.secureTextFields["openRouterKey"].exists, "there's a field to paste the key")
        button("sendTest", in: app).tap()
        XCTAssertTrue(app.staticTexts["Echo: Say hello in five words."].waitForExistence(timeout: 5))
        attach(app, "settings")
        button("model", in: app).tap()
        XCTAssertTrue(app.navigationBars["Model"].waitForExistence(timeout: 3))
        _ = button("modelRow", in: app).waitForExistence(timeout: 10)
        attach(app, "model-picker")
    }
}
