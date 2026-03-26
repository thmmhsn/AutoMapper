import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    enum FrameComponent {
        case x
        case y
        case width
        case height
    }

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
        let surface = ProjectionSurface(
            name: "Rect \(index + 1)",
            normalizedFrame: CGRect(x: 0.1 + offset, y: 0.1 + offset, width: 0.24, height: 0.24),
            colorIndex: index
        )

        surfaces.append(surface)
        selectedSurfaceID = surface.id
    }

    func duplicateSelectedSurface() {
        guard let surface = selectedSurface else { return }

        let duplicate = ProjectionSurface(
            name: "\(surface.name) Copy",
            normalizedFrame: clampedFrame(
                CGRect(
                    x: surface.normalizedFrame.minX + 0.03,
                    y: surface.normalizedFrame.minY + 0.03,
                    width: surface.normalizedFrame.width,
                    height: surface.normalizedFrame.height
                )
            ),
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
        panel.title = "Choose an image for the selected rectangle"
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

    func setFrame(for surfaceID: UUID, to frame: CGRect) {
        updateSurface(id: surfaceID) { surface in
            surface.normalizedFrame = self.clampedFrame(frame)
        }
    }

    func bindingForName(surfaceID: UUID) -> Binding<String> {
        Binding(
            get: { [weak self] in
                self?.surfaces.first(where: { $0.id == surfaceID })?.name ?? ""
            },
            set: { [weak self] newName in
                self?.updateSurface(id: surfaceID) { surface in
                    surface.name = newName.isEmpty ? "Rect" : newName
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

    func bindingForFrameComponent(surfaceID: UUID, component: FrameComponent) -> Binding<Double> {
        Binding(
            get: { [weak self] in
                guard let surface = self?.surfaces.first(where: { $0.id == surfaceID }) else { return 0 }

                switch component {
                case .x:
                    return Double(surface.normalizedFrame.minX)
                case .y:
                    return Double(surface.normalizedFrame.minY)
                case .width:
                    return Double(surface.normalizedFrame.width)
                case .height:
                    return Double(surface.normalizedFrame.height)
                }
            },
            set: { [weak self] newValue in
                guard let self else { return }

                self.updateSurface(id: surfaceID) { surface in
                    var frame = surface.normalizedFrame
                    let clampedValue = CGFloat(min(max(newValue, 0), 1))

                    switch component {
                    case .x:
                        frame.origin.x = min(clampedValue, 1 - frame.width)
                    case .y:
                        frame.origin.y = min(clampedValue, 1 - frame.height)
                    case .width:
                        frame.size.width = max(ProjectionSurface.minimumSize, min(clampedValue, 1 - frame.minX))
                    case .height:
                        frame.size.height = max(ProjectionSurface.minimumSize, min(clampedValue, 1 - frame.minY))
                    }

                    surface.normalizedFrame = self.clampedFrame(frame)
                }
            }
        )
    }

    private func updateSurface(id: UUID, transform: (inout ProjectionSurface) -> Void) {
        guard let index = surfaces.firstIndex(where: { $0.id == id }) else { return }

        var surface = surfaces[index]
        transform(&surface)
        surface.normalizedFrame = clampedFrame(surface.normalizedFrame)
        surfaces[index] = surface
    }

    private func clampedFrame(_ frame: CGRect) -> CGRect {
        var width = min(max(frame.width, ProjectionSurface.minimumSize), 1)
        var height = min(max(frame.height, ProjectionSurface.minimumSize), 1)
        var x = frame.minX
        var y = frame.minY

        if x + width > 1 {
            x = 1 - width
        }

        if y + height > 1 {
            y = 1 - height
        }

        x = min(max(x, 0), 1 - width)
        y = min(max(y, 0), 1 - height)

        width = min(width, 1 - x)
        height = min(height, 1 - y)

        return CGRect(x: x, y: y, width: width, height: height)
    }
}
