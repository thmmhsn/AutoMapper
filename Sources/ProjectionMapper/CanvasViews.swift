import SwiftUI

private enum ResizeHandle: CaseIterable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing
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
                    let frame = surface.frame(in: geometry.size)

                    SurfaceContentView(surface: surface, showsLabel: false)
                        .frame(width: frame.width, height: frame.height)
                        .opacity(surface.opacity)
                        .position(x: frame.midX, y: frame.midY)
                }
            }
        }
    }
}

private struct EditorSurfaceView: View {
    @EnvironmentObject private var model: AppModel

    let surface: ProjectionSurface
    let canvasSize: CGSize

    @State private var dragStartFrame: CGRect?
    @State private var resizeStartFrame: CGRect?
    @State private var activeResizeHandle: ResizeHandle?

    private var isSelected: Bool {
        model.selectedSurfaceID == surface.id
    }

    private var canvasFrame: CGRect {
        surface.frame(in: canvasSize)
    }

    var body: some View {
        SurfaceContentView(surface: surface, showsLabel: true)
            .frame(width: canvasFrame.width, height: canvasFrame.height)
            .overlay(selectionOverlay)
            .opacity(surface.opacity)
            .position(x: canvasFrame.midX, y: canvasFrame.midY)
            .shadow(color: .black.opacity(0.2), radius: isSelected ? 12 : 4, x: 0, y: 5)
            .gesture(moveGesture)
            .onTapGesture {
                model.setSelectedSurface(surface.id)
            }
    }

    @ViewBuilder
    private var selectionOverlay: some View {
        if isSelected {
            GeometryReader { proxy in
                Rectangle()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))

                ForEach(ResizeHandle.allCases, id: \.self) { handle in
                    Circle()
                        .fill(Color.white)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 1))
                        .position(handlePosition(for: handle, in: proxy.size))
                        .highPriorityGesture(resizeGesture(for: handle))
                }
            }
        }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if dragStartFrame == nil {
                    dragStartFrame = surface.normalizedFrame
                    model.setSelectedSurface(surface.id)
                }

                guard let dragStartFrame else { return }

                let translatedFrame = CGRect(
                    x: dragStartFrame.minX + (value.translation.width / canvasSize.width),
                    y: dragStartFrame.minY + (value.translation.height / canvasSize.height),
                    width: dragStartFrame.width,
                    height: dragStartFrame.height
                )

                model.setFrame(for: surface.id, to: translatedFrame)
            }
            .onEnded { _ in
                dragStartFrame = nil
            }
    }

    private func resizeGesture(for handle: ResizeHandle) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if activeResizeHandle != handle || resizeStartFrame == nil {
                    activeResizeHandle = handle
                    resizeStartFrame = surface.normalizedFrame
                    model.setSelectedSurface(surface.id)
                }

                guard let resizeStartFrame else { return }

                let delta = CGSize(
                    width: value.translation.width / canvasSize.width,
                    height: value.translation.height / canvasSize.height
                )

                model.setFrame(for: surface.id, to: resizedFrame(from: resizeStartFrame, handle: handle, delta: delta))
            }
            .onEnded { _ in
                resizeStartFrame = nil
                activeResizeHandle = nil
            }
    }

    private func resizedFrame(from start: CGRect, handle: ResizeHandle, delta: CGSize) -> CGRect {
        var minX = start.minX
        var maxX = start.maxX
        var minY = start.minY
        var maxY = start.maxY
        let minimumSize = ProjectionSurface.minimumSize

        switch handle {
        case .topLeading:
            minX = min(max(start.minX + delta.width, 0), start.maxX - minimumSize)
            minY = min(max(start.minY + delta.height, 0), start.maxY - minimumSize)
        case .topTrailing:
            maxX = max(min(start.maxX + delta.width, 1), start.minX + minimumSize)
            minY = min(max(start.minY + delta.height, 0), start.maxY - minimumSize)
        case .bottomLeading:
            minX = min(max(start.minX + delta.width, 0), start.maxX - minimumSize)
            maxY = max(min(start.maxY + delta.height, 1), start.minY + minimumSize)
        case .bottomTrailing:
            maxX = max(min(start.maxX + delta.width, 1), start.minX + minimumSize)
            maxY = max(min(start.maxY + delta.height, 1), start.minY + minimumSize)
        }

        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    private func handlePosition(for handle: ResizeHandle, in size: CGSize) -> CGPoint {
        switch handle {
        case .topLeading:
            CGPoint(x: 0, y: 0)
        case .topTrailing:
            CGPoint(x: size.width, y: 0)
        case .bottomLeading:
            CGPoint(x: 0, y: size.height)
        case .bottomTrailing:
            CGPoint(x: size.width, y: size.height)
        }
    }
}

private struct SurfaceContentView: View {
    let surface: ProjectionSurface
    let showsLabel: Bool

    private var resolvedImage: NSImage? {
        guard let imagePath = surface.imagePath else { return nil }
        return ImageCache.shared.image(for: imagePath)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let resolvedImage {
                Image(nsImage: resolvedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                LinearGradient(
                    colors: [
                        surface.displayColor.opacity(0.85),
                        surface.displayColor.opacity(0.45),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if showsLabel {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(surface.name)
                            .font(.headline)
                            .foregroundStyle(Color.white)

                        Text(surface.imagePath == nil ? "Import an image to clip it inside this rect." : "Image file could not be loaded.")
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(Rectangle())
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
