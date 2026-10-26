import UIKit

/// Shown over a tab's web view when the site can't be reached: the message and
/// a retry button, in the app's palette.
final class ShellErrorView: UIView {
    init(message: String, retry: @escaping () -> Void) {
        super.init(frame: .zero)

        let title = UILabel()
        title.text = "Couldn't reach Mise"
        title.font = .preferredFont(forTextStyle: .title2)
        title.textColor = ShellTheme.text
        title.textAlignment = .center

        let detail = UILabel()
        detail.text = message
        detail.font = .preferredFont(forTextStyle: .footnote)
        detail.textColor = ShellTheme.muted
        detail.textAlignment = .center
        detail.numberOfLines = 0

        var config = UIButton.Configuration.filled()
        config.title = "Try again"
        config.baseBackgroundColor = ShellTheme.accent
        config.cornerStyle = .capsule
        let button = UIButton(configuration: config, primaryAction: UIAction { _ in retry() })

        let stack = UIStackView(arrangedSubviews: [title, detail, button])
        stack.axis = .vertical
        stack.spacing = 16
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
