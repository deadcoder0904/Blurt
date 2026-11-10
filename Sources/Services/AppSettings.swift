import Defaults

extension Snippet: Defaults.Serializable {}

extension Defaults.Keys {
    static let snippets = Key<[Snippet]>("snippets", default: [])
    static let didSeedSnippets = Key<Bool>("didSeedSnippets", default: false)
    static let enabled = Key<Bool>("enabled", default: true)
    static let triggerPrefix = Key<String>("triggerPrefix", default: "/")
    static let expansionKeyCode = Key<Int>("expansionKeyCode", default: 48)
    static let suggestionsEnabled = Key<Bool>("suggestionsEnabled", default: true)
    static let suggestionLimit = Key<Int>("suggestionLimit", default: 8)
    static let characterLimit = Key<Int>("characterLimit", default: 5000)
}

enum BlurtDefaults {
    static let expansionKeyCode = 48
    static let triggerPrefix = "/"
    static let suggestionLimit = 8
    static let characterLimit = 5000
}
