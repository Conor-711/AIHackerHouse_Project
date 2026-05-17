import Foundation

enum AppLogger {
    static func info(_ message: String) {
        print("[AIHackerHouse] \(message)")
    }

    static func error(_ message: String) {
        print("[AIHackerHouse][Error] \(message)")
    }
}
