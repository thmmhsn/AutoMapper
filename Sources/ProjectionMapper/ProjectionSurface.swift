import Foundation
import SwiftUI

struct ProjectionSurface: Identifiable, Equatable {
    static let initialShapeSize: CGFloat = 0.24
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
    var normalizedPoints: [CGPoint]
    var imagePath: String?
    var opacity: Double
    var colorIndex: Int

    init(
        id: UUID = UUID(),
        name: String,
        normalizedPoints: [CGPoint],
        imagePath: String? = nil,
        opacity: Double = 1,
        colorIndex: Int
    ) {
        self.id = id
        self.name = name
        self.normalizedPoints = Self.clampedPoints(normalizedPoints)
        self.imagePath = imagePath
        self.opacity = opacity
        self.colorIndex = colorIndex
    }

    init(
        id: UUID = UUID(),
        name: String,
        normalizedFrame: CGRect,
        imagePath: String? = nil,
        opacity: Double = 1,
        colorIndex: Int
    ) {
        self.init(
            id: id,
            name: name,
            normalizedPoints: Self.rectanglePoints(in: normalizedFrame),
            imagePath: imagePath,
            opacity: opacity,
            colorIndex: colorIndex
        )
    }

    var displayColor: Color {
        Self.placeholderPalette[colorIndex % Self.placeholderPalette.count]
    }

    var imageFilename: String? {
        imagePath.map { URL(fileURLWithPath: $0).lastPathComponent }
    }

    var normalizedBounds: CGRect {
        Self.bounds(for: normalizedPoints)
    }

    func points(in canvasSize: CGSize) -> [CGPoint] {
        normalizedPoints.map { point in
            CGPoint(x: point.x * canvasSize.width, y: point.y * canvasSize.height)
        }
    }

    func bounds(in canvasSize: CGSize) -> CGRect {
        Self.bounds(for: points(in: canvasSize))
    }

    func localPoints(in canvasSize: CGSize) -> [CGPoint] {
        let canvasPoints = points(in: canvasSize)
        let bounds = Self.bounds(for: canvasPoints)

        return canvasPoints.map { point in
            CGPoint(x: point.x - bounds.minX, y: point.y - bounds.minY)
        }
    }

    static func rectanglePoints(in rect: CGRect) -> [CGPoint] {
        [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY),
        ]
    }

    static func bounds(for points: [CGPoint]) -> CGRect {
        guard let firstPoint = points.first else { return .zero }

        var minX = firstPoint.x
        var maxX = firstPoint.x
        var minY = firstPoint.y
        var maxY = firstPoint.y

        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }

        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    static func clampedPoints(_ points: [CGPoint]) -> [CGPoint] {
        points.map { point in
            CGPoint(
                x: min(max(point.x, 0), 1),
                y: min(max(point.y, 0), 1)
            )
        }
    }
}
