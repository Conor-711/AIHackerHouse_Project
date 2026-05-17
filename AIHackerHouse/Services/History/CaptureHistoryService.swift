import Foundation

final class CaptureHistoryService {
    static let shared = CaptureHistoryService()

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    private init() {
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    func loadItems() throws -> [CaptureHistoryItem] {
        let url = try historyURL()
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try decoder.decode([CaptureHistoryItem].self, from: data)
    }

    func save(jpegData: Data, analysis: VisionAnalysis) throws -> CaptureHistoryItem {
        let dataDirectory = try LocalConfigService.shared.dataDirectoryURL()
        let imageDirectory = dataDirectory.appendingPathComponent("Screenshots")
        try FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        let screenshotFilename = "\(analysis.id.uuidString).jpg"
        let imageURL = imageDirectory.appendingPathComponent(screenshotFilename)
        try jpegData.write(to: imageURL, options: .atomic)
        let item = CaptureHistoryItem(id: analysis.id, createdAt: analysis.createdAt, screenshotFilename: screenshotFilename, analysis: analysis)
        var items = try loadItems()
        items.insert(item, at: 0)
        let historyData = try encoder.encode(items)
        try historyData.write(to: historyURL(), options: .atomic)
        return item
    }

    func screenshotURL(for item: CaptureHistoryItem) throws -> URL {
        try screenshotsDirectoryURL().appendingPathComponent(item.screenshotFilename)
    }

    func updateAnalysis(for id: UUID, mutate: (inout VisionAnalysis) -> Void) throws -> CaptureHistoryItem? {
        var items = try loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        mutate(&items[index].analysis)
        try saveItems(items)
        return items[index]
    }

    func deleteItem(id: UUID) throws -> Bool {
        var items = try loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        let item = items.remove(at: index)
        let imageURL = try screenshotURL(for: item)
        if FileManager.default.fileExists(atPath: imageURL.path) {
            try FileManager.default.removeItem(at: imageURL)
        }
        try saveItems(items)
        return true
    }

    private func screenshotsDirectoryURL() throws -> URL {
        try LocalConfigService.shared.dataDirectoryURL().appendingPathComponent("Screenshots")
    }

    private func historyURL() throws -> URL {
        try LocalConfigService.shared.dataDirectoryURL().appendingPathComponent("history.json")
    }

    private func saveItems(_ items: [CaptureHistoryItem]) throws {
        let historyData = try encoder.encode(items)
        try historyData.write(to: historyURL(), options: .atomic)
    }
}
