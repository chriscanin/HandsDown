/// How the app presents itself. Exactly one at a time.
///
/// In ``window`` mode it is an ordinary app: Dock icon, main window, no menu bar
/// item. In ``menuBar`` mode it has no Dock icon and no window, and everything
/// lives in a panel hanging off the status bar.
public enum InterfaceMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case window
    case menuBar

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .window: "App window"
        case .menuBar: "Menu bar"
        }
    }

    public var symbol: String {
        switch self {
        case .window: "macwindow"
        case .menuBar: "menubar.arrow.up.rectangle"
        }
    }

    public var explanation: String {
        switch self {
        case .window: "Dock icon and a normal window. No menu bar item."
        case .menuBar: "Lives in the status bar with no Dock icon. Everything is in the panel."
        }
    }
}
