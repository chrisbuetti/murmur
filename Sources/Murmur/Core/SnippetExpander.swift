import Foundation

// Expands spoken snippet triggers into their canned text. Runs after cleanup, just
// before the text is typed. Matching is case insensitive and whole phrase.
// Example: trigger "my email" expands to "chris@example.com".

struct SnippetExpander {
    var snippets: [Snippet]

    func expand(_ text: String) -> String {
        guard !snippets.isEmpty else { return text }
        var result = text
        for snippet in snippets where !snippet.trigger.isEmpty {
            let pattern = "\\b\(NSRegularExpression.escapedPattern(for: snippet.trigger))\\b"
            result = result.replacingOccurrences(
                of: pattern,
                with: snippet.expansion,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        return result
    }
}
