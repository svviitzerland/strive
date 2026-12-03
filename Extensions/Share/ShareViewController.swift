import UIKit
import UniformTypeIdentifiers

// "Share → Strive" in Apple Maps. Apple's navigation can't be read by other apps, so this hands the shared place to
// Strive (strive://navigate), which puts the turns on the watch and opens Apple Maps' own directions to the same place.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Task {
            if let url = await Self.destinationURL(from: extensionContext?.inputItems as? [NSExtensionItem] ?? []) {
                open(url)
            }
            extensionContext?.completeRequest(returningItems: nil)
        }
    }

    /// A maps.apple.com link carries the place as `ll`/`coordinate` and `q`/`name`/`address`; plain text is
    /// treated as an address.
    private static func destinationURL(from items: [NSExtensionItem]) async -> URL? {
        let providers = items.flatMap { $0.attachments ?? [] }
        var name: String?
        var coordinate: String?
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
               let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
               let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
                let value = { (key: String) in query.first { $0.name == key }?.value }
                coordinate = coordinate ?? value("ll") ?? value("coordinate") ?? value("sll")
                name = name ?? value("q") ?? value("name") ?? value("address")
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                      let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                name = name ?? text.split(separator: "\n").first.map(String.init)
            }
        }
        var components = URLComponents()
        components.scheme = "strive"
        components.host = "navigate"
        components.queryItems = [URLQueryItem(name: "q", value: name), URLQueryItem(name: "ll", value: coordinate)]
            .filter { $0.value?.isEmpty == false }
        return components.queryItems?.isEmpty == false ? components.url : nil
    }

    /// Extensions may not open apps through the public API. The application object is still in the responder chain,
    /// so its open(_:options:completionHandler:) is called through the Objective-C runtime.
    private func open(_ url: URL) {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let current = responder {
            if current.isKind(of: UIApplication.self), current.responds(to: selector),
               let method = current.method(for: selector) {
                typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                unsafeBitCast(method, to: Open.self)(current, selector, url as NSURL, NSDictionary(), nil)
                return
            }
            responder = current.next
        }
    }
}
