import SwiftUI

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

extension String {
    /// "produce" → "Produce"
    var titled: String { prefix(1).uppercased() + dropFirst() }
}
