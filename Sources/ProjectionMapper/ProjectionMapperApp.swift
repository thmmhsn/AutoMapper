import SwiftUI

@main
struct ProjectionMapperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Projection Mapper", id: "editor") {
            ContentView()
                .environmentObject(appDelegate.model)
        }
        .defaultSize(width: 1460, height: 920)
    }
}
