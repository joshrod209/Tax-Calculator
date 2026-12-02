import SwiftUI
import TaxEngine

/// Dollar amount field that updates its binding on every keystroke, so results stay live.
struct CurrencyField: View {
    let title: String
    @Binding var value: Double
    var caption: String?
    var accessibilityID: String?

    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        return f
    }()

    var body: some View {
        // Label beside the amount normally; label above it at accessibility text sizes,
        // so neither one has to wrap mid-word
        let rowLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 4) {
            rowLayout {
                Text(title)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 12) }
                HStack(spacing: 2) {
                    Text("$").foregroundStyle(.secondary)
                    TextField("0", text: $text)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .focused($isFocused)
                        .frame(minWidth: 90)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityIdentifier(accessibilityID ?? title)
                        .accessibilityLabel(title)
                }
                .font(.body.monospacedDigit())
            }
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { text = Self.display(value) }
        .onChange(of: text) { _, newText in
            let parsed = Self.parse(newText)
            if parsed != value { value = parsed }
        }
        .onChange(of: value) { _, newValue in
            // Value changed from outside (clamped to a limit, or reset)
            if Self.parse(text) != newValue { text = Self.display(newValue) }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { text = Self.display(value) }
        }
    }

    static func parse(_ text: String) -> Double {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        return max(0, Double(cleaned) ?? 0)
    }

    static func display(_ value: Double) -> String {
        value == 0 ? "" : (formatter.string(from: NSNumber(value: value)) ?? "")
    }
}

/// Count stepper whose label moves above the control at accessibility text sizes,
/// so the label never hyphenates beside the − / + buttons.
struct CountStepper: View {
    let title: String
    @Binding var value: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                Stepper(value: $value, in: 0...20) {
                    Text("\(value)").monospacedDigit()
                }
                .accessibilityLabel(title)
                .accessibilityValue("\(value)")
            }
        } else {
            Stepper(value: $value, in: 0...20) {
                LabeledContent(title, value: "\(value)")
            }
        }
    }
}

/// Label + value row used throughout the results.
struct AmountRow: View {
    let label: String
    let value: String
    var emphasized = false
    var valueColor: Color = .primary

    var body: some View {
        HStack {
            Text(label)
                .fontWeight(emphasized ? .semibold : .regular)
                .foregroundStyle(emphasized ? .primary : .secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(valueColor)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rounded card container for the results screen.
struct Card<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        // DESIGN.md store-utility-card: 18pt radius, hairline border, no shadow
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.hairline, lineWidth: 1))
    }
}

/// Tinted call-out used for recommendations and tips.
struct Callout<Content: View>: View {
    var tint: Color = .gray
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .font(.subheadline)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

extension Color {
    // DESIGN.md tokens
    /// Near-black summary tile: surface-tile-1 #272729 (light), surface-tile-2 #2a2a2c (dark, a step up from black)
    static let tile = adaptive(light: UIColor(red: 0.153, green: 0.153, blue: 0.161, alpha: 1), dark: UIColor(red: 0.165, green: 0.165, blue: 0.173, alpha: 1))
    /// body-muted #cccccc, secondary text on the tile (9.3:1)
    static let onTileMuted = Color(red: 0.8, green: 0.8, blue: 0.8)
    /// Action Blue #0066cc (light) / Sky Link Blue #2997ff (dark): the single interactive color
    static let action = adaptive(light: UIColor(red: 0.0, green: 0.4, blue: 0.8, alpha: 1), dark: UIColor(red: 0.161, green: 0.592, blue: 1.0, alpha: 1))
    /// hairline #e0e0e0 (light); system separator in dark
    static let hairline = adaptive(light: UIColor(red: 0.878, green: 0.878, blue: 0.878, alpha: 1), dark: .separator)

    // Status colors for text. The system greens, oranges and reds are too light on white
    // (#34C759 is 2.2:1), so light mode uses darker shades that clear 4.5:1 on white,
    // grouped gray and their own 12% tint; dark mode keeps the system colors.
    static let positive = adaptive(light: UIColor(red: 0.118, green: 0.478, blue: 0.204, alpha: 1), dark: .systemGreen) // #1E7A34, 5.4:1
    static let caution = adaptive(light: UIColor(red: 0.604, green: 0.290, blue: 0.0, alpha: 1), dark: .systemOrange)   // #9A4A00, 6.3:1
    static let negative = adaptive(light: UIColor(red: 0.753, green: 0.078, blue: 0.106, alpha: 1), dark: .systemRed)   // #C0141B, 6.3:1
    static let info = adaptive(light: UIColor(red: 0.0, green: 0.349, blue: 0.780, alpha: 1), dark: .systemBlue)        // #0059C7, 6.5:1

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}
