import SafariServices
import SwiftUI

/// Safari view that enters Reader when available. Presented in a `.sheet` (a `.fullScreenCover` can show blank).
struct ReaderSafariView: UIViewControllerRepresentable {
    let url: URL
    var reader = true

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = reader
        let vc = SFSafariViewController(url: url, configuration: config)
        vc.dismissButtonStyle = .close
        return vc
    }

    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

struct IdentifiedURL: Identifiable {
    let url: URL
    var reader = true
    var id: String { url.absoluteString }
}

/// Installs the link handler and the Reader sheet. Every sheet that shows links needs its own: a view can't present
/// Reader while one of its sheets is already up.
struct LinkHandling: ViewModifier {
    @Environment(Preferences.self) private var prefs
    /// True for content that is itself in a sheet.
    var inSheet = false
    @State private var reader: IdentifiedURL?

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                switch LinkRouter.route(url, prefs: prefs.values) {
                case .reader(let u):
                    reader = IdentifiedURL(url: u)
                    return .handled
                case .inApp(let u):
                    // The system presents its in-app browser from the root view, which does nothing while that
                    // view is showing a sheet (Settings, a story from a widget). A sheet shows the page itself.
                    guard inSheet else { return .systemAction(u, prefersInApp: true) }
                    reader = IdentifiedURL(url: u, reader: false)
                    return .handled
                case .safari(let u):
                    return .systemAction(u, prefersInApp: false)
                case .xApp(let u):
                    Task {
                        let opened = await UIApplication.shared.open(u, options: [.universalLinksOnly: true])
                        if !opened { await UIApplication.shared.open(u) }
                    }
                    return .handled
                case .rejected:
                    return .discarded
                }
            })
            .sheet(item: $reader) { item in
                ReaderSafariView(url: item.url, reader: item.reader)
                    .ignoresSafeArea()
            }
    }
}

extension View {
    func linkHandling(inSheet: Bool = false) -> some View { modifier(LinkHandling(inSheet: inSheet)) }
}
