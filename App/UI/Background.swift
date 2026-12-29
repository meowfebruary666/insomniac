import AVFoundation
import CoreImage.CIFilterBuiltins
import CoreMotion
import ImageIO
import SwiftUI

struct Background: View {
    let back: Backdrop
    @Environment(Music.self) private var music
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            back.color.color
            // Laid over a clear view, so a wide picture cannot stretch the screen.
            Color.clear.overlay { moving.blur(radius: back.blur, opaque: true) }.clipped()
            if let tint = back.tint { tint.color.blendMode(back.tintHow.mode) }
            if back.kind != .pattern, back.pattern != .none { pattern }
            Color.black.opacity(back.dim)
        }
        .compositingGroup()
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.5), value: back)
        .accessibilityHidden(true)
    }

    private var pattern: some View { PatternView(pattern: back.pattern, color: back.patternColor, size: back.patternSize, angle: back.patternAngle) }

    @ViewBuilder private var moving: some View {
        if back.parallax > 0, !still { placed.scaleEffect(1.12).modifier(Tilted(by: back.parallax)) } else { placed }
    }
    @ViewBuilder private var placed: some View {
        let beats = back.pulse > 0 && music.playing, moves = !still && (back.drift > 0 || beats)
        if back.drift > 0 || back.pulse > 0 {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !moves)) { context in
                let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 36000)
                let slow = back.drift * 0.12 * (1 + sin(time * 0.12)), beat = beats ? back.pulse * 0.05 * pow(abs(sin(time * Double.pi)), 6) : 0
                coloured.scaleEffect(1 + slow + beat)
            }
        } else { coloured }
    }
    @ViewBuilder private var coloured: some View {
        let seen = picture.scaleEffect(x: back.flip ? -max(0.05, back.zoom) : max(0.05, back.zoom), y: max(0.05, back.zoom), anchor: UnitPoint(x: back.placeX, y: back.placeY))
        if back.bright == 1, back.contrast == 1, back.colorful == 1, back.hue == 0 { seen } else {
            seen.modifier(Filters(bright: back.bright, contrast: back.contrast, colorful: back.colorful, hue: back.hue, sepia: 0))
        }
    }

    @ViewBuilder private var picture: some View {
        switch back.kind {
        case .color: back.color.color
        case .gradient:
            let turn = Angle(degrees: back.angle).radians
            let x = cos(turn) / 2, y = sin(turn) / 2
            LinearGradient(colors: [back.color.color, back.color2.color, back.color3.color],
                           startPoint: UnitPoint(x: 0.5 - x, y: 0.5 - y), endPoint: UnitPoint(x: 0.5 + x, y: 0.5 + y))
        case .aurora: Aurora(back: back)
        case .cover:
            AsyncImage(url: music.track.flatMap { URL(string: $0.art) }) { $0.resizable().scaledToFill() } placeholder: { back.color.color }
                .id(music.track?.art)
        case .file: Pictures(back: back)
        case .scene: Place(back: back)
        case .pattern:
            ZStack {
                LinearGradient(colors: [back.color.color, back.color2.color], startPoint: .top, endPoint: .bottom)
                PatternView(pattern: back.pattern == .none ? .tiles : back.pattern, color: back.patternColor, size: back.patternSize, angle: back.patternAngle)
            }
        }
    }
}

/// One picture, or several that take turns.
private struct Pictures: View {
    let back: Backdrop
    @Environment(Studio.self) private var studio
    var body: some View {
        let files = ([back.file] + back.pictures.map(\.file)).compactMap { $0 }
        if files.count < 2 {
            if let file = files.first { Media(file: file, fill: true) } else { back.color.color }
        } else {
            TimelineView(.periodic(from: .now, by: 5)) { context in
                let step = (back.every > 0 ? Int(context.date.timeIntervalSinceReferenceDate / (back.every * 60)) : 0) + studio.pictureStep
                let at = back.mixed ? Int(abs(sin(Double(step) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1) * Double(files.count)) : step % files.count
                ZStack { Media(file: files[min(files.count - 1, max(0, at))], fill: true).transition(.opacity) }
                    .animation(.easeInOut(duration: max(0.01, back.swapSeconds)), value: at)
            }
        }
    }
}

/// A place drawn from three colours and a number.
private struct Place: View {
    let back: Backdrop
    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let scale = Double(size.height) / Scenery.height
            context.scaleBy(x: scale, y: scale)
            for mark in Scenery.draw(back, width: Double(size.width) / scale) {
                var path = Path()
                for line in mark.lines { path.addLines(line) }
                context.opacity = mark.opacity
                if let fill = mark.fill {
                    if let second = mark.fill2 {
                        let box = path.boundingRect
                        context.fill(path, with: .linearGradient(Gradient(colors: [fill.color, second.color]), startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.maxY)))
                    } else { context.fill(path, with: .color(fill.color)) }
                }
                if let stroke = mark.stroke { context.stroke(path, with: .color(stroke.color), style: StrokeStyle(lineWidth: mark.width, lineCap: mark.round ? .round : .butt, lineJoin: mark.round ? .round : .miter)) }
            }
        }
    }
}

/// Moves a little against the way the phone is held.
private struct Tilted: ViewModifier {
    let by: Double
    @State private var level = Level()
    func body(content: Content) -> some View {
        content.offset(x: level.x * by, y: level.y * by).animation(.linear(duration: 0.1), value: level.x)
            .onAppear { level.start() }.onDisappear { level.stop() }
    }
    @MainActor @Observable
    final class Level {
        private(set) var x = 0.0
        private(set) var y = 0.0
        @ObservationIgnored private let sensor = CMMotionManager()
        /// How the phone is usually held, so the middle follows the hand.
        @ObservationIgnored private var restX: Double?
        @ObservationIgnored private var restY: Double?
        func start() {
            guard sensor.isDeviceMotionAvailable, !sensor.isDeviceMotionActive else { return }
            sensor.deviceMotionUpdateInterval = 1 / 20
            sensor.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let gravity = motion?.gravity else { return }
                let (gx, gy) = (gravity.x, gravity.y)
                MainActor.assumeIsolated { self?.move(gx, gy) }
            }
        }
        func stop() { sensor.stopDeviceMotionUpdates() }
        private func move(_ gx: Double, _ gy: Double) {
            let (rx, ry) = (restX ?? gx, restY ?? gy)
            (restX, restY) = (rx + (gx - rx) * 0.01, ry + (gy - ry) * 0.01)
            (x, y) = (min(1, max(-1, (rx - gx) * 1.6)), min(1, max(-1, (gy - ry) * 1.6)))
        }
    }
}

struct Aurora: View {
    let back: Backdrop
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: still || back.speed <= 0)) { context in
            mesh(still ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 36000) * back.speed)
        }
    }
    private func mesh(_ t: Double) -> MeshGradient {
        func sway(_ speed: Double, _ phase: Double) -> Float { 0.5 + Float(sin(t * speed + phase) * 0.16) }
        let a = back.color.color, b = back.color2.color, c = back.color3.color
        let points: [SIMD2<Float>] = [
            [0, 0], [sway(0.31, 0), 0], [1, 0],
            [0, sway(0.23, 1)], [sway(0.37, 2), sway(0.29, 3)], [1, sway(0.27, 4)],
            [0, 1], [sway(0.33, 5), 1], [1, 1],
        ]
        return MeshGradient(width: 3, height: 3, points: points, colors: [a, a, b, b, c, a, a, b, c])
    }
}

/// The user's own picture, GIF or video.
struct Media: View {
    let file: String
    let fill: Bool
    var body: some View {
        Group {
            if Files.isVideo(file) { Loop(url: Files.url(file), fill: fill) } else { Picture(url: Files.url(file), fill: fill) }
        }
        .id(file)
    }
}

private struct Picture: UIViewRepresentable {
    let url: URL
    let fill: Bool

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.clipsToBounds = true
        let url = url
        Task { @MainActor [weak view] in
            let image = await Task.detached { Self.read(url) }.value
            view?.image = image
        }
        return view
    }
    func updateUIView(_ view: UIImageView, context: Context) { view.contentMode = fill ? .scaleAspectFill : .scaleAspectFit }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIImageView, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions() }

    private nonisolated static func read(_ url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        // GIF frames all sit in memory at once, so they are kept smaller and capped.
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceThumbnailMaxPixelSize: count > 1 ? 480 : 2800] as [CFString: Any] as CFDictionary
        func frame(_ index: Int) -> UIImage? { CGImageSourceCreateThumbnailAtIndex(source, index, options).map { UIImage(cgImage: $0) } }
        guard count > 1 else { return frame(0) }
        var length = 0.0
        var frames: [UIImage] = []
        for index in 0..<min(count, 150) {
            let all = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let gif = all?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let delay = gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double ?? 0.1
            length += delay < 0.02 ? 0.1 : delay
            if let image = frame(index) { frames.append(image) }
        }
        return UIImage.animatedImage(with: frames, duration: length)
    }
}

private struct Loop: UIViewRepresentable {
    let url: URL
    let fill: Bool

    final class Screen: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var video: AVPlayerLayer { layer as! AVPlayerLayer }
        let player = AVQueuePlayer()
        var looper: AVPlayerLooper?
        var watch: NSObjectProtocol?
    }
    func makeUIView(context: Context) -> Screen {
        let view = Screen()
        let player = view.player
        // Silent, so it never competes with the song.
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        view.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        view.video.player = player
        player.play()
        view.watch = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in player.play() }
        return view
    }
    func updateUIView(_ view: Screen, context: Context) { view.video.videoGravity = fill ? .resizeAspectFill : .resizeAspect }
    static func dismantleUIView(_ view: Screen, coordinator: ()) {
        view.player.pause()
        if let watch = view.watch { NotificationCenter.default.removeObserver(watch) }
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Screen, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions() }
}

enum CoverColor {
    /// The cover's average colour, made strong enough to use as an accent.
    static func read(_ address: String?) async -> RGBA? {
        guard let address, let url = URL(string: address), let (data, _) = try? await URLSession.shared.data(from: url),
              let image = CIImage(data: data) else { return nil }
        let filter = CIFilter.areaAverage()
        filter.inputImage = image
        filter.extent = image.extent
        guard let output = filter.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        var hue: CGFloat = 0, saturation: CGFloat = 0
        UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
            .getHue(&hue, saturation: &saturation, brightness: nil, alpha: nil)
        return RGBA(Color(hue: hue, saturation: min(0.7, saturation * 1.6), brightness: 0.95))
    }
}
