import AppKit
import Combine
import Foundation

enum AgentExportFormat: String, CaseIterable, Identifiable, Equatable {
    case notebookLM
    case obsidian

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notebookLM:
            return "NotebookLM"
        case .obsidian:
            return "Obsidian"
        }
    }
}

struct AgentExportCandidate: Identifiable, Equatable {
    var id: UUID
    var item: CaptureHistoryItem
    var reason: String
    var relevance: Double
}

struct AgentExportPreview: Identifiable, Equatable {
    var id = UUID()
    var topic: String
    var format: AgentExportFormat
    var candidates: [AgentExportCandidate]
    var createdAt = Date()
}

@MainActor
final class AgentExportService: ObservableObject {
    static let shared = AgentExportService()

    @Published var notebookTopic = ""
    @Published var obsidianTopic = ""
    @Published var notebookPreview: AgentExportPreview?
    @Published var obsidianPreview: AgentExportPreview?
    @Published var notebookStatusText = "等待输入导出主题"
    @Published var obsidianStatusText = "等待输入导出主题"
    @Published var isPreviewingNotebook = false
    @Published var isPreviewingObsidian = false
    @Published var isExportingNotebook = false
    @Published var isExportingObsidian = false

    private init() {}

    func buildPreview(format: AgentExportFormat) async {
        let topic = topicText(for: format).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !topic.isEmpty else {
            setStatus("请输入导出主题", for: format)
            return
        }
        setPreviewing(true, for: format)
        setStatus("AI 正在筛选历史截屏分析", for: format)
        defer { setPreviewing(false, for: format) }

        do {
            let items = try CaptureHistoryService.shared.loadItems()
            guard !items.isEmpty else {
                setPreview(AgentExportPreview(topic: topic, format: format, candidates: []), for: format)
                setStatus("暂无历史截屏分析可导出", for: format)
                return
            }
            let config = try LocalConfigService.shared.loadConfig()
            let candidates = try await semanticSelect(topic: topic, items: items, config: config)
            setPreview(AgentExportPreview(topic: topic, format: format, candidates: candidates), for: format)
            setStatus("已筛选出 \(candidates.count) 条匹配分析", for: format)
        } catch {
            setStatus("筛选失败：\(error.localizedDescription)", for: format)
        }
    }

    func export(format: AgentExportFormat) {
        guard let preview = preview(for: format) else {
            setStatus("请先生成预览", for: format)
            return
        }
        guard !preview.candidates.isEmpty else {
            setStatus("没有可导出的匹配结果", for: format)
            return
        }
        guard let directory = chooseExportDirectory() else {
            setStatus("已取消选择目录", for: format)
            return
        }
        setExporting(true, for: format)
        defer { setExporting(false, for: format) }

        do {
            let url: URL
            switch format {
            case .notebookLM:
                url = try writeNotebookLM(preview: preview, to: directory)
            case .obsidian:
                url = try writeObsidian(preview: preview, to: directory)
            }
            NSWorkspace.shared.activateFileViewerSelecting([url])
            setStatus("导出完成：\(url.path)", for: format)
        } catch {
            setStatus("导出失败：\(error.localizedDescription)", for: format)
        }
    }

    private func semanticSelect(topic: String, items: [CaptureHistoryItem], config: AppConfig) async throws -> [AgentExportCandidate] {
        let endpoint = try endpointURL(from: config.dashScopeBaseURL)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.dashScopeAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 90
        request.httpBody = try JSONSerialization.data(withJSONObject: selectionRequestBody(topic: topic, items: items, model: config.qwenVisionModel))

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AgentExportError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AgentExportError.httpError(http.statusCode, body)
        }
        let selected = try parseSelection(from: data)
        return selected.compactMap { selection in
            guard let item = items.first(where: { $0.id.uuidString == selection.id }) else { return nil }
            return AgentExportCandidate(id: item.id, item: item, reason: selection.reason, relevance: selection.relevance)
        }.sorted { $0.relevance > $1.relevance }
    }

    private func selectionRequestBody(topic: String, items: [CaptureHistoryItem], model: String) -> [String: Any] {
        let source: [[String: Any]] = items.map { item in
            [
                "id": item.id.uuidString,
                "createdAt": ISO8601DateFormatter().string(from: item.createdAt),
                "title": item.analysis.title,
                "summary": item.analysis.summary,
                "webURL": item.analysis.webURL as Any? ?? NSNull(),
                "tags": item.analysis.tags,
                "actions": item.analysis.actions,
                "userRemark": item.analysis.userRemark
            ]
        }
        return [
            "model": model,
            "messages": [
                [
                    "role": "system",
                    "content": "你是 AIHackerHouse 的导出筛选 Agent。根据用户主题，从历史截图分析中做语义相关性筛选。只返回严格 JSON，不要 markdown。"
                ],
                [
                    "role": "user",
                    "content": "主题：\(topic)\n\n历史截图分析 JSON：\n\(jsonString(source))\n\n返回格式：{\"items\":[{\"id\":\"UUID\",\"reason\":\"中文说明为什么相关\",\"relevance\":0.0到1.0}]}。只保留真正相关的内容，按相关度排序。"
                ]
            ],
            "temperature": 0.15
        ]
    }

    private func parseSelection(from data: Data) throws -> [SelectionItem] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = root?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        guard let content = message?["content"] as? String else {
            throw AgentExportError.invalidResponse
        }
        let jsonText = content
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let jsonData = jsonText.data(using: .utf8) else {
            throw AgentExportError.invalidResponse
        }
        let decoded = try JSONDecoder().decode(SelectionResponse.self, from: jsonData)
        return decoded.items
    }

    private func writeNotebookLM(preview: AgentExportPreview, to directory: URL) throws -> URL {
        let filename = "NotebookLM-\(safeFileName(preview.topic)).md"
        let fileURL = directory.appendingPathComponent(filename)
        try notebookLMMarkdown(for: preview).write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    private func writeObsidian(preview: AgentExportPreview, to directory: URL) throws -> URL {
        let folderURL = directory.appendingPathComponent("Obsidian-\(safeFileName(preview.topic))", isDirectory: true)
        let capturesURL = folderURL.appendingPathComponent("Captures", isDirectory: true)
        let topicsURL = folderURL.appendingPathComponent("Topics", isDirectory: true)
        let tagsURL = folderURL.appendingPathComponent("Tags", isDirectory: true)
        let conceptsURL = folderURL.appendingPathComponent("Concepts", isDirectory: true)
        try FileManager.default.createDirectory(at: capturesURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: topicsURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: tagsURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: conceptsURL, withIntermediateDirectories: true)
        let indexURL = folderURL.appendingPathComponent("\(safeFileName(preview.topic)).md")
        try obsidianIndexMarkdown(for: preview).write(to: indexURL, atomically: true, encoding: .utf8)
        try obsidianTopicMarkdown(for: preview).write(to: topicsURL.appendingPathComponent("\(safeFileName(preview.topic)).md"), atomically: true, encoding: .utf8)
        for tag in obsidianTags(from: preview) {
            try obsidianTagMarkdown(tag: tag, preview: preview).write(to: tagsURL.appendingPathComponent("\(safeFileName(tag)).md"), atomically: true, encoding: .utf8)
        }
        for concept in obsidianConcepts(from: preview) {
            try obsidianConceptMarkdown(concept: concept, preview: preview).write(to: conceptsURL.appendingPathComponent("\(safeFileName(concept)).md"), atomically: true, encoding: .utf8)
        }
        for candidate in preview.candidates {
            let noteURL = capturesURL.appendingPathComponent("\(obsidianCaptureNoteName(candidate)).md")
            try obsidianCaptureMarkdown(for: candidate, preview: preview).write(to: noteURL, atomically: true, encoding: .utf8)
        }
        return folderURL
    }

    private func notebookLMMarkdown(for preview: AgentExportPreview) -> String {
        let body = preview.candidates.enumerated().map { index, candidate in
            let item = candidate.item
            return """
            ## Source \(index + 1): \(item.analysis.title)

            Source ID: \(item.id.uuidString)
            Created At: \(item.createdAt.formatted(date: .complete, time: .shortened))
            Relevance: \(String(format: "%.2f", candidate.relevance))
            Selection Reason: \(candidate.reason)
            Web URL: \(item.analysis.webURL ?? "None")
            User Remark: \(item.analysis.userRemark.isEmpty ? "None" : item.analysis.userRemark)

            Summary:
            \(item.analysis.summary)

            Tags:
            \(item.analysis.tags.map { "- \($0)" }.joined(separator: "\n"))

            Suggested Actions:
            \(item.analysis.actions.map { "- \($0)" }.joined(separator: "\n"))
            """
        }.joined(separator: "\n\n---\n\n")
        return """
        # AIHackerHouse NotebookLM Source Pack: \(preview.topic)

        This file is a curated source pack generated from local screenshot analyses. It is optimized as a single NotebookLM source: each section preserves source identity, timestamp, relevance, summary, tags, and suggested actions.

        Generated At: \(preview.createdAt.formatted(date: .complete, time: .shortened))
        Matched Sources: \(preview.candidates.count)

        ---

        \(body)
        """
    }

    private func obsidianIndexMarkdown(for preview: AgentExportPreview) -> String {
        let links = preview.candidates.map { candidate in
            "- [[Captures/\(obsidianCaptureNoteName(candidate))|\(candidate.item.analysis.title)]] — \(candidate.reason)"
        }.joined(separator: "\n")
        let tagLinks = obsidianTags(from: preview).map {
            "[[Tags/\(safeFileName($0))|\($0)]]"
        }.joined(separator: " · ")
        let conceptLinks = obsidianConcepts(from: preview).map {
            "[[Concepts/\(safeFileName($0))|\($0)]]"
        }.joined(separator: "\n")
        return """
        ---
        topic: "\(preview.topic)"
        source: AIHackerHouse
        type: export-index
        generated_at: "\(ISO8601DateFormatter().string(from: preview.createdAt))"
        ---

        # \(preview.topic)

        Topic Hub: [[Topics/\(safeFileName(preview.topic))]]

        ## Linked Captures

        \(links)

        ## Tag Graph

        \(tagLinks)

        ## Concept Graph

        \(conceptLinks)

        ## Tags

        #AIHackerHouse #Notebook #ScreenshotAnalysis
        """
    }

    private func obsidianTopicMarkdown(for preview: AgentExportPreview) -> String {
        let captureLinks = preview.candidates.map {
            "- [[Captures/\(obsidianCaptureNoteName($0))|\($0.item.analysis.title)]]"
        }.joined(separator: "\n")
        let tagLinks = obsidianTags(from: preview).map {
            "- [[Tags/\(safeFileName($0))|\($0)]]"
        }.joined(separator: "\n")
        let conceptLinks = obsidianConcepts(from: preview).map {
            "- [[Concepts/\(safeFileName($0))|\($0)]]"
        }.joined(separator: "\n")
        return """
        ---
        topic: "\(preview.topic)"
        source: AIHackerHouse
        type: topic-hub
        ---

        # \(preview.topic)

        Backlink: [[\(safeFileName(preview.topic))]]

        ## Capture Network

        \(captureLinks)

        ## Tags

        \(tagLinks)

        ## Concepts

        \(conceptLinks)
        """
    }

    private func obsidianTagMarkdown(tag: String, preview: AgentExportPreview) -> String {
        let related = preview.candidates.filter { $0.item.analysis.tags.contains(tag) }
        let captures = related.map {
            "- [[Captures/\(obsidianCaptureNoteName($0))|\($0.item.analysis.title)]]"
        }.joined(separator: "\n")
        let coTags = Array(Set(related.flatMap(\.item.analysis.tags).filter { $0 != tag })).sorted().map {
            "- [[Tags/\(safeFileName($0))|\($0)]]"
        }.joined(separator: "\n")
        return """
        ---
        tag: "\(tag)"
        source: AIHackerHouse
        type: tag-node
        ---

        # \(tag)

        Topic: [[Topics/\(safeFileName(preview.topic))]]

        ## Captures

        \(captures)

        ## Related Tags

        \(coTags)
        """
    }

    private func obsidianConceptMarkdown(concept: String, preview: AgentExportPreview) -> String {
        let related = preview.candidates.filter { candidate in
            let text = "\(candidate.item.analysis.title) \(candidate.item.analysis.summary) \(candidate.item.analysis.tags.joined(separator: " ")) \(candidate.item.analysis.actions.joined(separator: " ")) \(preview.topic)"
            return text.localizedCaseInsensitiveContains(concept)
        }
        let captures = related.map {
            "- [[Captures/\(obsidianCaptureNoteName($0))|\($0.item.analysis.title)]]"
        }.joined(separator: "\n")
        let tags = Array(Set(related.flatMap(\.item.analysis.tags))).sorted().map {
            "- [[Tags/\(safeFileName($0))|\($0)]]"
        }.joined(separator: "\n")
        return """
        ---
        concept: "\(concept)"
        source: AIHackerHouse
        type: concept-node
        ---

        # \(concept)

        Topic: [[Topics/\(safeFileName(preview.topic))]]

        ## Related Captures

        \(captures)

        ## Related Tags

        \(tags)
        """
    }

    private func obsidianCaptureMarkdown(for candidate: AgentExportCandidate, preview: AgentExportPreview) -> String {
        let item = candidate.item
        let tagLinks = item.analysis.tags.map {
            "[[Tags/\(safeFileName($0))|\($0)]]"
        }.joined(separator: " · ")
        let conceptLinks = obsidianConcepts(for: candidate, topic: preview.topic).map {
            "[[Concepts/\(safeFileName($0))|\($0)]]"
        }.joined(separator: " · ")
        let relatedLinks = relatedCandidates(for: candidate, in: preview).map {
            "- [[Captures/\(obsidianCaptureNoteName($0))|\($0.item.analysis.title)]]"
        }.joined(separator: "\n")
        return """
        ---
        id: "\(item.id.uuidString)"
        topic: "\(preview.topic)"
        source: AIHackerHouse
        type: screenshot-analysis
        created_at: "\(ISO8601DateFormatter().string(from: item.createdAt))"
        relevance: \(String(format: "%.2f", candidate.relevance))
        tags: [\(item.analysis.tags.map { "\"\($0)\"" }.joined(separator: ", "))]
        ---

        # \(item.analysis.title)

        Parent Topic: [[Topics/\(safeFileName(preview.topic))]]

        Export Index: [[\(safeFileName(preview.topic))]]

        ## Why This Matches

        \(candidate.reason)

        ## Summary

        \(item.analysis.summary)

        ## Web URL

        \(item.analysis.webURL.map { "[\($0)](\($0))" } ?? "None")

        ## User Remark

        \(item.analysis.userRemark.isEmpty ? "None" : item.analysis.userRemark)

        ## Actions

        \(item.analysis.actions.map { "- [ ] \($0)" }.joined(separator: "\n"))

        ## Graph Links

        Tags: \(tagLinks.isEmpty ? "None" : tagLinks)

        Concepts: \(conceptLinks.isEmpty ? "None" : conceptLinks)

        ## Related Captures

        \(relatedLinks.isEmpty ? "None" : relatedLinks)

        ## Obsidian Tags

        \(item.analysis.tags.map { "#\($0.replacingOccurrences(of: " ", with: "_"))" }.joined(separator: " "))
        """
    }

    private func chooseExportDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "选择导出目录"
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func topicText(for format: AgentExportFormat) -> String {
        switch format {
        case .notebookLM:
            return notebookTopic
        case .obsidian:
            return obsidianTopic
        }
    }

    private func preview(for format: AgentExportFormat) -> AgentExportPreview? {
        switch format {
        case .notebookLM:
            return notebookPreview
        case .obsidian:
            return obsidianPreview
        }
    }

    private func setPreview(_ preview: AgentExportPreview, for format: AgentExportFormat) {
        switch format {
        case .notebookLM:
            notebookPreview = preview
        case .obsidian:
            obsidianPreview = preview
        }
    }

    private func setStatus(_ text: String, for format: AgentExportFormat) {
        switch format {
        case .notebookLM:
            notebookStatusText = text
        case .obsidian:
            obsidianStatusText = text
        }
    }

    private func setPreviewing(_ value: Bool, for format: AgentExportFormat) {
        switch format {
        case .notebookLM:
            isPreviewingNotebook = value
        case .obsidian:
            isPreviewingObsidian = value
        }
    }

    private func setExporting(_ value: Bool, for format: AgentExportFormat) {
        switch format {
        case .notebookLM:
            isExportingNotebook = value
        case .obsidian:
            isExportingObsidian = value
        }
    }

    private func endpointURL(from baseURL: String) throws -> URL {
        let trimmed = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: trimmed + "/chat/completions") else {
            throw AgentExportError.invalidEndpoint
        }
        return url
    }

    private func jsonString(_ value: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    private func safeFileName(_ text: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = text.components(separatedBy: invalid).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Export" : cleaned
    }

    private func obsidianCaptureNoteName(_ candidate: AgentExportCandidate) -> String {
        "\(safeFileName(candidate.item.analysis.title))-\(candidate.item.id.uuidString.prefix(8))"
    }

    private func obsidianTags(from preview: AgentExportPreview) -> [String] {
        Array(Set(preview.candidates.flatMap(\.item.analysis.tags)))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .sorted()
    }

    private func obsidianConcepts(from preview: AgentExportPreview) -> [String] {
        let topicWords = conceptTokens(from: preview.topic)
        let candidateWords = preview.candidates.flatMap { candidate in
            obsidianConcepts(for: candidate, topic: preview.topic)
        }
        return Array(Set(topicWords + candidateWords)).sorted()
    }

    private func obsidianConcepts(for candidate: AgentExportCandidate, topic: String) -> [String] {
        let text = [
            topic,
            candidate.item.analysis.title,
            candidate.item.analysis.summary,
            candidate.item.analysis.tags.joined(separator: " "),
            candidate.item.analysis.actions.joined(separator: " ")
        ].joined(separator: " ")
        return Array(Set(conceptTokens(from: text))).sorted()
    }

    private func conceptTokens(from text: String) -> [String] {
        let separators = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        let tokens = text.components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { token in
                guard token.count >= 2, token.count <= 24 else { return false }
                return !["none", "null", "true", "false", "and", "the", "with", "this", "that"].contains(token.lowercased())
            }
        let endIndex = min(24, tokens.count)
        return Array(tokens[0..<endIndex])
    }

    private func relatedCandidates(for candidate: AgentExportCandidate, in preview: AgentExportPreview) -> [AgentExportCandidate] {
        let baseTags = Set(candidate.item.analysis.tags)
        let baseConcepts = Set(obsidianConcepts(for: candidate, topic: preview.topic))
        return preview.candidates
            .filter { $0.id != candidate.id }
            .map { other in
                let sharedTags = baseTags.intersection(Set(other.item.analysis.tags)).count
                let sharedConcepts = baseConcepts.intersection(Set(obsidianConcepts(for: other, topic: preview.topic))).count
                return (other, sharedTags + sharedConcepts)
            }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(5)
            .map(\.0)
    }

    private struct SelectionResponse: Codable {
        var items: [SelectionItem]
    }

    private struct SelectionItem: Codable {
        var id: String
        var reason: String
        var relevance: Double
    }

    enum AgentExportError: LocalizedError {
        case invalidEndpoint
        case invalidResponse
        case httpError(Int, String)

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint:
                return "Invalid export endpoint"
            case .invalidResponse:
                return "Invalid export selection response"
            case .httpError(let code, let body):
                return "Export selection request failed with HTTP \(code): \(body)"
            }
        }
    }
}
