import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HSplitView {
            SidebarView()
                .frame(minWidth: 280, idealWidth: 300, maxWidth: 340)

            EditorPanelView()
                .frame(minWidth: 720, maxWidth: .infinity)

            InspectorSidebarView()
                .frame(minWidth: 320, idealWidth: 340, maxWidth: 380)
        }
        .frame(minWidth: 1240, minHeight: 820)
    }
}

private struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Projection Mapper")
                .font(.system(size: 28, weight: .semibold))

            VStack(alignment: .leading, spacing: 10) {
                Text("Projector Output")
                    .font(.headline)

                Picker("External Display", selection: $model.selectedScreenID) {
                    if model.availableScreens.isEmpty {
                        Text("No external display detected").tag("")
                    } else {
                        ForEach(model.availableScreens) { screen in
                            Text("\(screen.name) (\(Int(screen.size.width))x\(Int(screen.size.height)))")
                                .tag(screen.id)
                        }
                    }
                }
                .labelsHidden()
                .disabled(model.availableScreens.isEmpty)

                Button(model.isProjectorWindowVisible ? "Hide Projector Window" : "Show Projector Window") {
                    model.toggleProjectorWindow()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.hasExternalDisplay)

                Text(
                    model.hasExternalDisplay
                        ? "The output window fills the selected extended display with a black background and your mapped shapes."
                        : "Connect a projector or other extended display to create the fullscreen output window."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("Shapes")
                    .font(.headline)

                HStack {
                    Button("Add Shape", systemImage: "plus.square.on.square") {
                        model.addSurface()
                    }

                    Button("Duplicate", systemImage: "plus.square.fill.on.square.fill") {
                        model.duplicateSelectedSurface()
                    }
                    .disabled(model.selectedSurface == nil)
                }

                HStack {
                    Button("Import Image", systemImage: "photo") {
                        model.openImagePanelForSelectedSurface()
                    }
                    .disabled(model.selectedSurface == nil)

                    Button("Delete", systemImage: "trash") {
                        model.removeSelectedSurface()
                    }
                    .disabled(model.selectedSurface == nil)
                }
            }

            List(selection: $model.selectedSurfaceID) {
                ForEach(Array(model.surfaces.reversed()), id: \.id) { surface in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(surface.name)
                            .font(.headline)

                        Text(surface.imageFilename ?? "No image assigned")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(surface.id)
                }
            }
            .listStyle(.inset)

            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct EditorPanelView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Editor Preview")
                        .font(.title2.weight(.semibold))

                    Text("Drag inside a shape to move it. Drag mesh points to warp it. Click the outline to add a new control point.")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(headerStatusText)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)

            EditorCanvasView()
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var headerStatusText: String {
        if let selectedScreen = model.selectedScreen {
            return "Output: \(selectedScreen.name) \(Int(selectedScreen.size.width))x\(Int(selectedScreen.size.height))"
        }

        return "Previewing against the primary display aspect ratio"
    }
}

private struct InspectorSidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Inspector")
                    .font(.system(size: 24, weight: .semibold))

                if let surface = model.selectedSurface {
                    TextField("Layer name", text: model.bindingForName(surfaceID: surface.id))
                        .textFieldStyle(.roundedBorder)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Mesh")
                            .font(.headline)

                        Text("\(surface.normalizedPoints.count) control points")
                            .font(.callout.weight(.medium))

                        Text("Click the outline to insert a new point. Drag the visible points on the canvas to warp the shape.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Image")
                            .font(.headline)

                        Text(surface.imageFilename ?? "No image assigned")
                            .font(.callout)
                            .foregroundStyle(.secondary)

                        Button("Import or Replace Image", systemImage: "photo") {
                            model.openImagePanelForSelectedSurface()
                        }

                        Button("Clear Image", systemImage: "xmark.circle") {
                            model.clearSelectedImage()
                        }
                        .disabled(surface.imagePath == nil)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Appearance")
                            .font(.headline)

                        InspectorSliderRow(
                            title: "Opacity",
                            value: model.bindingForOpacity(surfaceID: surface.id),
                            range: 0...1
                        )
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ordering")
                            .font(.headline)

                        Button("Bring To Front", systemImage: "arrow.up.to.line") {
                            model.bringSelectedToFront()
                        }

                        Button("Send To Back", systemImage: "arrow.down.to.line") {
                            model.sendSelectedToBack()
                        }
                    }
                } else {
                    Text("Select a shape to rename it, assign an image, and edit its mesh on the canvas.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct InspectorSliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.callout.weight(.semibold))

                Spacer()

                Text("\(Int(value * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Slider(value: $value, in: range)
        }
    }
}
