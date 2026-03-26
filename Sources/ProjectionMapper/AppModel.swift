import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var surfaces: [ProjectionSurface] = []
    @Published var selectedSurfaceID: UUID?
    @Published private(set) var availableScreens: [ScreenDescriptor] = []
    @Published var selectedScreenID = ""
    @Published var isProjectorWindowVisible = false

    var selectedSurface: ProjectionSurface? {
        guard let selectedSurfaceID else { return nil }
        return surfaces.first { $0.id == selectedSurfaceID }
    }

    var selectedScreen: ScreenDescriptor? {
        availableScreens.first { $0.id == selectedScreenID }
    }

    var referenceAspectRatio: CGFloat {
        if let selectedScreen {
            return selectedScreen.aspectRatio
        }

        if let primary = NSScreen.main {
            return ScreenDescriptor(screen: primary).aspectRatio
        }

        return 16 / 9
    }

    var hasExternalDisplay: Bool {
        !availableScreens.isEmpty
    }

    func bootstrap() {
        refreshScreens()

        if surfaces.isEmpty {
            addSurface()
        }

        if hasExternalDisplay {
            isProjectorWindowVisible = true
        }
    }

    func refreshScreens() {
        let externalScreens = NSScreen.screens
            .filter { !$0.isMainDisplay }
            .map(ScreenDescriptor.init(screen:))

        availableScreens = externalScreens

        if availableScreens.contains(where: { $0.id == selectedScreenID }) {
            return
        }

        selectedScreenID = availableScreens.first?.id ?? ""

        if availableScreens.isEmpty {
            isProjectorWindowVisible = false
        }
    }

    func addSurface() {
        let index = surfaces.count
        let offset = min(CGFloat(index) * 0.04, 0.32)
        let startRect = CGRect(
            x: 0.1 + offset,
            y: 0.1 + offset,
            width: ProjectionSurface.initialShapeSize,
            height: ProjectionSurface.initialShapeSize
        )

        let surface = ProjectionSurface(
            name: "Shape \(index + 1)",
            normalizedFrame: startRect,
            colorIndex: index
        )

        surfaces.append(surface)
        selectedSurfaceID = surface.id
    }

    func duplicateSelectedSurface() {
        guard let surface = selectedSurface else { return }

        let bounds = surface.normalizedBounds
        let requestedOffset = CGSize(width: 0.03, height: 0.03)
        let clampedOffset = CGSize(
            width: min(max(requestedOffset.width, -bounds.minX), 1 - bounds.maxX),
            height: min(max(requestedOffset.height, -bounds.minY), 1 - bounds.maxY)
        )

        let duplicate = ProjectionSurface(
            name: "\(surface.name) Copy",
            normalizedPoints: translatedPoints(surface.normalizedPoints, by: clampedOffset),
            imagePath: surface.imagePath,
            opacity: surface.opacity,
            colorIndex: surface.colorIndex + 1
        )

        surfaces.append(duplicate)
        selectedSurfaceID = duplicate.id
    }

    func removeSelectedSurface() {
        guard let selectedSurfaceID else { return }

        surfaces.removeAll { $0.id == selectedSurfaceID }
        self.selectedSurfaceID = surfaces.last?.id
    }

    func bringSelectedToFront() {
        guard
            let selectedSurfaceID,
            let index = surfaces.firstIndex(where: { $0.id == selectedSurfaceID })
        else {
            return
        }

        let surface = surfaces.remove(at: index)
        surfaces.append(surface)
    }

    func sendSelectedToBack() {
        guard
            let selectedSurfaceID,
            let index = surfaces.firstIndex(where: { $0.id == selectedSurfaceID })
        else {
            return
        }

        let surface = surfaces.remove(at: index)
        surfaces.insert(surface, at: 0)
    }

    func toggleProjectorWindow() {
        guard hasExternalDisplay else { return }
        isProjectorWindowVisible.toggle()
    }

    func openImagePanelForSelectedSurface() {
        guard let selectedSurfaceID else { return }

        let panel = NSOpenPanel()
        panel.title = "Choose an image for the selected shape"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        updateSurface(id: selectedSurfaceID) { surface in
            surface.imagePath = url.path
        }
    }

    func clearSelectedImage() {
        guard let selectedSurfaceID else { return }

        updateSurface(id: selectedSurfaceID) { surface in
            surface.imagePath = nil
        }
    }

    func setSelectedSurface(_ surfaceID: UUID?) {
        selectedSurfaceID = surfaceID
    }

    func setPoints(for surfaceID: UUID, to points: [CGPoint]) {
        updateSurface(id: surfaceID) { surface in
            surface.normalizedPoints = ProjectionSurface.clampedPoints(points)
        }
    }

    func insertPoint(for surfaceID: UUID, after edgeIndex: Int, at point: CGPoint) {
        updateSurface(id: surfaceID) { surface in
            let insertionIndex = min(max(edgeIndex + 1, 0), surface.normalizedPoints.count)
            surface.normalizedPoints.insert(
                CGPoint(x: min(max(point.x, 0), 1), y: min(max(point.y, 0), 1)),
                at: insertionIndex
            )
        }
    }

    func bindingForName(surfaceID: UUID) -> Binding<String> {
        Binding(
            get: { [weak self] in
                self?.surfaces.first(where: { $0.id == surfaceID })?.name ?? ""
            },
            set: { [weak self] newName in
                self?.updateSurface(id: surfaceID) { surface in
                    surface.name = newName.isEmpty ? "Shape" : newName
                }
            }
        )
    }

    func bindingForOpacity(surfaceID: UUID) -> Binding<Double> {
        Binding(
            get: { [weak self] in
                self?.surfaces.first(where: { $0.id == surfaceID })?.opacity ?? 1
            },
            set: { [weak self] newOpacity in
                self?.updateSurface(id: surfaceID) { surface in
                    surface.opacity = min(max(newOpacity, 0), 1)
                }
            }
        )
    }

    private func updateSurface(id: UUID, transform: (inout ProjectionSurface) -> Void) {
        guard let index = surfaces.firstIndex(where: { $0.id == id }) else { return }

        var surface = surfaces[index]
        transform(&surface)
        surface.normalizedPoints = ProjectionSurface.clampedPoints(surface.normalizedPoints)
        surfaces[index] = surface
    }

    private func translatedPoints(_ points: [CGPoint], by offset: CGSize) -> [CGPoint] {
        points.map { point in
            CGPoint(x: point.x + offset.width, y: point.y + offset.height)
        }
    }
}
