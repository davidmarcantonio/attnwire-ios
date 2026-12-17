import SafariServices
import SwiftUI

/// Safari view that enters Reader when available. Presented in a `.sheet` (a `.fullScreenCover` can show blank).
struct ReaderSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = true
        let vc = SFSafariViewController(url: url, configuration: config)
        vc.dismissButtonStyle = .close
        return vc
    }

    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

struct IdentifiedURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// Installs the link handler and the Reader sheet. Every sheet that shows links needs its own: a view can't present
/// Reader while one of its sheets is already up.
struct LinkHandling: ViewModifier {
    @Environment(Preferences.self) private var prefs
    @State private var reader: IdentifiedURL?

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                switch LinkRouter.route(url, prefs: prefs.values) {
                case .reader(let u):
                    reader = IdentifiedURL(url: u)
                    return .handled
                case .inApp(let u):
                    return .systemAction(u, prefersInApp: true)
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
                ReaderSafariView(url: item.url)
                    .ignoresSafeArea()
            }
    }
}

extension View {
    func linkHandling() -> some View { modifier(LinkHandling()) }
}
