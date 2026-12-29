import SwiftUI

struct RootView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(BeatModel.self) private var model

    var body: some View {
        let pal = scheme == .dark ? Palette.night : Palette.day
        GeometryReader { safeArea in
            content
                .ignoresSafeArea(.container, edges: Self.hasSpareColumn(safeArea) ? .horizontal : [])
        }
        .background(pal.background.ignoresSafeArea())
        .environment(\.palette, pal)
        .statusBarHidden()
    }

    private var content: some View {
        @Bindable var model = model
        return GeometryReader { geo in
            let size = geo.size
            let fold = Fold(in: geo)
            let wide = fold?.isVertical ?? Self.isWide(size)
            let s = Self.scale(for: size, wide: wide, fold: fold)
            let margin = 12 * s
            Group {
                if wide {
                    HStack(spacing: max(14 * s, fold?.thickness ?? 0)) {
                        PondStage()
                            .frame(width: fold.map { $0.frame.minX - margin })
                        FittedControls()
                            .frame(maxWidth: 470 * s)
                            .frame(width: Self.controlsWidth(for: size, scale: s, fold: fold))
                    }
                } else if let fold {
                    // Pond on the raised half, controls on the half that lies on the table.
                    VStack(spacing: fold.thickness) {
                        PondStage()
                            .frame(height: fold.frame.minY - margin)
                        FittedControls()
                            .frame(maxWidth: 680 * s, maxHeight: .infinity)
                    }
                } else {
                    VStack(spacing: 12 * s) {
                        PondStage()
                        ControlsPanel()
                            .frame(maxWidth: 680 * s)
                    }
                }
            }
            .padding(margin)
            .frame(width: size.width, height: size.height)
            .overlay { CelebrationOverlay() }
            // Not on the pond, which is rebuilt when the device turns: that would close the book.
            .sheet(isPresented: $model.showsStickerBook) { StickerBook() }
            .environment(\.uiScale, s)
        }
    }

    private static func isWide(_ size: CGSize) -> Bool {
        size.width > size.height * 1.05
    }

    /// The closed iPhone Duo keeps a column free on one side for toolbars, which this app doesn't
    /// have. Held upright, use that space too; `PondStage` keeps its badges clear of the camera.
    private static func hasSpareColumn(_ geo: GeometryProxy) -> Bool {
        guard #available(iOS 27.1, *) else { return false }
        let safe = geo.safeAreaInsets
        let fullSize = CGSize(width: geo.size.width + safe.leading + safe.trailing, height: geo.size.height)
        return (safe.leading == 0) != (safe.trailing == 0) && !isWide(fullSize)
    }

    /// The controls are laid out for a column this big at scale 1.
    private static let controlsSize = CGSize(width: 376, height: 440)

    /// Everything is designed at iPhone size and scaled up for bigger screens.
    static func scale(for size: CGSize, wide: Bool, fold: Fold? = nil) -> CGFloat {
        let aspect = size.width / max(size.height, 1)
        if wide {
            var s = min(size.height / 440, size.width / 900)
            if fold == nil, aspect < 1.6 {
                // Squarish and small (iPhone Duo closed): shrink the pond, not the buttons.
                s = max(s, min(0.9, size.height / controlsSize.height, size.width * 0.5 / controlsSize.width))
            }
            return s.clamped(to: 0.72...1.5)
        }
        var s = min(size.width / 400, size.height / 820)
        if fold == nil, aspect > 0.62 {
            s = max(s, min(0.9, size.width / 400, size.height / 730))
        }
        if let fold {
            // The controls only get the half below the fold (less the bottom margin).
            s = min(s, (size.height - fold.frame.maxY) / (controlsSize.height + 12))
        }
        return s.clamped(to: 0.78...1.6)
    }

    private static func controlsWidth(for size: CGSize, scale s: CGFloat, fold: Fold?) -> CGFloat {
        if let fold { return size.width - fold.frame.maxX - 12 * s }
        return max(min(size.width * 0.44, 470 * s), min(size.width * 0.5, controlsSize.width * s))
    }
}

/// The settings scroll only when they don't fit. The play row always stays outside the scroll
/// view: scroll views delay touch-down, which would make every on-beat clap score as late.
private struct FittedControls: View {
    @Environment(\.uiScale) private var s

    var body: some View {
        ViewThatFits(in: .vertical) {
            ControlsPanel()
            VStack(spacing: 10 * s) {
                ScrollView(.vertical) {
                    SettingsCards()
                }
                .scrollIndicators(.hidden)
                PlayRow()
            }
        }
    }
}

/// The crease of a folding iPhone, in the root view's coordinates.
struct Fold {
    let frame: CGRect

    var isVertical: Bool { frame.height > frame.width }
    var thickness: CGFloat { isVertical ? frame.width : frame.height }

    /// Includes the crease of a phone that is lying flat, so nothing jumps as it bends.
    /// `nil` without a fold, or when it leaves too little room on one side to be worth splitting.
    init?(in geo: GeometryProxy) {
        guard #available(iOS 27.1, *),
              let region = geo.reservedRegions(kind: .division, options: .includeInactive).first
        else { return nil }
        frame = region.frame
        let (start, end, length) = isVertical
            ? (frame.minX, frame.maxX, geo.size.width)
            : (frame.minY, frame.maxY, geo.size.height)
        guard min(start, length - end) > length * 0.35 else { return nil }
    }
}
