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

    @MainActor
    private func send(_ text: String, in app: XCUIApplication) {
        let box = app.textFields["composer"].exists ? app.textFields["composer"] : app.textViews["composer"]
        box.tap()
        box.typeText(text)
        button("send", in: app).tap()
    }

    /// Enough notes to fill more than a screen, each waited for.
    @MainActor
    private func fillThread(_ app: XCUIApplication) {
        for number in 1...4 {
            send("make a note number \(number)", in: app)
            XCTAssertTrue(app.staticTexts["Echo: make a note number \(number)"].waitForExistence(timeout: 8))
            XCTAssertTrue(button("send", in: app).waitForExistence(timeout: 5), "the reply finished")
        }
    }

    @MainActor
    func testLongThreadFollowsTheNewestMessage() {
        let app = launch()
        fillThread(app)
        sleep(1)
        let newest = app.staticTexts["Echo: make a note number 4"]
        let composer = app.textFields["composer"].exists ? app.textFields["composer"] : app.textViews["composer"]
        XCTAssertTrue(newest.isHittable, "the newest reply is on screen")
        XCTAssertLessThan(newest.frame.maxY, composer.frame.minY, "and not under the composer")
        XCTAssertFalse(button("scroll-to-bottom", in: app).exists)
    }

    @MainActor
    func testScrollingUpShowsAButtonBackDown() {
        let app = launch()
        fillThread(app)
        // The first swipe can just pull the keyboard down.
        let thread = app.scrollViews["thread"]
        thread.swipeDown()
        thread.swipeDown()
        let down = button("scroll-to-bottom", in: app)
        XCTAssertTrue(down.waitForExistence(timeout: 3))
        down.tap()
        XCTAssertTrue(app.staticTexts["Echo: make a note number 4"].waitForExistence(timeout: 3))
        sleep(1)
        XCTAssertFalse(down.exists)
    }

    @MainActor
    func testStopEndsTheReply() {
        let app = launch()
        let words = (1...40).map { "word\($0)" }.joined(separator: " ")
        send(words, in: app)
        let stop = button("stop", in: app)
        XCTAssertTrue(stop.waitForExistence(timeout: 3))
        usleep(500_000)
        stop.tap()
        XCTAssertTrue(button("send", in: app).waitForExistence(timeout: 3), "send is back")
        let reply = app.staticTexts.matching(identifier: "reply").firstMatch
        XCTAssertTrue(reply.exists, "what came so far stays")
        XCTAssertFalse(reply.label.hasSuffix("word40"), "and nothing more arrives")
    }

    @MainActor
    func testTryAgainAsksAgain() {
        let app = XCUIApplication()
        app.launchArguments = ["-no-model", "-in-memory", "-fake-speech"]
        app.launch()
        send("hello", in: app)
        let retry = button("retry", in: app)
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        retry.tap()
        sleep(1)
        XCTAssertEqual(app.staticTexts.matching(identifier: "reply-error").count, 1, "the failed reply was replaced")
        XCTAssertEqual(app.staticTexts.matching(identifier: "user-message").count, 1, "the question wasn't sent twice")
    }

    @MainActor
    func testChatShowsWhatItCost() {
        let app = XCUIApplication()
        app.launchArguments = ["-echo", "-echo-cost", "-in-memory", "-fake-speech"]
        app.launch()
        send("first", in: app)
        XCTAssertTrue(app.staticTexts["Echo: first"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$0.0012"].waitForExistence(timeout: 3), "each reply shows its cost")
        XCTAssertTrue(button("send", in: app).waitForExistence(timeout: 5))
        send("second", in: app)
        XCTAssertTrue(app.staticTexts["$0.0024"].waitForExistence(timeout: 8), "the title adds them up")
        button("conversations", in: app).tap()
        XCTAssertTrue(app.staticTexts["· $0.0024"].waitForExistence(timeout: 3), "and so does the list")
    }

    @MainActor
    func testModelChipOpensThePicker() {
        let app = XCUIApplication()
        app.launchArguments = ["-echo", "-in-memory", "-fake-speech"]
        app.launch()
        send("hi", in: app)
        let chip = button("model-chip", in: app)
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "the reply names its model")
        XCTAssertEqual(chip.label, "Model: Echo (DEBUG)")
        attach(app, "Model chip")
        chip.tap()
        let automatic = app.buttons.matching(identifier: "modelRow").firstMatch
        XCTAssertTrue(automatic.waitForExistence(timeout: 3), "the picker opens")
        XCTAssertTrue(app.staticTexts["On this iPhone"].exists || app.staticTexts["ON THIS IPHONE"].exists)
        attach(app, "Model picker")
        automatic.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 3), "picking closes it")
    }

    /// Needs the internet: it searches OpenRouter's real catalog.
    @MainActor
    func testModelSearchFindsAVersionAndStarsIt() {
        let app = XCUIApplication()
        app.launchArguments = ["-echo", "-in-memory", "-fake-speech"]
        app.launch()
        send("hi", in: app)
        let chip = button("model-chip", in: app)
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "modelRow").element(boundBy: 2).waitForExistence(timeout: 10))
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("Gemini3,8")
        sleep(1)
        attach(app, "Search Gemini3,8")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Gemini 3.8'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "finds Gemini 3.8 Flash")

        button("star", in: app).tap()
        app.buttons["Clear text"].firstMatch.tap()
        XCTAssertTrue(
            app.staticTexts["Favorites"].waitForExistence(timeout: 3) || app.staticTexts["FAVORITES"].exists,
            "a starred model shows on top")
        XCTAssertTrue(app.buttons["Remove from favorites"].exists)
        attach(app, "Favorites")
    }

    @MainActor
    func testWebSearchTurnsOnFromThePicker() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-echo", "-in-memory", "-fake-speech", "-modelChoice", "openRouter", "-openRouterModel", "openai/gpt-5",
        ]
        app.launch()
        send("hi", in: app)
        let chip = button("model-chip", in: app)
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        let toggle = app.switches["webSearch"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "OpenRouter shows the web search switch")
        XCTAssertEqual(toggle.value as? String, "0", "off until turned on")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'OpenAI'")).firstMatch.waitForExistence(
                timeout: 10),
            "names the provider whose own search GPT-5 uses")
        attach(app, "Web search on")
    }
}
