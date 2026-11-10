import Foundation

enum TypingInput: Equatable {
    case character(Character)
    case backspace
    case escape
    case up
    case down
    case expand
    case dismiss
    case other
}

enum TypingCommand: Equatable {
    case pass
    case consume
    case expand(deleteCount: Int, snippetID: UUID)
}

struct TypingState: Equatable {
    var buffer = ""
    var highlight = 0
    var suggestions: [Snippet] = []
    var visible = false
}

struct TypingEngine {
    var state = TypingState()

    mutating func handle(
        _ input: TypingInput,
        snippets: [Snippet],
        prefix: String,
        suggestionsEnabled: Bool,
        limit: Int,
        enabled: Bool
    ) -> TypingCommand {
        guard enabled, !prefix.isEmpty else {
            clear()
            return .pass
        }

        switch input {
        case .dismiss, .other:
            clear()
            return .pass
        case .escape:
            guard state.visible else { return .pass }
            clear()
            return .consume
        case .up:
            guard state.visible, !state.suggestions.isEmpty else { return .pass }
            state.highlight = max(0, state.highlight - 1)
            return .consume
        case .down:
            guard state.visible, !state.suggestions.isEmpty else { return .pass }
            state.highlight = min(state.suggestions.count - 1, state.highlight + 1)
            return .consume
        case .backspace:
            if !state.buffer.isEmpty {
                state.buffer.removeLast()
            }
            refresh(snippets: snippets, prefix: prefix, suggestionsEnabled: suggestionsEnabled, limit: limit)
            return .pass
        case .expand:
            return expand(snippets: snippets, prefix: prefix)
        case .character(let character):
            state.buffer.append(character)
            if state.buffer.count > 300 {
                state.buffer.removeFirst(state.buffer.count - 300)
            }
            refresh(snippets: snippets, prefix: prefix, suggestionsEnabled: suggestionsEnabled, limit: limit)
            return .pass
        }
    }

    mutating func choose(index: Int, prefix: String) -> TypingCommand? {
        guard state.suggestions.indices.contains(index) else { return nil }
        let snippet = state.suggestions[index]
        let count = activeToken(prefix: prefix)?.count ?? prefix.count + snippet.trigger.count
        clear()
        return .expand(deleteCount: count, snippetID: snippet.id)
    }

    mutating func clear() {
        state = TypingState()
    }

    private mutating func expand(snippets: [Snippet], prefix: String) -> TypingCommand {
        if state.visible, state.suggestions.indices.contains(state.highlight) {
            let snippet = state.suggestions[state.highlight]
            let count = activeToken(prefix: prefix)?.count ?? prefix.count + snippet.trigger.count
            clear()
            return .expand(deleteCount: count, snippetID: snippet.id)
        }
        if let token = activeToken(prefix: prefix) {
            let query = String(token.dropFirst(prefix.count))
            if let snippet = snippets.first(where: { $0.trigger.compare(query, options: .caseInsensitive) == .orderedSame }) {
                let count = token.count
                clear()
                return .expand(deleteCount: count, snippetID: snippet.id)
            }
        }
        return .pass
    }

    private mutating func refresh(snippets: [Snippet], prefix: String, suggestionsEnabled: Bool, limit: Int) {
        guard suggestionsEnabled, let token = activeToken(prefix: prefix) else {
            state.suggestions = []
            state.visible = false
            state.highlight = 0
            return
        }
        let query = String(token.dropFirst(prefix.count))
        let matches = FuzzyMatcher.suggestions(snippets: snippets, query: query, limit: limit)
        state.suggestions = matches
        state.visible = !matches.isEmpty
        if let exact = matches.firstIndex(where: { $0.trigger.compare(query, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
            state.highlight = exact
        } else {
            state.highlight = 0
        }
    }

    private func activeToken(prefix: String) -> String? {
        guard !prefix.isEmpty, let range = state.buffer.range(of: prefix, options: .backwards) else { return nil }
        let token = state.buffer[range.lowerBound...]
        let typed = token.dropFirst(prefix.count)
        if typed.contains(where: { $0.isWhitespace || $0.isNewline }) { return nil }
        return String(token)
    }
}
