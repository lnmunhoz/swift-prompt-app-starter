import Foundation
import Testing

@testable import Generation

@Suite("Web search and reported cost")
struct WebSearchTests {
    @Test func webSearchIsAddedAfterTheAppsOwnTools() throws {
        let body = Data(#"{"model":"x","tools":[{"type":"function","function":{"name":"makeNote"}}]}"#.utf8)
        let sent = try #require(
            try JSONSerialization.jsonObject(with: OpenRouterTransport.addingWebSearch(to: body)) as? [String: Any])
        let tools = try #require(sent["tools"] as? [[String: Any]])
        #expect(tools.count == 2)
        #expect(tools.first?["type"] as? String == "function")
        #expect(tools.last?["type"] as? String == "openrouter:web_search")
        #expect(sent["model"] as? String == "x")
    }

    @Test func webSearchIsTheOnlyToolWhenThereAreNone() throws {
        let sent = OpenRouterTransport.addingWebSearch(to: Data(#"{"model":"x"}"#.utf8))
        let json = try #require(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect((json["tools"] as? [Any])?.count == 1)
    }

    @Test func costIsReadFromAStreamSplitAcrossChunks() {
        let reader = UsageReader()
        let stream =
            "data: {\"choices\":[]}\n\ndata: {\"choices\":[],\"usage\":{\"cost\":0.0123,\"prompt_tokens\":9}}\n\ndata: [DONE]\n\n"
        let bytes = Data(stream.utf8)
        for start in stride(from: 0, to: bytes.count, by: 7) {
            _ = reader.read(bytes[start..<min(start + 7, bytes.count)])
        }
        #expect(reader.finish() == 0.0123)
    }

    @Test func costIsReadFromAPlainResponse() {
        let reader = UsageReader()
        _ = reader.read(Data(#"{"choices":[],"usage":{"cost":0.5}}"#.utf8))
        #expect(reader.finish() == 0.5)
    }

    @Test func noCostWhenTheResponseHasNone() {
        let reader = UsageReader()
        _ = reader.read(Data("data: {\"choices\":[]}\n\n".utf8))
        #expect(reader.finish() == nil)
    }

    @Test func reportedCostAddsUpRequestsAndStartsOver() {
        let cost = ReportedCost()
        #expect(cost.value == nil)
        cost.add(0.25)
        cost.add(0.5)
        #expect(cost.value == 0.75)
        cost.reset()
        #expect(cost.value == nil)
    }

    @Test func searchSupportNamesTheProvidersWithTheirOwnSearch() {
        let json = """
            {"data":{"endpoints":[
              {"provider_name":"Azure","native_tools":{"openrouter:apply_patch":{}}},
              {"provider_name":"OpenAI","native_tools":{"openrouter:web_search":{"type":"web_search"}}},
              {"provider_name":"OpenAI","native_tools":{"openrouter:web_search":{"type":"web_search"}}}
            ]}}
            """
        let support = OpenRouterCatalog.searchSupport(in: Data(json.utf8))
        #expect(support == SearchSupport(ownSearch: ["OpenAI"], everywhere: false))
    }

    @Test func searchSupportIsEverywhereWhenEveryProviderSearches() {
        let json = #"{"data":{"endpoints":[{"provider_name":"Google","native_tools":{"openrouter:web_search":{}}}]}}"#
        #expect(OpenRouterCatalog.searchSupport(in: Data(json.utf8))?.everywhere == true)
    }

    @Test func savedWebSearchIsOverlaid() {
        #expect(ModelSettings().webSearch == false)
        let saved = ModelSettings().overlaid(openRouterKey: nil, openRouterModel: nil, choice: nil, webSearch: true)
        #expect(saved.webSearch)
    }
}
