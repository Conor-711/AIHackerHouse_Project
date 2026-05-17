import SwiftUI

struct CaptureResultView: View {
    let analysis: VisionAnalysis

    private let ink = Color(red: 0.08, green: 0.08, blue: 0.08)
    private let accent = Color(red: 0.91, green: 1.0, blue: 0.24)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(analysis.title)
                .font(.system(.title3, design: .monospaced).weight(.black))
            Text(analysis.summary)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
            if !analysis.tags.isEmpty {
                FlowLayout(items: analysis.tags) { tag in
                    Text(tag)
                        .font(.system(.caption, design: .monospaced).weight(.black))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accent)
                        .overlay(Rectangle().stroke(ink, lineWidth: 2))
                }
            }
            if !analysis.actions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ACTION ITEMS")
                        .font(.system(.headline, design: .monospaced).weight(.black))
                    ForEach(analysis.actions, id: \.self) { action in
                        Text("- \(action)")
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FlowLayout<Data: RandomAccessCollection, Content: View>: View where Data.Element: Hashable {
    let items: Data
    let content: (Data.Element) -> Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(Array(items), id: \.self) { item in
                content(item)
            }
        }
    }
}
