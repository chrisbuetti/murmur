import Foundation

// Turns raw whisper output into polished text. Three tiers:
//   - rules: fast, offline regex cleanup (filler words, doubled words, spacing)
//   - localLLM: sends the text to Ollama running on localhost for a real rewrite
//   - cloudAPI: optional OpenAI or Anthropic call if the user supplied a key
// The rules pass always runs first as a cheap baseline.

struct CleanupService {
    var mode: CleanupMode
    var tone: TonePreset
    var ollamaModel: String
    var cloudProvider: String
    var vocabulary: [String]

    func clean(_ raw: String) async -> String {
        let base = Self.rulesCleanup(raw)
        switch mode {
        case .off:
            return raw
        case .rules:
            return base
        case .localLLM:
            return (try? await ollamaRewrite(base)) ?? base
        case .cloudAPI:
            return (try? await cloudRewrite(base)) ?? base
        }
    }

    // MARK: Rules

    static func rulesCleanup(_ text: String) -> String {
        var s = text

        // Strip common filler words when they stand alone.
        let fillers = ["um", "uh", "erm", "uhh", "umm", "hmm", "like,", "you know,"]
        for f in fillers {
            s = s.replacingOccurrences(
                of: "\\b\(NSRegularExpression.escapedPattern(for: f))\\b",
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }

        // Collapse immediate doubled words ("the the" -> "the").
        s = s.replacingOccurrences(
            of: "\\b(\\w+)(\\s+\\1\\b)+",
            with: "$1",
            options: [.regularExpression, .caseInsensitive]
        )

        // Normalize whitespace and stray spaces before punctuation.
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+([.,!?;:])", with: "$1", options: .regularExpression)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)

        // Capitalize the first letter.
        if let first = s.first {
            s.replaceSubrange(s.startIndex...s.startIndex, with: String(first).uppercased())
        }
        return s
    }

    // MARK: Local LLM (Ollama)

    private func ollamaRewrite(_ text: String) async throws -> String {
        let url = URL(string: "http://localhost:11434/api/generate")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 30

        let body: [String: Any] = [
            "model": ollamaModel,
            "prompt": prompt(for: text),
            "stream": false,
            "options": ["temperature": 0.2]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let response = (json?["response"] as? String) ?? text
        return response.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Cloud API (optional, bring your own key)

    private func cloudRewrite(_ text: String) async throws -> String {
        guard let key = KeychainStore.apiKey(for: cloudProvider), !key.isEmpty else {
            return text
        }
        if cloudProvider == "anthropic" {
            return try await anthropic(text, key: key)
        }
        return try await openAI(text, key: key)
    }

    private func openAI(_ text: String, key: String) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let body: [String: Any] = [
            "model": "gpt-4o-mini",
            "temperature": 0.2,
            "messages": [
                ["role": "system", "content": prompt(for: "")],
                ["role": "user", "content": text]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await URLSession.shared.data(for: req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?["choices"] as? [[String: Any]]
        let msg = choices?.first?["message"] as? [String: Any]
        return (msg?["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? text
    }

    private func anthropic(_ text: String, key: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        let body: [String: Any] = [
            "model": "claude-3-5-haiku-latest",
            "max_tokens": 1024,
            "system": prompt(for: ""),
            "messages": [["role": "user", "content": text]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await URLSession.shared.data(for: req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let content = json?["content"] as? [[String: Any]]
        return (content?.first?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? text
    }

    // MARK: Prompt

    private func prompt(for text: String) -> String {
        let toneLine: String
        switch tone {
        case .raw: toneLine = "Keep the wording as close to the original as possible."
        case .casual: toneLine = "Use a natural, casual tone."
        case .formal: toneLine = "Use a clear, professional tone."
        }
        var p = """
        You clean up dictated speech into written text. Remove filler words and \
        false starts, fix grammar and punctuation, and keep the meaning exactly. \
        Do not add new information. Do not answer questions in the text, just \
        transcribe and clean it. \(toneLine) Return only the cleaned text.
        """
        if !vocabulary.isEmpty {
            p += " Spell these terms correctly if they appear: \(vocabulary.joined(separator: ", "))."
        }
        if !text.isEmpty {
            p += "\n\nText:\n\(text)"
        }
        return p
    }
}
