import Foundation

struct SnippetLibrary {
    var snippets: [Snippet]

    mutating func add(trigger: String, body: String, prefix: String, limit: Int) throws -> Snippet {
        let normalized = try validated(
            trigger: trigger,
            body: body,
            prefix: prefix,
            existing: nil,
            limit: limit
        )
        let snippet = Snippet(trigger: normalized.trigger, body: normalized.body)
        snippets.append(snippet)
        return snippet
    }

    mutating func update(id: UUID, trigger: String, body: String, prefix: String, limit: Int) throws {
        guard let index = snippets.firstIndex(where: { $0.id == id }) else { return }
        let normalized = try validated(
            trigger: trigger,
            body: body,
            prefix: prefix,
            existing: snippets[index],
            limit: limit
        )
        snippets[index].trigger = normalized.trigger
        snippets[index].body = normalized.body
    }

    mutating func delete(id: UUID) {
        snippets.removeAll { $0.id == id }
    }

    mutating func merge(_ incoming: [Snippet]) {
        for snippet in incoming {
            if let index = snippets.firstIndex(where: { $0.trigger.compare(snippet.trigger, options: .caseInsensitive) == .orderedSame }) {
                snippets[index].trigger = snippet.trigger
                snippets[index].body = snippet.body
            } else {
                snippets.append(snippet)
            }
        }
    }

    mutating func replaceAll(with incoming: [Snippet]) {
        snippets = incoming
    }

    private func validated(
        trigger: String,
        body: String,
        prefix: String,
        existing: Snippet?,
        limit: Int
    ) throws -> (trigger: String, body: String) {
        let trigger = SnippetCodec.normalizeTrigger(trigger, prefixes: [prefix])
        guard !trigger.isEmpty else { throw SnippetEditError.emptyTrigger }
        let duplicate = snippets.contains { snippet in
            snippet.id != existing?.id && snippet.trigger.compare(trigger, options: .caseInsensitive) == .orderedSame
        }
        if duplicate { throw SnippetEditError.duplicateTrigger }
        if body.count > limit, body != existing?.body {
            throw SnippetEditError.bodyTooLong(limit: limit)
        }
        return (trigger, body)
    }
}
