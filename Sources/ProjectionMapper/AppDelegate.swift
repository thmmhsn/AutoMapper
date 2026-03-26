import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    private var projectorWindowController: ProjectorWindowController?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        projectorWindowController = ProjectorWindowController(model: model)
        model.bootstrap()
        bindModel()

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                self.model.refreshScreens()
                self.projectorWindowController?.syncWindow()
            }
            .store(in: &cancellables)

        projectorWindowController?.syncWindow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func bindModel() {
        model.$isProjectorWindowVisible
            .sink { [weak self] _ in
                self?.projectorWindowController?.syncWindow()
            }
            .store(in: &cancellables)

        model.$selectedScreenID
            .sink { [weak self] _ in
                self?.projectorWindowController?.syncWindow()
            }
            .store(in: &cancellables)

        model.$availableScreens
            .sink { [weak self] _ in
                self?.projectorWindowController?.syncWindow()
            }
            .store(in: &cancellables)
    }
}
