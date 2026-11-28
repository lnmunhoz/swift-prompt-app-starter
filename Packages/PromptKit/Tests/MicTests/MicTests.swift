import Mic
import Testing

@Suite("Speech")
struct SpeechTests {
    @Test func revisionIsNotANewUtterance() {
        #expect(!SpeechInput.isNewUtterance("10 rounds", after: "ten rounds"))
    }

    @Test func shortFreshResultIsANewUtterance() {
        #expect(SpeechInput.isNewUtterance("and then", after: "make a note about the dentist"))
    }
}
