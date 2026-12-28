import SwiftUI
import UIKit

/// The small parts the screens share.

/// A screen's three states before it has anything to show: loading, failed
/// (with a way to try again), or empty.
struct Waiting: View {
    let error: String?
    let retry: () async -> Void

    var body: some View {
        if let error {
            ContentUnavailableView {
                Label("Couldn't reach the kitchen", systemImage: "wifi.slash")
            } description: {
                Text(error)
            } actions: {
                Button("Try again") { Task { await retry() } }
            }
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A small rounded label: a tag, a meal type.
struct Chip: View {
    let text: String
    var color: Color = Theme.muted

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
    }
}

/// A filter that is on or off, in a row of them.
struct FilterChip: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(on ? Theme.accent : Theme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(on ? Color.clear : Theme.border))
                .foregroundStyle(on ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A line that says something went wrong, where it went wrong.
struct ErrorLine: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text).font(.footnote).foregroundStyle(.red)
        }
    }
}

/// A sheet that a mise:// link closes, so what it opens can be seen.
private struct ClosesForLinks: ViewModifier {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let unless: Bool

    func body(content: Content) -> some View {
        content.onChange(of: session.linksOpened) { if !unless { dismiss() } }
    }
}

extension View {
    /// `unless`: there is something in it that would be lost.
    func closesForLinks(unless: Bool = false) -> some View { modifier(ClosesForLinks(unless: unless)) }
}

/// A line that says what just got done.
struct DoneLine: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
            Text(text)
        }
        .font(.footnote)
        .foregroundStyle(Theme.herb)
    }
}

/// An icon and its words, centred, in the button's own colour: in a list,
/// Label's icon takes the list's tint and vanishes on a filled button.
struct ButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

extension View {
    /// Something went wrong while the screen still has things on it: said at
    /// the bottom, wherever the list is scrolled to.
    func problem(_ text: String?) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if let text {
                Label(text, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(.bar)
            }
        }
    }
}

/// A button's label that turns into a spinner while its work runs.
struct BusyLabel: View {
    let title: String
    let systemImage: String
    let busy: Bool

    var body: some View {
        if busy {
            HStack(spacing: 8) { ProgressView(); Text(title) }
        } else {
            Label(title, systemImage: systemImage)
        }
    }
}

/// Screens to cook from keep the phone awake. Counted, so going from one
/// such screen to another doesn't let it sleep whichever leaves last.
@MainActor
private enum Awake {
    static var screens = 0 {
        didSet { UIApplication.shared.isIdleTimerDisabled = screens > 0 }
    }
}

extension View {
    func keepsScreenAwake() -> some View {
        onAppear { Awake.screens += 1 }.onDisappear { Awake.screens -= 1 }
    }
}

extension String {
    /// "produce" → "Produce"
    var titled: String { prefix(1).uppercased() + dropFirst() }
}
