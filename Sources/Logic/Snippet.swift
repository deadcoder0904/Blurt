import Foundation

struct Snippet: Codable, Identifiable, Hashable {
    var id: UUID
    var trigger: String
    var body: String

    init(id: UUID = UUID(), trigger: String, body: String) {
        self.id = id
        self.trigger = trigger
        self.body = body
    }
}

enum SnippetEditError: Error, Equatable {
    case emptyTrigger
    case duplicateTrigger
    case bodyTooLong(limit: Int)
}
