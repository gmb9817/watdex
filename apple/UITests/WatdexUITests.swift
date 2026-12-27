import XCTest

#if targetEnvironment(simulator)
final class WatdexUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        if !name.contains("Paired") { app.launchEnvironment["WATDEX_PREVIEW"] = "home" }
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
    }

    private func button(_ label: String) -> XCUIElement {
        let element = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Missing button " + label)
        return element
    }

    func testMicrophoneOpensSystemInputBeforeReview() throws {
        try XCTSkipIf(app.frame.width < 200, "Uses the full keyboard on the large simulator")
        button("워치 대화").tap()
        button("바로 말하기").tap()
        // The watch simulator provides Quickboard without speech recognition.
        app.typeText("test voice")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.1)).tap()
        XCTAssertTrue(app.staticTexts["test voice"].waitForExistence(timeout: 5))
        XCTAssertTrue(button("보내기").isEnabled)
    }

    func testConversationAndNavigation() {
        button("워치 대화").tap()
        button("러닝 기록 요약").tap()
        XCTAssertTrue(app.staticTexts["오늘 얼마나 달렸어?"].waitForExistence(timeout: 4))
        button("새 대화").tap()
        XCTAssertTrue(app.staticTexts["무엇을 할까?"].waitForExistence(timeout: 4))
        button("뒤로").tap()
        button("뒤로").tap()
        button("기기 설정").tap()
        button("대화 권한").tap()
        XCTAssertTrue(app.staticTexts["전체 접근 사용 중"].waitForExistence(timeout: 4))
    }

    func testDeletingThreadLeavesFileIntact() {
        button("워치 대화").tap()
        button("러닝 기록 요약").press(forDuration: 1)
        button("삭제").tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "러닝 기록 요약"))
            .firstMatch.waitForNonExistence(timeout: 5))
        button("뒤로").tap()
        button("워치 파일").tap()
        XCTAssertTrue(button("run.txt").exists)
    }

    func testFileReviewAndDeletion() {
        button("워치 파일").tap()
        button("run.txt").tap()
        button("직접 편집").tap()
        button("검토").tap()
        button("적용").tap()
        XCTAssertTrue(app.staticTexts["저장 완료"].waitForExistence(timeout: 3))
        button("뒤로").tap()
        button("run.txt").press(forDuration: 1)
        button("취소").tap()
        button("run.txt").press(forDuration: 1)
        button("삭제").tap()
        XCTAssertTrue(app.staticTexts["파일 없음"].waitForExistence(timeout: 4))
    }

    // Opt in only on a 46 mm simulator provisioned by Simulator.command. Uses a real Codex turn.
    #if WATDEX_LIVE_TEST && targetEnvironment(simulator)
    func testPaired() {
        button("워치 대화").tap()
        button("새 대화").tap()
        button("키보드 입력").tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        app.typeText("Reply only with WATCHOK")
        let done = app.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.1))
        done.tap()
        XCTAssertTrue(app.staticTexts["Reply only with WATCHOK"].waitForExistence(timeout: 5))
        button("검토").tap()
        button("보내기").tap()
        XCTAssertTrue(app.staticTexts["WATCHOK"].waitForExistence(timeout: 55))
        app.terminate()
        app.launch()
        button("워치 대화").tap()
        button("Reply only").tap()
        XCTAssertTrue(app.staticTexts["WATCHOK"].waitForExistence(timeout: 5))
    }
    #endif
}
#endif
