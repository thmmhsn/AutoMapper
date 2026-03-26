import AppKit
import SwiftUI

private enum EditorCanvasCoordinateSpace {
    static let name = "editor-canvas"
}

struct EditorCanvasView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        GeometryReader { geometry in
            let canvasSize = fittedCanvasSize(in: geometry.size, aspectRatio: model.referenceAspectRatio)

            ZStack {
                Color(nsColor: .underPageBackgroundColor)
                    .ignoresSafeArea()

                ZStack(alignment: .topLeading) {
                    CanvasGridView()

                    ForEach(model.surfaces) { surface in
                        EditorSurfaceView(surface: surface, canvasSize: canvasSize)
                    }
                }
                .frame(width: canvasSize.width, height: canvasSize.height)
                .background(Color.black)
                .overlay(
                    Rectangle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.24), radius: 28, x: 0, y: 18)
                .contentShape(Rectangle())
                .onTapGesture {
                    model.setSelectedSurface(nil)
                }
                .coordinateSpace(name: EditorCanvasCoordinateSpace.name)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct ProjectorCanvasView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                Color.black.ignoresSafeArea()

                ForEach(model.surfaces) { surface in
                    let bounds = surface.bounds(in: geometry.size)
                    let localPoints = surface.localPoints(in: geometry.size)

                    SurfaceContentView(surface: surface, localPoints: localPoints, showsLabel: false)
                        .frame(width: max(bounds.width, 1), height: max(bounds.height, 1))
                        .opacity(surface.opacity)
                        .position(x: bounds.midX, y: bounds.midY)
                }
            }
        }
    }
}

private struct EditorSurfaceView: View {
    @EnvironmentObject private var model: AppModel

    let surface: ProjectionSurface
    let canvasSize: CGSize

    @State private var moveStartPoints: [CGPoint]?
    @State private var pointDragStartPoints: [CGPoint]?
    @State private var activePointIndex: Int?

    private let controlPointVisualRadius: CGFloat = 7
    private let controlPointHitRadius: CGFloat = 18
    private let edgeInsertionThreshold: CGFloat = 14

    private var isSelected: Bool {
        model.selectedSurfaceID == surface.id
    }

    private var canvasBounds: CGRect {
        surface.bounds(in: canvasSize)
    }

    private var localPoints: [CGPoint] {
        surface.localPoints(in: canvasSize)
    }

    private var displayBounds: CGRect {
        CGRect(
            x: canvasBounds.minX,
            y: canvasBounds.minY,
            width: max(canvasBounds.width, 1),
            height: max(canvasBounds.height, 1)
        )
    }

    var body: some View {
        SurfaceContentView(surface: surface, localPoints: localPoints, showsLabel: true)
            .frame(width: displayBounds.width, height: displayBounds.height)
            .overlay(selectionOverlay)
            .opacity(surface.opacity)
            .position(x: displayBounds.midX, y: displayBounds.midY)
            .shadow(color: .black.opacity(0.2), radius: isSelected ? 12 : 4, x: 0, y: 5)
            .gesture(moveGesture)
            .simultaneousGesture(outlineInsertGesture)
            .onTapGesture {
                model.setSelectedSurface(surface.id)
            }
    }

    @ViewBuilder
    private var selectionOverlay: some View {
        if isSelected {
            GeometryReader { _ in
                PolygonShape(points: localPoints)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))

                ForEach(Array(localPoints.enumerated()), id: \.offset) { index, point in
                    Circle()
                        .fill(Color.white)
                        .frame(width: controlPointVisualRadius * 2, height: controlPointVisualRadius * 2)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 1))
                        .frame(width: controlPointHitRadius * 2, height: controlPointHitRadius * 2)
                        .contentShape(Rectangle())
                        .position(point)
                        .highPriorityGesture(controlPointGesture(for: index))
                }
            }
        }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(EditorCanvasCoordinateSpace.name))
            .onChanged { value in
                guard activePointIndex == nil else { return }

                if moveStartPoints == nil {
                    let localStartPoint = CGPoint(
                        x: value.startLocation.x - displayBounds.minX,
                        y: value.startLocation.y - displayBounds.minY
                    )

                    guard !isNearAnyControlPoint(localStartPoint) else { return }
                    guard isInsideMesh(localStartPoint) else { return }

                    moveStartPoints = surface.normalizedPoints
                    model.setSelectedSurface(surface.id)
                }

                guard let moveStartPoints else { return }

                let requestedOffset = CGSize(
                    width: value.translation.width / canvasSize.width,
                    height: value.translation.height / canvasSize.height
                )

                model.setPoints(for: surface.id, to: translatedPoints(moveStartPoints, by: requestedOffset))
            }
            .onEnded { _ in
                moveStartPoints = nil
            }
    }

    private var outlineInsertGesture: some Gesture {
        SpatialTapGesture(coordinateSpace: .named(EditorCanvasCoordinateSpace.name))
            .onEnded { value in
                guard isSelected else { return }

                let localPoint = CGPoint(
                    x: value.location.x - displayBounds.minX,
                    y: value.location.y - displayBounds.minY
                )

                guard !isNearAnyControlPoint(localPoint) else { return }
                guard let edgeIndex = nearestEdgeIndex(to: localPoint) else { return }

                model.insertPoint(
                    for: surface.id,
                    after: edgeIndex,
                    at: normalizedPoint(from: value.location)
                )
            }
    }

    private func controlPointGesture(for index: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(EditorCanvasCoordinateSpace.name))
            .onChanged { value in
                if activePointIndex != index || pointDragStartPoints == nil {
                    activePointIndex = index
                    pointDragStartPoints = surface.normalizedPoints
                    moveStartPoints = nil
                    model.setSelectedSurface(surface.id)
                }

                guard var pointDragStartPoints else { return }

                pointDragStartPoints[index] = normalizedPoint(from: value.location)
                model.setPoints(for: surface.id, to: pointDragStartPoints)
            }
            .onEnded { _ in
                pointDragStartPoints = nil
                activePointIndex = nil
            }
    }

    private func translatedPoints(_ points: [CGPoint], by requestedOffset: CGSize) -> [CGPoint] {
        let bounds = ProjectionSurface.bounds(for: points)
        let clampedOffset = CGSize(
            width: min(max(requestedOffset.width, -bounds.minX), 1 - bounds.maxX),
            height: min(max(requestedOffset.height, -bounds.minY), 1 - bounds.maxY)
        )

        return points.map { point in
            CGPoint(x: point.x + clampedOffset.width, y: point.y + clampedOffset.height)
        }
    }

    private func normalizedPoint(from canvasLocation: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(canvasLocation.x / canvasSize.width, 0), 1),
            y: min(max(canvasLocation.y / canvasSize.height, 0), 1)
        )
    }

    private func isInsideMesh(_ point: CGPoint) -> Bool {
        polygonCGPath(from: localPoints).contains(point)
    }

    private func isNearAnyControlPoint(_ point: CGPoint) -> Bool {
        localPoints.contains { controlPoint in
            hypot(point.x - controlPoint.x, point.y - controlPoint.y) <= controlPointHitRadius
        }
    }

    private func nearestEdgeIndex(to point: CGPoint) -> Int? {
        guard localPoints.count >= 2 else { return nil }

        var nearestIndex: Int?
        var nearestDistance = CGFloat.greatestFiniteMagnitude

        for index in localPoints.indices {
            let nextIndex = (index + 1) % localPoints.count
            let distance = distanceFromPoint(point, toSegmentStart: localPoints[index], segmentEnd: localPoints[nextIndex])

            if distance < nearestDistance {
                nearestDistance = distance
                nearestIndex = index
            }
        }

        guard nearestDistance <= edgeInsertionThreshold else { return nil }
        return nearestIndex
    }
}

private struct SurfaceContentView: View {
    let surface: ProjectionSurface
    let localPoints: [CGPoint]
    let showsLabel: Bool

    private var resolvedImage: NSImage? {
        guard let imagePath = surface.imagePath else { return nil }
        return ImageCache.shared.image(for: imagePath)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                if let resolvedImage {
                    MaskedSurfaceImageView(image: resolvedImage, points: localPoints)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    PolygonShape(points: localPoints)
                        .fill(
                            LinearGradient(
                                colors: [
                                    surface.displayColor.opacity(0.85),
                                    surface.displayColor.opacity(0.45),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    if showsLabel {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(surface.name)
                                .font(.headline)
                                .foregroundStyle(Color.white)

                            Text(surface.imagePath == nil ? "Import an image, then click the outline to add more mesh points." : "Image file could not be loaded.")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.82))
                        }
                        .padding(12)
                    }
                }

                if showsLabel {
                    HStack {
                        Spacer()

                        Text(surface.imageFilename ?? "No Image")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.58), in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .padding(12)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct MaskedSurfaceImageView: NSViewRepresentable {
    let image: NSImage
    let points: [CGPoint]

    func makeNSView(context: Context) -> MaskedSurfaceImageNSView {
        MaskedSurfaceImageNSView()
    }

    func updateNSView(_ nsView: MaskedSurfaceImageNSView, context: Context) {
        nsView.update(image: image, points: points)
    }
}

private final class MaskedSurfaceImageNSView: NSView {
    private let maskLayer = CAShapeLayer()
    private var polygonPoints: [CGPoint] = []

    override var isFlipped: Bool {
        true
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.contentsGravity = .resizeAspectFill
        layer?.masksToBounds = false
        layer?.isGeometryFlipped = true
        maskLayer.fillColor = NSColor.black.cgColor
        layer?.mask = maskLayer
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        maskLayer.frame = bounds
        maskLayer.path = polygonCGPath(from: polygonPoints)
    }

    func update(image: NSImage, points: [CGPoint]) {
        polygonPoints = points
        layer?.contents = image
        layer?.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        needsLayout = true
    }
}

private struct PolygonShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        Path(polygonCGPath(from: points))
    }
}

private struct CanvasGridView: View {
    private let divisions = 12

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let minorColor = Color.white.opacity(0.08)
                let majorColor = Color.white.opacity(0.16)

                for index in 0...divisions {
                    let x = size.width * CGFloat(index) / CGFloat(divisions)
                    let y = size.height * CGFloat(index) / CGFloat(divisions)

                    var verticalPath = Path()
                    verticalPath.move(to: CGPoint(x: x, y: 0))
                    verticalPath.addLine(to: CGPoint(x: x, y: size.height))

                    var horizontalPath = Path()
                    horizontalPath.move(to: CGPoint(x: 0, y: y))
                    horizontalPath.addLine(to: CGPoint(x: size.width, y: y))

                    let strokeColor = index == divisions / 2 ? majorColor : minorColor
                    context.stroke(verticalPath, with: .color(strokeColor), lineWidth: index == divisions / 2 ? 1.5 : 1)
                    context.stroke(horizontalPath, with: .color(strokeColor), lineWidth: index == divisions / 2 ? 1.5 : 1)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

private func fittedCanvasSize(in container: CGSize, aspectRatio: CGFloat) -> CGSize {
    guard container.width > 0, container.height > 0 else { return .zero }

    let ratio = max(aspectRatio, 0.1)
    let widthLimitedHeight = container.width / ratio

    if widthLimitedHeight <= container.height {
        return CGSize(width: container.width, height: widthLimitedHeight)
    }

    return CGSize(width: container.height * ratio, height: container.height)
}

private func polygonCGPath(from points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()

    guard let firstPoint = points.first else { return path }

    path.move(to: firstPoint)

    for point in points.dropFirst() {
        path.addLine(to: point)
    }

    path.closeSubpath()
    return path
}

private func distanceFromPoint(_ point: CGPoint, toSegmentStart start: CGPoint, segmentEnd end: CGPoint) -> CGFloat {
    let segmentVector = CGPoint(x: end.x - start.x, y: end.y - start.y)
    let pointVector = CGPoint(x: point.x - start.x, y: point.y - start.y)
    let segmentLengthSquared = segmentVector.x * segmentVector.x + segmentVector.y * segmentVector.y

    guard segmentLengthSquared > 0 else {
        return hypot(point.x - start.x, point.y - start.y)
    }

    let projection = max(0, min(1, ((pointVector.x * segmentVector.x) + (pointVector.y * segmentVector.y)) / segmentLengthSquared))
    let projectedPoint = CGPoint(
        x: start.x + (segmentVector.x * projection),
        y: start.y + (segmentVector.y * projection)
    )

    return hypot(point.x - projectedPoint.x, point.y - projectedPoint.y)
}
