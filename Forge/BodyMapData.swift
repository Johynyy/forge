import SwiftUI

/// Muskelformen für das Körperbild. Die Daten stehen in BodyMap.txt
/// (aus «react-native-body-highlighter», MIT License, © 2022 ELABBASSI Hicham).
enum BodyMapData {
    struct Shape { let key: String; let points: [CGFloat] }
    static let width: CGFloat = 724
    static let height: CGFloat = 1448

    static let front: [Shape] = load(side: "front")
    static let back: [Shape] = load(side: "back")

    private static let lines: [String] = {
        guard let url = Bundle.main.url(forResource: "BodyMap", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: .newlines)
    }()

    private static func load(side: String) -> [Shape] {
        lines.compactMap { line in
            guard !line.hasPrefix("#") else { return nil }
            let parts = line.split(separator: "|", maxSplits: 2).map(String.init)
            guard parts.count == 3, parts[0] == side else { return nil }
            let nums = parts[2].split(separator: " ").compactMap { Double($0) }.map { CGFloat($0) }
            return nums.count >= 6 ? Shape(key: parts[1], points: nums) : nil
        }
    }
}
