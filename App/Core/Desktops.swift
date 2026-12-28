// Ready-made desktops. They change how the app moves and arranges itself, and leave the user's colours and widgets alone.
import Foundation

struct Desktop: Identifiable {
    let id: String
    let like: String
    let about: String
    let icon: String

    static let all = [
        Desktop(id: "pages", like: "how it starts", about: "Swipe between pages. Widgets stay exactly where you put them.", icon: "rectangle.on.rectangle"),
        Desktop(id: "endless", like: "like vxwm", about: "One surface with no edges. Drag to look around, pinch to zoom, double tap for all of it.", icon: "arrow.up.and.down.and.arrow.left.and.right"),
        Desktop(id: "tiles", like: "like Hyprland", about: "Widgets fit themselves together, with a glowing border and a drawer behind three fingers up.", icon: "rectangle.split.2x2"),
        Desktop(id: "strip", like: "like niri", about: "Columns on a strip that keeps going sideways. Pages go up and down.", icon: "rectangle.split.3x1"),
        Desktop(id: "one", like: "like dwm", about: "Big widgets take turns. Tap with two fingers for the next one.", icon: "rectangle"),
        Desktop(id: "bar", like: "like GNOME", about: "A bar on top, a dock below, and every page at once from the top left corner.", icon: "menubar.dock.rectangle"),
        Desktop(id: "taskbar", like: "like KDE Plasma", about: "One panel below with everything on it, and wobbly widgets.", icon: "dock.rectangle"),
    ]

    func apply(to layout: inout Layout, canvas: CGSize) {
        if layout.isEmpty { layout.pages = Layout.starter(in: canvas) }
        // What the last desktop brought along goes, what the user made stays.
        layout.binds.removeAll(where: \.extra)
        for at in layout.pages.indices { layout.pages[at].widgets.removeAll(where: \.extra) }
        let made = layout.pages.filter { !($0.extra && $0.widgets.isEmpty) }
        layout.pages = made.isEmpty ? [Page()] : made
        layout.desk.flow = .sideways
        layout.motion = Motion()
        if layout.desk.tidied { (layout.chrome.plus, layout.chrome.dots, layout.desk.tidied) = (true, true, false) }
        (layout.theme.border, layout.theme.border2, layout.theme.borderWidth, layout.theme.borderSpin) = (nil, nil, 1.5, 0)

        func bind(_ touch: Bind.Touch, _ step: Step) {
            if !layout.binds.contains(where: { $0.touch == touch }) { layout.binds.append(Bind(touch: touch, steps: [step], extra: true)) }
        }
        func tile(_ kind: Tile.Kind, gap: Double = 12, margin: Double = 16, top: Double = 56) {
            for at in layout.pages.indices where !layout.pages[at].drawer {
                layout.pages[at].tile = Tile(kind: kind, gap: gap, margin: margin, top: top, bottom: 28)
            }
        }
        func panel(_ edge: Edge, height: Double, corners: Double, _ modules: [Module]) {
            var widget = Widget(kind: .panel)
            widget.edge = edge
            widget.extra = true
            widget.look.radius = corners
            widget.options.modules = modules
            widget.set(CGRect(x: 0, y: 0, width: canvas.width, height: height), in: canvas)
            layout.pages[0].widgets.append(widget)
        }
        func tidy() {
            guard layout.chrome.plus, layout.chrome.dots else { return }
            (layout.chrome.plus, layout.chrome.dots, layout.desk.tidied) = (false, false, true)
        }
        func key(_ action: ButtonAction) -> Module { Module(kind: .button, steps: [Step(action: action)]) }

        tile(.free)
        switch id {
        case "endless":
            layout.desk.flow = .canvas
            bind(.doubleTap, Step(action: .overview))
            bind(.twoTap, Step(action: .home))
            bind(.threeRight, Step(action: .previousWidget))
            bind(.threeLeft, Step(action: .nextWidget))
        case "tiles":
            tile(.stack, gap: 10, margin: 10)
            layout.motion = Motion(curve: .bouncy, speed: 1.2, pages: .shrink)
            (layout.theme.border, layout.theme.border2, layout.theme.borderWidth, layout.theme.borderSpin) = (layout.theme.accent, layout.back.color3, 2, 8)
            var cat = Widget(kind: .cat), clock = Widget(kind: .clock)
            cat.extra = true
            clock.extra = true
            clock.options.align = .center
            let drawer = Page(name: "drawer", tile: Tile(kind: .stack, top: 120, bottom: 120), drawer: true, extra: true, widgets: [clock, cat])
            layout.pages.append(drawer)
            bind(.threeUp, Step(action: .drawer, page: layout.pages.count - 1))
            bind(.threeDown, Step(action: .overview))
            bind(.twoTap, Step(action: .tiling))
        case "strip":
            layout.desk.flow = .upDown
            tile(.strip)
            layout.motion = Motion(curve: .snappy)
            bind(.threeLeft, Step(action: .nextWidget))
            bind(.threeRight, Step(action: .previousWidget))
            bind(.threeDown, Step(action: .overview))
        case "one":
            tile(.single)
            layout.motion = Motion(curve: .snappy, speed: 1.4, pages: .fade)
            bind(.twoTap, Step(action: .nextWidget))
        case "bar":
            tidy()
            tile(.stack, top: 16)
            panel(.top, height: 44, corners: 22, [key(.overview), Module(kind: .pages), Module(kind: .gap), Module(kind: .clock), Module(kind: .gap), Module(kind: .battery), key(.customise)])
            panel(.bottom, height: 64, corners: 26, [key(.search), key(.liked), Module(kind: .gap), key(.back), key(.play), key(.next), Module(kind: .gap), key(.like), key(.queue)])
            bind(.topLeft, Step(action: .overview))
        case "taskbar":
            tidy()
            tile(.stack, top: 16)
            layout.motion = Motion(curve: .bouncy, wobble: 1)
            panel(.bottom, height: 56, corners: 18, [key(.overview), Module(kind: .pages), Module(kind: .song), Module(kind: .gap), key(.play), Module(kind: .clock), key(.customise)])
        default: break
        }
    }
}
