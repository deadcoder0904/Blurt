import Foundation

enum SnippetCodecError: Error, Equatable {
    case unrecognizedFormat
}

enum SnippetCodec {
    static func decode(data: Data, prefix: String) throws -> [Snippet] {
        let json = try JSONSerialization.jsonObject(with: data)
        let filePrefix = prefixFromFile(json)
        let rows = try rows(from: json)
        return rows.compactMap { snippet(from: $0, appPrefix: prefix, filePrefix: filePrefix) }
    }

    static func encode(_ snippets: [Snippet]) throws -> Data {
        let payload: [String: Any] = [
            "snippets": snippets.map { snippet in
                [
                    "trigger": snippet.trigger,
                    "body": snippet.body
                ]
            }
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }

    private static func prefixFromFile(_ json: Any) -> String? {
        guard let object = json as? [String: Any],
              let settings = object["settings"] as? [String: Any],
              let prefix = settings["triggerPrefix"] as? String,
              !prefix.isEmpty
        else { return nil }
        return prefix
    }

    private static func rows(from json: Any) throws -> [[String: Any]] {
        if let rows = json as? [[String: Any]] {
            return rows
        }
        if let object = json as? [String: Any] {
            if let rows = object["snippets"] as? [[String: Any]] {
                return rows
            }
            if object["trigger"] != nil || object["abbreviation"] != nil || object["body"] != nil || object["text"] != nil {
                return [object]
            }
        }
        throw SnippetCodecError.unrecognizedFormat
    }

    private static func snippet(from row: [String: Any], appPrefix: String, filePrefix: String?) -> Snippet? {
        guard let body = firstString(in: row, keys: ["body", "text", "content", "expansion", "snippet"]) else {
            return nil
        }
        guard let rawTrigger = firstString(in: row, keys: ["trigger", "abbreviation", "keyword", "shortcut"]) else {
            return nil
        }
        let trigger = normalizeTrigger(rawTrigger, prefixes: [filePrefix, appPrefix].compactMap { $0 })
        guard !trigger.isEmpty else { return nil }
        let id = (row["id"] as? String).flatMap(UUID.init(uuidString:)) ?? UUID()
        return Snippet(id: id, trigger: trigger, body: body)
    }

    static func normalizeTrigger(_ raw: String, prefixes: [String]) -> String {
        var trigger = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in prefixes where !prefix.isEmpty && trigger.hasPrefix(prefix) {
            trigger = String(trigger.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        return trigger
    }

    private static func firstString(in row: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = row[key] as? String {
                return value
            }
        }
        return nil
    }
}
