import SwiftUI

struct CaptureResultView: View {
    let analysis: VisionAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(analysis.title)
                .font(.title3.bold())
            Text(analysis.summary)
                .font(.body)
                .textSelection(.enabled)
            if !analysis.tags.isEmpty {
                FlowLayout(items: analysis.tags) { tag in
                    Text(tag)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.blue.opacity(0.12), in: Capsule())
                }
            }
            if !analysis.actions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("行动项")
                        .font(.headline)
                    ForEach(analysis.actions, id: \.self) { action in
                        Text("- \(action)")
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
