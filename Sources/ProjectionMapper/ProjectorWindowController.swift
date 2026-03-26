import AppKit
import SwiftUI

@MainActor
final class ProjectorWindowController {
    private let model: AppModel
    private var window: NSWindow?
    private var activeScreenID: String?

    init(model: AppModel) {
        self.model = model
    }

    func syncWindow() {
        guard
            model.isProjectorWindowVisible,
            !model.selectedScreenID.isEmpty,
            let screen = NSScreen.screen(withIdentifier: model.selectedScreenID)
        else {
            hideWindow()
            return
        }

        if window == nil || activeScreenID != screen.displayIdentifier {
            rebuildWindow(on: screen)
        }

        guard let window else { return }

        let targetFrame = screen.frame
        window.setFrame(targetFrame, display: true)
        window.setFrameOrigin(targetFrame.origin)
        window.orderFront(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func configure(_ window: NSWindow) {
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        window.ignoresMouseEvents = true
        window.isMovable = false
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
    }

    private func rebuildWindow(on screen: NSScreen) {
        closeWindow()

        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )

        configure(window)
        window.contentViewController = NSHostingController(
            rootView: ProjectorCanvasView()
                .environmentObject(model)
        )

        self.window = window
        self.activeScreenID = screen.displayIdentifier
    }

    private func hideWindow() {
        window?.orderOut(nil)
    }

    private func closeWindow() {
        window?.orderOut(nil)
        window?.close()
        window = nil
        activeScreenID = nil
    }
}
