import Foundation

struct CaptureAssociationService {
    static let shared = CaptureAssociationService()

    func note(for newItem: CaptureHistoryItem, previousItems: [CaptureHistoryItem]) -> String {
        let candidates = previousItems
            .filter { $0.id != newItem.id }
            .compactMap { item -> CaptureAssociationCandidate? in
                let result = associationResult(newAnalysis: newItem.analysis, oldAnalysis: item.analysis)
                guard result.score > 0 else { return nil }
                return CaptureAssociationCandidate(item: item, score: result.score, reasons: result.reasons)
            }
            .sorted { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.item.createdAt > rhs.item.createdAt
                }
                return lhs.score > rhs.score
            }

        guard let best = candidates.first else {
            return fallbackNote(for: newItem.analysis)
        }
        let ideas = divergentIdeas(newAnalysis: newItem.analysis, oldAnalysis: best.item.analysis, reasons: best.reasons)
        let reasonLine = best.reasons.prefix(2).joined(separator: " · ")
        let ideaLines = ideas.prefix(2).map { "· \($0)" }.joined(separator: "\n")
        return """
        🔗 截屏联想

        关联：\(best.item.analysis.title)
        触发：\(reasonLine)

        发散：
        \(ideaLines)
        """
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func fallbackNote(for analysis: VisionAnalysis) -> String {
        let tags = analysis.tags.prefix(2).map { "#\($0)" }.joined(separator: " ")
        let action = analysis.actions.first.map { "\n下一步：\(shortened($0, maxLength: 32))" } ?? ""
        return """
        ✨ 新截屏已保存

        \(shortened(analysis.title, maxLength: 24))
        \(tags.isEmpty ? "暂无历史强关联" : tags)\(action)
        """
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func associationResult(newAnalysis: VisionAnalysis, oldAnalysis: VisionAnalysis) -> CaptureAssociationResult {
        var score = 0
        var reasons: [String] = []

        let sharedTags = orderedIntersection(newAnalysis.tags, oldAnalysis.tags)
        if !sharedTags.isEmpty {
            score += sharedTags.count * 3
            reasons.append(sharedTags.prefix(2).map { "#\($0)" }.joined(separator: " "))
        }

        if let newHost = host(from: newAnalysis.webURL), let oldHost = host(from: oldAnalysis.webURL), newHost == oldHost {
            score += 4
            reasons.append("同站点 \(newHost)")
        }

        let sharedKeywords = orderedIntersection(keywords(from: newAnalysis), keywords(from: oldAnalysis))
        if !sharedKeywords.isEmpty {
            score += min(sharedKeywords.count, 3)
            if reasons.count < 2 {
                reasons.append(sharedKeywords.prefix(2).joined(separator: " / "))
            }
        }

        return CaptureAssociationResult(score: score, reasons: reasons)
    }

    private func divergentIdeas(newAnalysis: VisionAnalysis, oldAnalysis: VisionAnalysis, reasons: [String]) -> [String] {
        var ideas: [String] = []
        if !reasons.isEmpty {
            ideas.append("把这次内容接到「\(oldAnalysis.title)」后面")
        }
        if let action = newAnalysis.actions.first ?? oldAnalysis.actions.first {
            ideas.append(shortened(action, maxLength: 34))
        }
        if let tag = orderedIntersection(newAnalysis.tags, oldAnalysis.tags).first {
            ideas.append("围绕 #\(tag) 做一页主题整理")
        }
        if ideas.isEmpty {
            ideas.append("回看两张截图的共同问题")
        }
        return unique(ideas).map { shortened($0, maxLength: 38) }
    }

    private func keywords(from analysis: VisionAnalysis) -> [String] {
        let text = [analysis.title, analysis.summary, analysis.userRemark, analysis.actions.joined(separator: " ")]
            .joined(separator: " ")
            .lowercased()
        let separators = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "#_-./")).inverted
        return unique(text.components(separatedBy: separators).filter { token in
            token.count >= 2 && !stopWords.contains(token)
        })
    }

    private func orderedIntersection(_ lhs: [String], _ rhs: [String]) -> [String] {
        let rhsSet = Set(rhs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        return unique(lhs.compactMap { value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, rhsSet.contains(trimmed.lowercased()) else { return nil }
            return trimmed
        })
    }

    private func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { value in
            let key = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !key.isEmpty, !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
    }

    private func host(from webURL: String?) -> String? {
        guard let webURL, let url = URL(string: webURL), let host = url.host else { return nil }
        return host.replacingOccurrences(of: "www.", with: "")
    }

    private func shortened(_ text: String, maxLength: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        return String(trimmed.prefix(maxLength - 1)) + "…"
    }

    private var stopWords: Set<String> {
        ["and", "the", "for", "with", "this", "that", "http", "https", "www", "com"]
    }
}

private struct CaptureAssociationCandidate {
    var item: CaptureHistoryItem
    var score: Int
    var reasons: [String]
}

private struct CaptureAssociationResult {
    var score: Int
    var reasons: [String]
}
