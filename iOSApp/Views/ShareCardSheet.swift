import SwiftUI

/// Preview of the share card, a style picker, and the system share sheet.
struct ShareCardSheet: View {
    let data: SessionCardData
    @Environment(\.dismiss) private var dismiss
    @AppStorage("shareCardStyle") private var style: ShareCardStyle = .hardCourt
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                preview
                    .frame(maxHeight: .infinity)

                stylePicker

                if let image {
                    ShareLink(
                        item: Image(uiImage: image),
                        preview: SharePreview("Tennis session", image: Image(uiImage: image))
                    ) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .padding()
            .navigationTitle("Share session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: style) { render() }
    }

    private var preview: some View {
        ShareCardView(data: data, style: style)
            .background {
                // Shows the sticker's transparent background as a photo-like backdrop.
                if style == .sticker {
                    LinearGradient(colors: [.gray, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .scaleToFit(ShareCardView.size)
            .shadow(radius: 12, y: 4)
            .accessibilityLabel("Preview of the share card")
    }

    private var stylePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(ShareCardStyle.allCases) { option in
                    Button {
                        style = option
                    } label: {
                        VStack(spacing: 6) {
                            swatch(option)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().stroke(option == style ? Color.accentColor : .clear, lineWidth: 3).padding(-4))
                            Text(option.label)
                                .font(.caption)
                                .foregroundStyle(option == style ? .primary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(option == style ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    private func swatch(_ option: ShareCardStyle) -> some View {
        if let background = option.background {
            Circle().fill(background)
        } else {
            Circle()
                .fill(.clear)
                .overlay(Circle().strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
                .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
        }
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: ShareCardView(data: data, style: style))
        renderer.scale = 3  // 1080 × 1920
        renderer.isOpaque = style.background != nil
        image = renderer.uiImage
    }
}

private extension View {
    /// Scales a fixed-size view down to fit the space it's given, keeping its aspect ratio.
    func scaleToFit(_ size: CGSize) -> some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / size.width, geometry.size.height / size.height, 1)
            self
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .aspectRatio(size, contentMode: .fit)
    }
}
