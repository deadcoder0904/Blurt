import Defaults
import SwiftUI

@MainActor
@Observable
final class SnippetStore {
    static let shared = SnippetStore()

    private(set) var snippets: [Snippet]

    private init() {
        if Defaults[.didSeedSnippets] {
            snippets = Defaults[.snippets]
        } else {
            snippets = BundledSnippets.load(prefix: Defaults[.triggerPrefix])
            Defaults[.snippets] = snippets
            Defaults[.didSeedSnippets] = true
        }
    }

    func add(trigger: String, body: String) throws -> Snippet {
        var library = SnippetLibrary(snippets: snippets)
        let snippet = try library.add(
            trigger: trigger,
            body: body,
            prefix: Defaults[.triggerPrefix],
            limit: Defaults[.characterLimit]
        )
        snippets = library.snippets
        persist()
        return snippet
    }

    func update(id: UUID, trigger: String, body: String) throws {
        var library = SnippetLibrary(snippets: snippets)
        try library.update(
            id: id,
            trigger: trigger,
            body: body,
            prefix: Defaults[.triggerPrefix],
            limit: Defaults[.characterLimit]
        )
        snippets = library.snippets
        persist()
    }

    func delete(id: UUID) {
        var library = SnippetLibrary(snippets: snippets)
        library.delete(id: id)
        snippets = library.snippets
        persist()
    }

    func importData(_ data: Data) throws -> Int {
        let incoming = try SnippetCodec.decode(data: data, prefix: Defaults[.triggerPrefix])
        var library = SnippetLibrary(snippets: snippets)
        library.merge(incoming)
        snippets = library.snippets
        persist()
        return incoming.count
    }

    func exportData() throws -> Data {
        try SnippetCodec.encode(snippets)
    }

    func resetToBundled() {
        snippets = BundledSnippets.load(prefix: Defaults[.triggerPrefix])
        persist()
    }

    private func persist() {
        Defaults[.snippets] = snippets
        ExpansionController.shared.refreshConfig()
    }
}
