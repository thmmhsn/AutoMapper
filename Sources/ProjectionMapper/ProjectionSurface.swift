import Foundation
import SwiftUI

struct ProjectionSurface: Identifiable, Equatable {
    static let minimumSize: CGFloat = 0.05
    static let placeholderPalette: [Color] = [
        .orange,
        .teal,
        .pink,
        .yellow,
        .mint,
        .red,
        .blue,
    ]

    let id: UUID
    var name: String
    var normalizedFrame: CGRect
    var imagePath: String?
    var opacity: Double
    var colorIndex: Int

    init(
        id: UUID = UUID(),
        name: String,
        normalizedFrame: CGRect,
        imagePath: String? = nil,
        opacity: Double = 1,
        colorIndex: Int
    ) {
        self.id = id
        self.name = name
        self.normalizedFrame = normalizedFrame
        self.imagePath = imagePath
        self.opacity = opacity
        self.colorIndex = colorIndex
    }

    var displayColor: Color {
        Self.placeholderPalette[colorIndex % Self.placeholderPalette.count]
    }

    var imageFilename: String? {
        imagePath.map { URL(fileURLWithPath: $0).lastPathComponent }
    }

    func frame(in canvasSize: CGSize) -> CGRect {
        CGRect(
            x: normalizedFrame.minX * canvasSize.width,
            y: normalizedFrame.minY * canvasSize.height,
            width: normalizedFrame.width * canvasSize.width,
            height: normalizedFrame.height * canvasSize.height
        )
    }
}
