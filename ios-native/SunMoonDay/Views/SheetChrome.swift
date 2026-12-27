import SwiftUI

/// Shared look for the app's sheets: a dark card on a dimmed sky, sized to the
/// height of its content rather than always filling the screen.
struct SheetChrome<Content: View>: View {
    @ViewBuilder var content: Content

    @State private var contentHeight: CGFloat = 320

    private static var background: Color {
        Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x2E / 255)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(24)
            .background(
                GeometryReader { geometry in
                    Color.clear.preference(key: ContentHeightKey.self, value: geometry.size.height)
                }
            )
        }
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(ContentHeightKey.self) { height in
            // Add room for the drag indicator above the content.
            contentHeight = height + 24
        }
        .background(Self.background)
        .presentationBackground(Self.background)
        .presentationDetents([.height(contentHeight), .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

private struct ContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct SheetDivider: View {
    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.1))
            .frame(height: 1)
            .padding(.vertical, 14)
    }
}

struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .semibold))
            .tracking(1)
            .foregroundStyle(.white.opacity(0.4))
    }
}

/// A label on the left, a value on the right.
struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.5))
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(.vertical, 4)
    }
}

/// An icon in a tinted circle, with a caption and a prominent value.
struct EventRow: View {
    let symbol: String
    let tint: Color
    let label: String
    let value: String
    var detail: String?

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.15))
                    .frame(width: 40, height: 40)
                Text(symbol)
                    .font(.system(size: 19))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.5))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(value)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                    if let detail, !detail.isEmpty {
                        Text(detail)
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }
}

/// A labelled progress bar.
struct ProgressRow: View {
    let label: String
    let percent: Double
    let caption: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text("\(formattedPercent)%")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.1))
                    Capsule()
                        .fill(tint)
                        .frame(width: geometry.size.width * min(max(percent / 100, 0), 1))
                }
            }
            .frame(height: 8)
            Text(caption)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.4))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(formattedPercent) percent")
    }

    private var formattedPercent: String {
        percent == percent.rounded()
            ? String(Int(percent))
            : String(format: "%.1f", percent)
    }
}

/// The full-width button that closes a sheet.
struct CloseButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Close")
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(.white.opacity(0.85))
        }
        .buttonStyle(.plain)
        .padding(.top, 16)
    }
}
