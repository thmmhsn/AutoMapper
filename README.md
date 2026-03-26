# ProjectionMapper

Native macOS projection mapping app built with SwiftUI and AppKit.

## What it does

- Opens an editor window for laying out multiple rectangular mapping surfaces
- Creates a fullscreen projector output window on the selected extended display
- Lets you drag and resize each rectangle directly on the canvas
- Lets each rectangle import and clip an image independently

## Run it

Open [ProjectionMapper.xcodeproj](/Users/thameem/Dev/LeapStudio/projection mapping/bouncing ball/ProjectionMapper.xcodeproj) in Xcode and run the `ProjectionMapper` scheme, or launch it from Terminal with:

```bash
swift run ProjectionMapper
```

The projector window is automatically enabled when macOS reports an external display.
