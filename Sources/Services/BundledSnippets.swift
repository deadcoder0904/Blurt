import Foundation

enum BundledSnippets {
    static func load(prefix: String = "/") -> [Snippet] {
        guard let url = Bundle.moduleSafeResourceURL(named: "default-snippets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let snippets = try? SnippetCodec.decode(data: data, prefix: prefix)
        else { return [] }
        return snippets
    }
}
