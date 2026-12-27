import UIKit
import UniformTypeIdentifiers

/// The share sheet's Mise entry. Takes a shared link, or a recipe's text from
/// Notes or a message, and hands it to `POST /api/v1/recipes/capture`: the
/// same intake as the app's "Add a recipe". Shows one line about how that
/// went and gets out of the way; the chefs write the recipe up in the
/// background, and the app's recipe list shows how they are getting on.
///
/// It has no sign-in of its own: it uses the app's key, from the keychain
/// group both targets belong to (Config.share).
final class ShareViewController: UIViewController {
    private let card = UIView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var finished = false

    /// What was shared, as the capture box would take it.
    private struct Shared {
        let input: String
        /// "example.com" or "your notes", for the card.
        let label: String
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        buildCard()
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))

        Task { await run() }
    }

    // MARK: Flow

    private func run() async {
        spinner.startAnimating()
        guard let client = Config.client() else {
            return show(failure: "Open Mise and sign in first, then share again.")
        }
        guard let shared = await sharedInput() else {
            return show(failure: "Nothing to capture here. Mise wants a link or a recipe's text.")
        }

        detailLabel.text = shared.label
        do {
            _ = try await client.capture(shared.input)
            showCaptured(shared.label)
        } catch let failure as MiseClient.Failure where failure.signedOut {
            show(failure: "Mise needs you signed in again. Open the app, sign in, then share.")
        } catch let failure as MiseClient.Failure {
            show(failure: failure.message)
        } catch {
            show(failure: "Couldn't reach Mise: \(error.localizedDescription)")
        }
    }

    /// The first web link attached, else shared text. Text that is mostly a
    /// link ("Look at this! https://…") is sent as the link; a recipe pasted
    /// with its source URL somewhere inside goes whole: the capture reads both.
    private func sharedInput() async -> Shared? {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }

        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            if let url = await load(provider, as: UTType.url) as? URL, url.scheme?.hasPrefix("http") == true {
                return Shared(input: url.absoluteString, label: url.host ?? "the link")
            }
        }
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            let text: String?
            switch await load(provider, as: UTType.plainText) {
            case let string as String: text = string
            case let data as Data: text = String(data: data, encoding: .utf8)
            default: text = nil
            }
            guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { continue }
            if let (link, range) = Self.firstLink(in: text) {
                var rest = text
                rest.removeSubrange(range)
                if rest.trimmingCharacters(in: .whitespacesAndNewlines).count < 200 {
                    return Shared(input: link.absoluteString, label: link.host ?? "the link")
                }
            }
            return Shared(input: text, label: "your notes")
        }
        return nil
    }

    private func load(_ provider: NSItemProvider, as type: UTType) async -> NSSecureCoding? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                continuation.resume(returning: item)
            }
        }
    }

    static func firstLink(in text: String) -> (URL, Range<String.Index>)? {
        guard let range = text.range(of: #"https?://[^\s<>"']+"#, options: .regularExpression),
              let url = URL(string: String(text[range]))
        else { return nil }
        return (url, range)
    }

    // MARK: UI

    private func buildCard() {
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor(Theme.surface)
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = UIColor(Theme.border).resolvedColor(with: traitCollection).cgColor
        view.addSubview(card)

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.text = "Taking it to the kitchen…"
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0
        titleLabel.textAlignment = .center

        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = UIColor(Theme.muted)
        detailLabel.numberOfLines = 0
        detailLabel.textAlignment = .center

        spinner.color = Theme.accentUI
        spinner.hidesWhenStopped = true

        let stack = UIStackView(arrangedSubviews: [spinner, titleLabel, detailLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
            card.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
        ])
    }

    private func showCaptured(_ label: String) {
        spinner.stopAnimating()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        titleLabel.text = "In the kitchen."
        titleLabel.textColor = UIColor(Theme.herb)
        detailLabel.text = "Saffron's reading \(label). It'll be in your recipes in a minute."
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
        scheduleFinish(after: 1.6)
    }

    private func show(failure message: String) {
        spinner.stopAnimating()
        titleLabel.text = "Not this time."
        // Stays until it has been read: a tap anywhere closes it.
        detailLabel.text = "\(message)\n\nTap to close."
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
    }

    private func scheduleFinish(after seconds: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in self?.finish() }
    }

    /// A tap dismisses once there's an answer; mid-request it would drop the POST.
    @objc private func tapped() {
        guard !spinner.isAnimating else { return }
        finish()
    }

    private func finish() {
        guard !finished, view.window != nil else { return }
        finished = true
        UIView.animate(withDuration: 0.18, animations: {
            self.card.alpha = 0
            self.view.backgroundColor = .clear
        }, completion: { _ in
            self.extensionContext?.completeRequest(returningItems: nil)
        })
    }
}
