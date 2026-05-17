import Foundation

struct QwenVisionService {
    static let shared = QwenVisionService()

    func analyze(jpegData: Data, userRemark: String, config: AppConfig) async throws -> VisionAnalysis {
        let endpoint = try endpointURL(from: config.dashScopeBaseURL)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.dashScopeAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 90
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody(jpegData: jpegData, userRemark: userRemark, model: config.qwenVisionModel))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw QwenVisionError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw QwenVisionError.httpError(http.statusCode, body)
        }
        let content = try parseContent(from: data)
        return parseAnalysis(from: content, userRemark: userRemark)
    }

    private func endpointURL(from baseURL: String) throws -> URL {
        let trimmed = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: trimmed + "/chat/completions") else {
            throw QwenVisionError.invalidEndpoint
        }
        return url
    }

    private func requestBody(jpegData: Data, userRemark: String, model: String) -> [String: Any] {
        let dataURL = "data:image/jpeg;base64,\(jpegData.base64EncodedString())"
        let prompt = """
        Analyze this macOS screenshot for a personal visual knowledge capture app. User remark: \(userRemark.isEmpty ? "none" : userRemark)

        Return strict JSON only with these keys:
        title: short title in Chinese
        summary: natural-language Chinese summary
        tags: array of short Chinese tags
        actions: array of possible next actions, can be empty
        webURL: visible webpage URL if this is web content and a URL is readable in the screenshot, otherwise null
        """
        return [
            "model": model,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": prompt],
                        ["type": "image_url", "image_url": ["url": dataURL]]
                    ]
                ]
            ],
            "temperature": 0.2
        ]
    }

    private func parseContent(from data: Data) throws -> String {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = root?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        if let content = message?["content"] as? String {
            return content
        }
        throw QwenVisionError.invalidResponse
    }

    private func parseAnalysis(from content: String, userRemark: String) -> VisionAnalysis {
        let jsonText = content
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = jsonText.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let title = parsed["title"] as? String ?? "视觉笔记"
            let summary = parsed["summary"] as? String ?? content
            let tags = parsed["tags"] as? [String] ?? []
            let actions = parsed["actions"] as? [String] ?? []
            let webURL = normalizedWebURL(from: parsed["webURL"] as? String) ?? normalizedWebURL(from: content)
            return VisionAnalysis(title: title, summary: summary, tags: tags, actions: actions, webURL: webURL, userRemark: userRemark, rawResponse: content)
        }
        return VisionAnalysis(title: "视觉笔记", summary: content, tags: [], actions: [], webURL: normalizedWebURL(from: content), userRemark: userRemark, rawResponse: content)
    }

    private func normalizedWebURL(from text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "null", trimmed.lowercased() != "none" else { return nil }
        let pattern = #"https?://[^\s"'<>()\[\]{}，。；、]+"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)),
           let range = Range(match.range, in: trimmed) {
            return String(trimmed[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)]}"))
        }
        if trimmed.contains("."),
           !trimmed.contains(" "),
           let url = URL(string: "https://\(trimmed)"),
           url.host != nil {
            return url.absoluteString
        }
        return nil
    }

    enum QwenVisionError: LocalizedError {
        case invalidEndpoint
        case invalidResponse
        case httpError(Int, String)

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint:
                return "Invalid DashScope endpoint"
            case .invalidResponse:
                return "Invalid Qwen vision response"
            case .httpError(let code, let body):
                return "Qwen vision request failed with HTTP \(code): \(body)"
            }
        }
    }
}
