import Foundation

/// Where Claude's settings come from: Info.plist, filled from Config/Secrets.xcconfig.
nonisolated struct ClaudeConfig: Sendable, Equatable {
    var apiKey: String
    /// Your own proxy that holds the key. When set, the app sends no key and calls this instead.
    var proxyURL: URL?
    var model: String

    var isConfigured: Bool { proxyURL != nil || !apiKey.isEmpty }

    static func fromBundle(_ bundle: Bundle = .main) -> ClaudeConfig {
        func value(_ key: String) -> String {
            (bundle.object(forInfoDictionaryKey: key) as? String ?? "").trimmingCharacters(in: .whitespaces)
        }
        let proxy = value("ClaudeProxyURL")
        let model = value("ClaudeModel")
        return ClaudeConfig(
            apiKey: value("ClaudeAPIKey"),
            proxyURL: proxy.isEmpty ? nil : URL(string: proxy),
            model: model.isEmpty ? "claude-opus-5-5" : model
        )
    }
}

/// Claude through the Messages API, streamed. Calls api.anthropic.com with the key from
/// Secrets.xcconfig (local builds only), or your proxy when `CLAUDE_PROXY_URL` is set.
nonisolated struct ClaudeGenerator: Generator {
    let name = "Claude"
    let config: ClaudeConfig
    var session: URLSession = .shared

    var isAvailable: Bool { config.isConfigured }

    static let apiURL = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"

    func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        let request = makeRequest(history: history)
        let session = session
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var body = ""
                        for try await line in bytes.lines { body += line }
                        throw GeneratorError(message: ClaudeStream.errorMessage(status: status, body: body))
                    }
                    var stream = ClaudeStream()
                    // Each `data:` line holds one whole event with its own "type"; `event:` lines repeat it.
                    for try await line in bytes.lines where line.hasPrefix("data:") {
                        for event in try stream.handle(dataLine: line) { continuation.yield(event) }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func makeRequest(history: [Turn]) -> URLRequest {
        let direct = config.proxyURL == nil
        var request = URLRequest(url: config.proxyURL ?? Self.apiURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if direct {
            request.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body(history: history, direct: direct))
        return request
    }

    func body(history: [Turn], direct: Bool) -> [String: Any] {
        let schema = (try? JSONSerialization.jsonObject(with: Data(Card.jsonSchema.utf8))) ?? [:]
        var tool: [String: Any] = [
            "name": Card.toolName,
            "description": Card.toolDescription,
            "input_schema": schema,
        ]
        var body: [String: Any] = [
            "model": config.model,
            "max_tokens": 16000,
            "stream": true,
            "system": Generators.instructions(),
            // Chat replies don't need deep thinking; low effort answers faster.
            "output_config": ["effort": "low"],
            "messages": history.map { ["role": $0.role.rawValue, "content": $0.text] },
        ]
        if direct {
            // A proxy may not pass these through; add them there if yours does.
            tool["eager_input_streaming"] = true
            body["fallbacks"] = "default"
        }
        body["tools"] = [tool]
        return body
    }
}

/// Reads Claude's streamed events into reply events: text as it grows, and a card when the
/// card tool's input is complete. Pure, so the tests can feed it recorded events.
nonisolated struct ClaudeStream {
    private(set) var text = ""
    /// Tool input JSON being streamed, by content block index.
    private var toolInput: [Int: String] = [:]

    mutating func handle(dataLine line: String) throws -> [ReplyEvent] {
        let json = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
        guard let data = json.data(using: .utf8),
            let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = event["type"] as? String
        else { return [] }
        let index = event["index"] as? Int ?? 0

        switch type {
        case "content_block_start":
            start(block: event["content_block"] as? [String: Any], at: index)
        case "content_block_delta":
            return delta(event["delta"] as? [String: Any] ?? [:], at: index)
        case "content_block_stop":
            return stop(at: index)
        case "message_delta":
            let delta = event["delta"] as? [String: Any] ?? [:]
            if delta["stop_reason"] as? String == "refusal" {
                throw GeneratorError(message: "Claude wouldn't answer that. Try asking another way.")
            }
        case "error":
            let error = event["error"] as? [String: Any]
            throw GeneratorError(message: error?["message"] as? String ?? "Claude had a problem. Try again.")
        default:
            break
        }
        return []
    }

    private mutating func start(block: [String: Any]?, at index: Int) {
        if block?["type"] as? String == "tool_use", block?["name"] as? String == Card.toolName {
            toolInput[index] = ""
        }
    }

    private mutating func delta(_ delta: [String: Any], at index: Int) -> [ReplyEvent] {
        switch delta["type"] as? String {
        case "text_delta":
            text += delta["text"] as? String ?? ""
            return [.text(text)]
        case "input_json_delta" where toolInput[index] != nil:
            toolInput[index, default: ""] += delta["partial_json"] as? String ?? ""
        default:
            break
        }
        return []
    }

    private mutating func stop(at index: Int) -> [ReplyEvent] {
        guard let input = toolInput.removeValue(forKey: index) else { return [] }
        // Streamed tool input isn't checked by the API, so a bad card is skipped, not shown.
        guard let card = try? JSONDecoder().decode(Card.self, from: Data(input.utf8)) else { return [] }
        return [.card(card)]
    }

    static func errorMessage(status: Int, body: String) -> String {
        let data = Data(body.utf8)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let detail = (json?["error"] as? [String: Any])?["message"] as? String
        switch status {
        case 401: return "Claude didn't accept the API key. Check Config/Secrets.xcconfig."
        case 429: return "Claude is busy (rate limited). Try again in a moment."
        case 500...: return "Claude is having trouble right now. Try again."
        default: return detail.map { "Claude: \($0)" } ?? "Claude answered with error \(status)."
        }
    }
}
