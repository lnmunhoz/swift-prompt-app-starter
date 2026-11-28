import AnyLanguageModel
import Foundation
import HTTPTypes
import Synchronization

/// Sends the app's OpenRouter requests, and does two things AnyLanguageModel doesn't:
///
/// - With `webSearch` on, it adds OpenRouter's web search tool to each request. The model decides
///   when to search. OpenRouter runs the search: with the provider's own search when the model has
///   one (Gemini, GPT, Claude, Grok, Perplexity), otherwise with Exa. The app's own tools stay.
/// - It reads what each response says it cost (`usage.cost`, search included) into `cost`, so the
///   reply shows what OpenRouter charged rather than an estimate from token counts.
struct OpenRouterTransport: HTTPTransport {
    var base: any HTTPTransport = makeDefaultTransport()
    let webSearch: Bool
    let cost: ReportedCost

    // `@concurrent`, as AnyLanguageModel declares it: that module doesn't run its async code on the
    // caller's actor the way this one does by default.
    @concurrent func send<Return>(
        request: HTTPRequest, body: Data?, timeout: Duration?,
        responseHandler: @concurrent (HTTPResponse, HTTPResponseBody) async throws -> Return
    ) async throws -> Return {
        let body = webSearch ? body.map(Self.addingWebSearch) : body
        let reader = UsageReader()
        let result = try await base.send(request: request, body: body, timeout: timeout) { response, chunks in
            try await responseHandler(response, HTTPResponseBody(chunks.map { reader.read($0) }))
        }
        if let charged = reader.finish() { cost.add(charged) }
        return result
    }

    /// The tool OpenRouter runs itself. At most three searches a reply keeps a runaway model cheap.
    static var webSearchTool: [String: Any] { ["type": "openrouter:web_search", "parameters": ["max_uses": 3]] }

    /// The request body with the web search tool added after the app's own tools. A body that
    /// isn't a JSON object goes out as it is.
    static func addingWebSearch(to body: Data) -> Data {
        guard var json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else { return body }
        json["tools"] = (json["tools"] as? [Any] ?? []) + [webSearchTool]
        return (try? JSONSerialization.data(withJSONObject: json)) ?? body
    }
}

/// What OpenRouter charged for one reply, every request in it added up (a reply that makes a card
/// takes two). Nil until a response reports a cost.
public final class ReportedCost: Sendable {
    private let total = Mutex<Double?>(nil)

    public init() {}

    public var value: Double? { total.withLock { $0 } }

    func add(_ cost: Double) { total.withLock { $0 = ($0 ?? 0) + cost } }

    /// Starts over, for the next reply.
    func reset() { total.withLock { $0 = nil } }
}

/// Finds `usage.cost` in a response as it streams past: server-sent events (`data: {…}` lines) or
/// one JSON object. Keeps the last cost seen; OpenRouter sends it once, at the end.
final class UsageReader: @unchecked Sendable {
    // Used by one request at a time, from the task reading its body.
    private var pending = Data()
    private var cost: Double?
    private var whole = Data()

    func read(_ chunk: Data) -> Data {
        whole.append(chunk)
        pending.append(chunk)
        while let newline = pending.firstIndex(of: UInt8(ascii: "\n")) {
            line(pending[pending.startIndex..<newline])
            pending.removeSubrange(pending.startIndex...newline)
        }
        return chunk
    }

    /// The cost the response reported, or nil.
    func finish() -> Double? {
        line(pending)
        pending.removeAll()
        if cost == nil { cost = Self.cost(in: whole) }
        return cost
    }

    private func line(_ line: Data) {
        let text = (String(bytes: line, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespaces)
        guard text.hasPrefix("data:") else { return }
        let payload = text.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if let found = Self.cost(in: Data(payload.utf8)) { cost = found }
    }

    static func cost(in json: Data) -> Double? {
        guard let object = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
            let usage = object["usage"] as? [String: Any]
        else { return nil }
        return (usage["cost"] as? NSNumber)?.doubleValue
    }
}
