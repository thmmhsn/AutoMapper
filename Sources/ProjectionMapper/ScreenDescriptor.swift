import AppKit
import Foundation

struct ScreenDescriptor: Identifiable, Equatable {
    let id: String
    let name: String
    let size: CGSize

    init(screen: NSScreen) {
        id = screen.displayIdentifier
        name = screen.localizedName
        size = screen.frame.size
    }

    var aspectRatio: CGFloat {
        guard size.height > 0 else { return 16 / 9 }
        return size.width / size.height
    }
}

extension NSScreen {
    var displayIdentifier: String {
        if let screenNumber = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return screenNumber.stringValue
        }

        return UUID().uuidString
    }

    var isMainDisplay: Bool {
        guard let mainScreen = NSScreen.main else { return false }
        return self === mainScreen
    }

    static func screen(withIdentifier identifier: String) -> NSScreen? {
        screens.first { $0.displayIdentifier == identifier }
    }
}
