import AppKit
import Foundation

struct ImageCompressionService {
    static let shared = ImageCompressionService()

    func jpegData(from image: NSImage, maxDimension: CGFloat = 1600, compression: CGFloat = 0.76) throws -> Data {
        guard let resized = resize(image: image, maxDimension: maxDimension),
              let tiff = resized.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let data = bitmap.representation(using: .jpeg, properties: [.compressionFactor: compression]) else {
            throw CompressionError.failed
        }
        return data
    }

    func image(from cgImage: CGImage) -> NSImage {
        NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private func resize(image: NSImage, maxDimension: CGFloat) -> NSImage? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxDimension / max(size.width, size.height))
        let targetSize = NSSize(width: size.width * scale, height: size.height * scale)
        let resized = NSImage(size: targetSize)
        resized.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: targetSize), from: NSRect(origin: .zero, size: size), operation: .copy, fraction: 1)
        resized.unlockFocus()
        return resized
    }

    enum CompressionError: LocalizedError {
        case failed

        var errorDescription: String? {
            "Failed to compress screenshot"
        }
    }
}
