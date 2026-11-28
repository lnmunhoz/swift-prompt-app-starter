// Only this file imports FoundationModels. AnyLanguageModel has types with the same names
// (LanguageModelSession, Transcript, …), so the two never share a file.
import FoundationModels

extension GenerationFailure {
    /// Apple's on-device model passes Foundation Models' own errors through AnyLanguageModel.
    static func fromFoundationModels(_ error: any Error) -> GenerationFailure? {
        guard let error = error as? FoundationModels.LanguageModelSession.GenerationError else { return nil }
        switch error {
        case .guardrailViolation, .refusal: return .refused
        case .exceededContextWindowSize: return .tooLong
        case .unsupportedLanguageOrLocale: return .language
        case .rateLimited, .concurrentRequests: return .busy
        default: return nil
        }
    }
}
