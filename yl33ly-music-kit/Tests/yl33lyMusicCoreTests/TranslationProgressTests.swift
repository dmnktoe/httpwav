import Testing
@testable import yl33lyMusicCore

@Suite("Translation progress")
struct TranslationProgressTests {
    @Test("The percentage is read from Crowdin's badge")
    func readsBadge() {
        let badge = """
        <linearGradient id="a" x2="0" y2="100%"></linearGradient>
        <text x="30" y="14">localized</text>
        <text x="77" y="15" fill="#010101" fill-opacity="0.3">95%</text>
        <text x="77" y="14">95%</text>
        """
        #expect(TranslationProgress.percentage(inBadge: badge) == 95)
    }

    @Test("Anything else gives no percentage", arguments: ["", "<text>localized</text>", "<text>950%</text>"])
    func ignoresOtherAnswers(badge: String) {
        #expect(TranslationProgress.percentage(inBadge: badge) == nil)
    }
}
