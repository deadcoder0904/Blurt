import Foundation
import Fuse

enum FuzzyMatcher {
    /// Walks the snippet array once per keystroke. Fuse is built for that call and thrown away.
    static func suggestions(snippets: [Snippet], query: String, limit: Int) -> [Snippet] {
        let cap = max(limit, 0)
        guard cap > 0 else { return [] }
        if query.isEmpty {
            return Array(
                snippets
                    .sorted { $0.trigger.localizedCaseInsensitiveCompare($1.trigger) == .orderedAscending }
                    .prefix(cap)
            )
        }
        guard let options = try? FuseOptions<String>(includeScore: true, threshold: 0.4),
              let fuse = try? Fuse.Search<String>(snippets.map(\.trigger), options: options)
        else { return [] }
        return fuse.search(query, limit: cap).map { snippets[$0.refIndex] }
    }
}
