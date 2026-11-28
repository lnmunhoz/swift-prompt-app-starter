import Foundation

/// Dollar amounts as the chat shows them: small amounts keep two significant digits ("$0.0042"),
/// so a cheap model's cost doesn't read as zero.
enum CostText {
    static func dollars(_ amount: Double) -> String {
        if amount == 0 { return "Free" }
        let style = FloatingPointFormatStyle<Double>.Currency(code: "USD")
        return amount < 0.01 ? amount.formatted(style.precision(.significantDigits(2))) : amount.formatted(style)
    }

    /// Under the conversation's title: just the amount, "$0.00" when every reply was free.
    static func total(_ amount: Double) -> String {
        amount == 0 ? 0.0.formatted(.currency(code: "USD")) : dollars(amount)
    }

    /// A model's price in the picker, per million tokens: "$3 in, $15 out per 1M tokens".
    static func perMillion(input: Double, output: Double) -> String {
        let style = FloatingPointFormatStyle<Double>.Currency(code: "USD").precision(.significantDigits(1...3))
        return "\((input * 1_000_000).formatted(style)) in, \((output * 1_000_000).formatted(style)) out per 1M tokens"
    }
}
