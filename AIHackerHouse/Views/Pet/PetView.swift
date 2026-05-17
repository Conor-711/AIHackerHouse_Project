import AppKit
import SwiftUI

// Sprite name mapping shared with PetWebView. Pure logic — no SwiftUI rendering.
enum PetSpriteMapping {
    static func svgName(for mode: PetDisplayMode, mood: PetMood) -> String {
        switch mode {
        case .silent:
            return mood == .error ? "clawd-mini-peek" : "clawd-mini-idle"
        case .transitioning:
            return mood == .idle ? "clawd-mini-enter" : "clawd-wake"
        case .active:
            switch mood {
            case .idle: return "clawd-idle-follow"
            case .capturing: return "clawd-wake"
            case .waiting: return "clawd-idle-yawn"
            case .thinking: return "clawd-idle-doze"
            case .happy: return "clawd-happy"
            case .error: return "clawd-react-drag"
            }
        }
    }
}

enum PetSVGLoader {
    static func contents(for name: String) -> String? {
        for url in candidateURLs(for: name) {
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                return content
            }
        }
        return nil
    }

    private static func candidateURLs(for name: String) -> [URL] {
        var urls: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            urls.append(resourceURL.appendingPathComponent("Assets/Pet/svg/\(name).svg"))
            urls.append(resourceURL.appendingPathComponent("Pet/svg/\(name).svg"))
        }
        urls.append(URL(fileURLWithPath: "/Users/windz7z/Desktop/AIHackerHouse/AIHackerHouse/Assets/Pet/svg/\(name).svg"))
        urls.append(URL(fileURLWithPath: "/Users/windz7z/Desktop/S/S/Assets/Pet/svg/\(name).svg"))
        return urls
    }
}
