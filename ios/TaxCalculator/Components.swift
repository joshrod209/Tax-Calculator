import SwiftUI
import TaxEngine

/// Dollar amount field that updates its binding on every keypad press, so results stay live.
/// Tapping it opens the Glowline keypad (no system keyboard); while it's being edited the
/// amount sits in a lit glass chip.
/// With `limit`, an entry above it is capped there: the field shakes once, the phone gives a
/// warning haptic and a note says why, so the number never changes silently.
struct CurrencyField: View {
    let title: String
    @Binding var value: Double
    var caption: String?
    var accessibilityID: String?
    var limit: Double? = nil
    /// Shown when an entry is capped; defaults to "Capped at the $X limit"
    var capMessage: String? = nil

    @State private var text = ""
    @State private var capped = false
    @State private var shakes = 0
    @State private var caretOn = true
    @Environment(KeypadController.self) private var keypad
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fieldID: String { accessibilityID ?? title }
    private var isActive: Bool { keypad.activeID == fieldID }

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
                amount
                    .modifier(ShakeEffect(shakes: CGFloat(shakes)))
            }
            if capped, let limit {
                Text(capMessage ?? "Capped at the \(formatMoney(limit)) limit")
                    .font(.caption)
                    .foregroundStyle(Color.caution)
                    .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
            }
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: activate)
        .id(fieldID)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(value == 0 ? "empty" : formatMoney(value))
        .accessibilityHint(isActive ? "Editing with the number pad" : "Opens the number pad")
        .accessibilityIdentifier(fieldID)
        .accessibilityAction { activate() }
        .onAppear { text = Self.display(value) }
        .sensoryFeedback(.warning, trigger: shakes)
        .onChange(of: text) { _, newText in
            let parsed = Self.parse(newText)
            if let limit, parsed > limit {
                capped = true
                text = isActive ? Self.raw(limit) : Self.display(limit)
                if value != limit { value = limit }
                if isActive { keypad.show(Self.raw(limit)) }
                if reduceMotion { shakes += 1 } else { withAnimation(.linear(duration: 0.32)) { shakes += 1 } }
                AccessibilityNotification.Announcement(capMessage ?? "Capped at the \(formatMoney(limit)) limit").post()
                return
            }
            if parsed != value { value = parsed }
            if isActive { keypad.show(newText) }
        }
        .onChange(of: value) { _, newValue in
            // Value changed from outside (slider, reset, a lower limit)
            if Self.parse(text) != newValue { text = isActive ? Self.raw(newValue) : Self.display(newValue) }
            if capped, let limit, newValue < limit { capped = false }
        }
        .onChange(of: isActive) { _, active in
            text = active ? Self.raw(value) : Self.display(value)
            caretOn = true
        }
    }

    /// The amount: plain text at rest, a lit glass chip with a caret while editing
    @ViewBuilder private var amount: some View {
        let shown = text.isEmpty ? "0" : text
        HStack(spacing: 2) {
            Text("$").foregroundStyle(isActive ? Color.glowDim : .secondary)
            Text(shown)
                .foregroundStyle(isActive ? Color.glowInk : (text.isEmpty ? Color.secondary.opacity(0.6) : .primary))
                .contentTransition(.numericText())
            if isActive {
                Capsule().fill(Color(hex: "36e3ff"))
                    .frame(width: 2, height: 20)
                    .opacity(caretOn ? 1 : 0)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 0.55).repeatForever()) { caretOn = false }
                    }
            }
        }
        .font(.body.monospacedDigit())
        .lineLimit(1)
        .frame(minWidth: 90, alignment: .trailing)
        .padding(.horizontal, isActive ? 10 : 0)
        .padding(.vertical, isActive ? 6 : 0)
        .modifier(ActiveGlow(active: isActive))
    }

    private func activate() {
        keypad.activate(id: fieldID, title: title, display: Self.raw(value)) { key in apply(key) }
    }

    private func apply(_ key: KeypadKey) {
        var t = text.filter { $0.isNumber || $0 == "." }
        switch key {
        case .digit(let d):
            if let dot = t.firstIndex(of: "."), t.distance(from: dot, to: t.endIndex) > 2 { return } // cents only
            if t == "0" { t = "" }
            guard t.filter(\.isNumber).count < 9 else { return }
            t.append(String(d))
        case .dot:
            if !t.contains(".") { t = t.isEmpty ? "0." : t + "." }
        case .delete:
            if !t.isEmpty { t.removeLast() }
        case .clear:
            t = ""
        }
        text = t
    }

    static func parse(_ text: String) -> Double {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        return max(0, Double(cleaned) ?? 0)
    }

    static func display(_ value: Double) -> String {
        value == 0 ? "" : (formatter.string(from: NSNumber(value: value)) ?? "")
    }

    /// Unformatted for editing: "80000", "1250.5"
    static func raw(_ value: Double) -> String {
        guard value != 0 else { return "" }
        return value.rounded() == value ? String(Int(value)) : String(value)
    }
}

/// Lit glass chip around the amount being edited
private struct ActiveGlow: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        // Static rim: the keypad's rim is the one that moves while editing
        if active { content.glowRim(12, glow: 0.4, spinning: false) } else { content }
    }
}

// MARK: - Glowline keypad (replaces the system keyboard on amount fields)

enum KeypadKey: Hashable {
    case digit(Int), dot, delete, clear
}

/// Which amount field the keypad is editing. One field at a time; the field hands over a
/// closure that applies each key to its own text.
@Observable
final class KeypadController {
    private(set) var activeID: String?
    private(set) var title = ""
    /// What the field shows while editing, echoed in the keypad header so the amount stays
    /// visible even when the keypad covers the field (large text sizes)
    private(set) var display = ""
    @ObservationIgnored private var handler: ((KeypadKey) -> Void)?

    func activate(id: String, title: String, display: String, handler: @escaping (KeypadKey) -> Void) {
        self.handler = handler
        self.title = title
        self.display = display
        activeID = id
    }

    func send(_ key: KeypadKey) { handler?(key) }

    func show(_ text: String) { display = text }

    func dismiss() {
        activeID = nil
        handler = nil
    }
}

/// Dark-glass number pad lit by one rotating spectrum rim. Keys light their own rim and
/// bloom while pressed, with a soft haptic tap. Hold delete to clear the amount.
struct GlowKeypad: View {
    @Environment(KeypadController.self) private var keypad
    @State private var taps = 0
    @State private var clears = 0

    private let rows: [[KeypadKey]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.dot, .digit(0), .delete],
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(keypad.title)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.glowDim)
                        .lineLimit(1)
                    Text("$" + (keypad.display.isEmpty ? "0" : keypad.display))
                        .font(.title3.weight(.medium)).monospacedDigit()
                        .foregroundStyle(Color.glowInk)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                Button("Done") { keypad.dismiss() }
                    .buttonStyle(GlowPillStyle())
                    .accessibilityHint("Closes the number pad")
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { key in
                            keyButton(key)
                        }
                    }
                }
            }
        }
        .padding(14)
        .glowRim(26)
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .environment(\.colorScheme, .dark)
        // Keys are already large targets; past this size the pad would cover the whole form
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: taps)
        .sensoryFeedback(.impact(weight: .medium), trigger: clears)
    }

    @ViewBuilder private func keyButton(_ key: KeypadKey) -> some View {
        let button = Button {
            keypad.send(key)
            taps += 1
        } label: {
            switch key {
            case .digit(let d): Text("\(d)")
            case .dot: Text(".")
            case .delete: Image(systemName: "delete.left").font(.title3.weight(.medium))
            case .clear: EmptyView()
            }
        }
        .buttonStyle(GlowKeyStyle())

        switch key {
        case .digit(let d):
            button.accessibilityLabel("\(d)")
        case .dot:
            button.accessibilityLabel("Decimal point")
        case .delete:
            button
                .accessibilityLabel("Delete")
                .accessibilityHint("Hold to clear the amount")
                .accessibilityAction(named: "Clear amount") { keypad.send(.clear); clears += 1 }
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                        keypad.send(.clear)
                        clears += 1
                    }
                )
        case .clear:
            EmptyView()
        }
    }
}

/// A glass key: hairline edge at rest; spectrum edge, bloom and a springy press while held
struct GlowKeyStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let pressed = configuration.isPressed
        let spectrum = AngularGradient(colors: glowSpec, center: .center)
        configuration.label
            .font(.title2.weight(.medium))
            .foregroundStyle(Color.glowInk)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(shape.fill(Color.white.opacity(pressed ? 0.10 : 0.05)))
            .overlay(
                shape.strokeBorder(
                    pressed ? AnyShapeStyle(spectrum) : AnyShapeStyle(Color.white.opacity(0.08)),
                    lineWidth: pressed ? 1.5 : 1
                )
            )
            .background(shape.fill(spectrum).blur(radius: 12).opacity(pressed ? 0.55 : 0))
            .scaleEffect(pressed && !reduceMotion ? 0.95 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: pressed)
            .contentShape(shape)
    }
}

/// Small pill with a static spectrum edge (the keypad's Done)
struct GlowPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.glowInk)
            .padding(.horizontal, 18)
            .frame(minHeight: 36)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.16 : 0.08)))
            .overlay(Capsule().strokeBorder(AngularGradient(colors: glowSpec, center: .center), lineWidth: 1.2))
            .padding(.vertical, 4) // 44pt touch target
            .contentShape(Capsule())
    }
}

/// Count stepper whose label moves above the control at accessibility text sizes,
/// so the label never hyphenates beside the − / + buttons.
struct CountStepper: View {
    let title: String
    @Binding var value: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Text(title)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            HStack(spacing: 12) {
                Text("\(value)").monospacedDigit()
                    .foregroundStyle(value == 0 ? Color.glowDim : Color.glowInk)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: value)
                GlowStepper(value: $value, range: 0...20)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value < 20 { value += 1 }
            case .decrement: if value > 0 { value -= 1 }
            @unknown default: break
            }
        }
    }
}

/// Glowline − / + pill: glass with a hairline edge; each half lights a spectrum edge while pressed
struct GlowStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 0) {
            step("minus", enabled: value > range.lowerBound) { value -= 1 }
            Rectangle().fill(Color.glowLine).frame(width: 1, height: 18)
            step("plus", enabled: value < range.upperBound) { value += 1 }
        }
        .background(Capsule().fill(Color.glowRaised))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .sensoryFeedback(.selection, trigger: value)
    }

    private func step(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.semibold))
        }
        .buttonStyle(GlowStepStyle())
        .disabled(!enabled)
    }
}

struct GlowStepStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let spectrum = AngularGradient(colors: glowSpec, center: .center)
        configuration.label
            .foregroundStyle(isEnabled ? Color.glowInk : Color(hex: "55556a"))
            .frame(width: 46, height: 36)
            .background(Capsule().fill(spectrum).blur(radius: 8).opacity(pressed ? 0.5 : 0))
            .overlay(Capsule().strokeBorder(spectrum, lineWidth: 1.2).opacity(pressed ? 1 : 0))
            .scaleEffect(pressed && !reduceMotion ? 0.92 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: pressed)
            .contentShape(Capsule())
            .padding(.vertical, 4) // 44pt touch target
    }
}

/// Glowline segmented control (kit 2 "tab bar with sliding glow bar"): the selected option
/// is a lit glass pill that slides between choices.
struct GlowSegmented<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    if reduceMotion { selection = option.value }
                    else { withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { selection = option.value } }
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(selected ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(selected ? Color.glowInk : Color.glowDim)
                        // A year never wraps mid-number; it shrinks a little at the largest sizes
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if selected {
                                let spectrum = AngularGradient(colors: glowSpec, center: .center)
                                Capsule()
                                    .fill(LinearGradient(colors: [Color(hex: "1e1e2a"), Color(hex: "12121a")], startPoint: .top, endPoint: .bottom))
                                    .overlay(Capsule().strokeBorder(spectrum, lineWidth: 1.2))
                                    .background(Capsule().fill(spectrum).blur(radius: 10).opacity(0.35))
                                    .matchedGeometryEffect(id: "glow-selection", in: ns)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Color.glowRaised.opacity(0.6)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .sensoryFeedback(.selection, trigger: selection)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Glowline picker: the current choice sits in a glass pill with a spectrum chevron. Tapping it
/// opens the choices right inside the row as dark glass options, the chosen one lit by a
/// spectrum edge, in place of the system's grey pop-up menu (which apps can't restyle).
struct GlowMenuPicker<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    @State private var open = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: String { options.first { $0.value == selection }?.label ?? "" }
    private var spring: Animation? { reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.8) }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        VStack(alignment: .leading, spacing: 12) {
            layout {
                Text(title)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                Button { withAnimation(spring) { open.toggle() } } label: {
                    HStack(spacing: 8) {
                        Text(current)
                            .foregroundStyle(Color.glowInk)
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(LinearGradient(colors: [Color(hex: "b36bff"), Color(hex: "36e3ff")], startPoint: .top, endPoint: .bottom))
                            .rotationEffect(.degrees(open ? 180 : 0))
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule().fill(Color.glowRaised))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(open ? 0.18 : 0.08), lineWidth: 1))
                    .padding(.vertical, 4) // 44pt touch target
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityValue(current)
                .accessibilityHint(open ? "Hides the choices" : "Shows the choices")
            }

            if open {
                VStack(spacing: 6) {
                    ForEach(options, id: \.value) { option in
                        GlowOptionRow(label: option.label, selected: option.value == selection) {
                            selection = option.value
                            withAnimation(spring) { open = false }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// One choice in a GlowMenuPicker: dark glass, a spectrum edge and soft bloom when chosen.
private struct GlowOptionRow: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let spectrum = AngularGradient(colors: glowSpec, center: .center)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: action) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.glowInk : Color.glowDim)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.positive)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(shape.fill(selected ? Color(hex: "1a1a26") : Color.glowRaised.opacity(0.6)))
            .overlay {
                if selected { shape.strokeBorder(spectrum, lineWidth: 1.2) }
                else { shape.strokeBorder(Color.white.opacity(0.06), lineWidth: 1) }
            }
            .background(shape.fill(spectrum).blur(radius: 10).opacity(selected ? 0.3 : 0))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Form section header in Glowline's label style: small, tracked caps in the dim ink.
struct GlowSectionHeader: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.footnote.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(Color.glowDim)
            .textCase(nil)
            // Room above, so a header never crowds the previous section's footer note
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Glowline page title, in place of the system large title: a small caps line saying what the
/// estimate covers, the title in the take-home number's type, and a short spectrum line with a
/// soft bloom as the page's one accent. Reports when it has scrolled under the top bar, so
/// glowPageChrome can show the compact title there.
struct GlowPageHeader: View {
    let title: String
    let eyebrow: String
    @Binding var scrolledAway: Bool

    var body: some View {
        let spectrum = LinearGradient(colors: Array(glowSpec.dropLast()), startPoint: .leading, endPoint: .trailing)
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(Color.glowDim)
            Text(title)
                .font(.largeTitle.weight(.semibold))
                .tracking(-0.8)
                .foregroundStyle(Color.glowInk)
            Capsule()
                .fill(spectrum)
                .frame(width: 56, height: 3)
                .background(Capsule().fill(spectrum).blur(radius: 6).opacity(0.8))
                .padding(.top, 4)
                .accessibilityHidden(true)
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        // Gone once the title's bottom passes under the navigation bar
        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).maxY < 0 } action: { gone in
            if gone != scrolledAway { withAnimation(.easeOut(duration: 0.2)) { scrolledAway = gone } }
        }
    }
}

extension View {
    /// Navigation bar for a page that shows a GlowPageHeader: no system large title; the title
    /// appears small in the bar only once the header has scrolled away.
    func glowPageChrome(_ title: String, showTitle: Bool) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.glowInk)
                        .opacity(showTitle ? 1 : 0)
                        .accessibilityHidden(!showTitle)
                }
            }
    }
}

/// "2026 Tax Year · Federal + California": what the estimate covers
func coverageLine(_ inputs: TaxInputs) -> String {
    "\(String(inputs.year.rawValue)) Tax Year · Federal\(inputs.state == .CA ? " + California" : "")"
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
                .foregroundStyle(Color.glowDim)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Glowline cell: dark glass, hairline edge, no rim (the summary card is the one lit object)
        .background(Color.glowCell, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.glowLine, lineWidth: 1))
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
    // The app runs in Glowline's dark-only theme (TaxCalculatorApp forces dark), so these are
    // single values. Contrast figures are against the ground #050507 / cell #0e0e14.
    /// Ground behind everything
    static let glowGround = Color(hex: "050507")
    /// Grouped cells and cards. A step lighter than the skill's #08080c so groups read on the ground
    static let glowCell = Color(hex: "0e0e14")
    /// Hairline dividers and card edges
    static let glowLine = Color(hex: "16161e")
    /// Glass fill for raised controls (stepper, year switcher)
    static let glowRaised = Color(hex: "16161f")

    /// Summary tile fallback (the tile itself uses glowRim)
    static let tile = Color(hex: "16161f")
    static let onTileMuted = Color(hex: "8a8a99")
    /// Interactive tint: the skill's focus blue #8fb4ff, 9.3:1
    static let action = Color(hex: "8fb4ff")
    static let hairline = Color(hex: "16161e")

    // Status text, all well over 4.5:1 on the dark ground
    static let positive = Color(hex: "7dffc4") // Glowline success mint, 15.6:1
    static let caution = Color(hex: "ffb86b")  // 11.3:1
    static let negative = Color(hex: "ff6b81") // 7.0:1
    static let info = Color(hex: "8fb4ff")     // 9.3:1

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// Horizontal shake for a rejected entry (from the Code Shake moment). Driven by an
/// incrementing count, so each new rejection plays it again.
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        // Two swings that fade out over each whole step of `shakes`
        let t = shakes - shakes.rounded(.down)
        let amplitude = 5 * (1 - t)
        return ProjectionTransform(CGAffineTransform(translationX: amplitude * sin(t * .pi * 4), y: 0))
    }
}

/// A point on the contribution slider worth landing on, such as the amount that
/// drops taxable income into a lower bracket.
struct SliderStop: Equatable {
    let value: Double
    let label: String
}

/// Drag to try contribution amounts (from the Notch Slider moment). Snaps to $0, the
/// limit and any stops, with a selection tick each time it lands on one. Drawn by hand
/// so the stop marks line up exactly with where the thumb lands; VoiceOver adjusts it
/// with swipe up/down like a system slider.
struct ContributionSlider: View {
    let title: String
    @Binding var value: Double
    let limit: Double
    var step: Double = 100
    var stops: [SliderStop] = []

    private let thumb: CGFloat = 28
    private var visibleStops: [SliderStop] { stops.filter { $0.value > 0 && $0.value < limit } }
    private var snapTargets: [Double] { [0, limit] + visibleStops.map(\.value) }

    private func fraction(_ v: Double) -> CGFloat { limit > 0 ? CGFloat(min(max(v / limit, 0), 1)) : 0 }

    private func set(_ raw: Double) {
        let snapRange = limit * 0.025
        let target = snapTargets.first { abs(raw - $0) <= snapRange }
        let next = min(max(target ?? (raw / step).rounded() * step, 0), limit)
        if next != value { value = next }
    }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let travel = geo.size.width - thumb
                let x = { (v: Double) in thumb / 2 + travel * fraction(v) }
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.12))
                        .frame(height: 4)
                        .padding(.horizontal, thumb / 2)
                    // Glowline spectrum fill: the colors sit along the whole track and are
                    // revealed up to the value, with a soft bloom underneath
                    let filled = max(0, x(value) - thumb / 2)
                    let spectrum = LinearGradient(colors: glowSpec, startPoint: .leading, endPoint: .trailing)
                    spectrum
                        .frame(width: travel, height: 6)
                        .blur(radius: 6).opacity(0.5)
                        .mask(alignment: .leading) { Rectangle().frame(width: filled + 8) }
                        .offset(x: thumb / 2)
                    spectrum
                        .frame(width: travel, height: 4)
                        .mask(alignment: .leading) { Capsule().frame(width: filled) }
                        .offset(x: thumb / 2)
                    ForEach(visibleStops, id: \.label) { stop in
                        Capsule().fill(Color.primary.opacity(0.55))
                            .frame(width: 2, height: 12)
                            .position(x: x(stop.value), y: geo.size.height / 2)
                    }
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: "16161f"), Color(hex: "0a0a10")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().strokeBorder(AngularGradient(colors: glowSpec, center: .center), lineWidth: 1.5))
                        .overlay(Circle().fill(Color.glowInk).frame(width: 6, height: 6))
                        .frame(width: thumb, height: thumb)
                        .position(x: x(value), y: geo.size.height / 2)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { g in
                            guard travel > 0 else { return }
                            set(Double((g.location.x - thumb / 2) / travel) * limit)
                        }
                )
            }
            .frame(height: 44)

            GeometryReader { geo in
                let travel = geo.size.width - thumb
                let nearStart = visibleStops.contains { $0.value / limit < 0.18 }
                let nearEnd = visibleStops.contains { $0.value / limit > 0.82 }
                ZStack(alignment: .topLeading) {
                    if !nearStart { Text("$0").fixedSize().position(x: thumb / 2, y: 7) }
                    ForEach(visibleStops, id: \.label) { stop in
                        Text(stop.label).fontWeight(.semibold).foregroundStyle(.primary)
                            .fixedSize()
                            .position(x: thumb / 2 + travel * fraction(stop.value), y: 7)
                    }
                    if !nearEnd { Text("Max").fixedSize().position(x: geo.size.width - thumb / 2, y: 7) }
                }
            }
            .frame(height: 14)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) amount")
        .accessibilityValue(formatMoney(value) + (visibleStops.first.map { ". \($0.label) at \(formatMoney($0.value))" } ?? ""))
        .accessibilityAdjustableAction { direction in
            // Swipes move a twentieth of the range, landing on stops along the way
            let jump = max(step, (limit / 20 / step).rounded() * step)
            switch direction {
            case .increment: set(value + jump)
            case .decrement: set(value - jump)
            @unknown default: break
            }
        }
        // A tick only when the thumb lands on $0, the limit or a stop
        .sensoryFeedback(.selection, trigger: value) { old, new in old != new && snapTargets.contains(new) }
    }
}

/// Where taxable income sits inside its bracket.
struct BracketPositionInfo: Equatable {
    let ratePercent: Int
    /// Taxable income where this bracket starts (the previous bracket's top)
    let lower: Double
    /// Top of this bracket; nil for the open-ended top bracket
    let upper: Double?
    let into: Double
    let until: Double?
    let nextRatePercent: Int?
    let previousRatePercent: Int?
    var progress: Double { upper.map { into / ($0 - lower) } ?? 1 }
}

/// Mirrors bracketPosition in lib/utils.ts.
func bracketPosition(taxableIncome: Double, filingStatus: FilingStatus, year: TaxYear) -> BracketPositionInfo {
    let brackets = getTaxYearData(year).brackets[filingStatus]
    let taxable = max(0, taxableIncome)
    var lower = 0.0
    for (i, b) in brackets.enumerated() {
        if taxable <= b.max || i == brackets.count - 1 {
            let upper: Double? = b.max.isInfinite ? nil : b.max
            return BracketPositionInfo(
                ratePercent: Int((b.rate * 100).rounded()),
                lower: lower,
                upper: upper,
                into: taxable - lower,
                until: upper.map { $0 - taxable },
                nextRatePercent: i + 1 < brackets.count ? Int((brackets[i + 1].rate * 100).rounded()) : nil,
                previousRatePercent: i > 0 ? Int((brackets[i - 1].rate * 100).rounded()) : nil
            )
        }
        lower = b.max
    }
    preconditionFailure("brackets are never empty")
}

/// Bracket bar (adapted from the Tide Progress moment): how far through the current
/// bracket taxable income is, and how much room is left before the next one.
struct BracketMeter: View {
    let position: BracketPositionInfo

    private var trailing: String {
        guard let until = position.until, let next = position.nextRatePercent else { return "Top bracket" }
        return until < 1 ? "Top of the \(position.ratePercent)% bracket" : "\(formatMoney(until)) until \(next)%"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(position.ratePercent)% Bracket").foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text(trailing).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            GeometryReader { geo in
                let filled = geo.size.width * min(1, max(0, position.progress))
                let spectrum = LinearGradient(colors: glowSpec, startPoint: .leading, endPoint: .trailing)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    // Spectrum across the whole bracket, revealed up to where income sits
                    spectrum.blur(radius: 5).opacity(0.5)
                        .mask(alignment: .leading) { Rectangle().frame(width: filled + 6) }
                    spectrum
                        .mask(alignment: .leading) { Capsule().frame(width: filled) }
                }
            }
            .frame(height: 6)
            .animation(.smooth(duration: 0.5), value: position.progress)
            Text("\(formatMoney(position.into)) of taxable income is taxed at \(position.ratePercent)%")
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tax bracket")
        .accessibilityValue("\(position.ratePercent) percent. \(formatMoney(position.into)) of taxable income is in it. \(trailing).")
    }
}

/// "+$1,650" / "−$220" chip for the change in take-home pay over a burst of edits
/// (from the Odometer Stepper moment). Clears about 2 seconds after the last edit and
/// then announces the change once to VoiceOver.
struct ChangeBadge: View {
    let value: Double
    var announce = false
    /// Glowline glass chip (for the summary bar): mint for increases, ink for decreases
    var glass = false
    /// Tells the host when a change is showing, e.g. to brighten its glow
    var onActiveChange: ((Bool) -> Void)? = nil

    @State private var base: Double?
    @State private var previous: Double?
    @State private var delta: Double?
    @State private var settleTask: Task<Void, Never>?

    var body: some View {
        Group {
            if let delta {
                Text("\(delta > 0 ? "↑ +" : "↓ −")\(formatMoney(abs(delta)))")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                    .lineLimit(1).fixedSize()
                    .foregroundStyle(glass ? (delta > 0 ? Color(hex: "7dffc4") : Color.glowInk) : (delta > 0 ? Color.positive : Color.primary))
                    .shadow(color: glass && delta > 0 ? Color(hex: "36e3ff").opacity(0.6) : .clear, radius: 5)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(glass ? AnyShapeStyle(Color(hex: "16161f")) : AnyShapeStyle((delta > 0 ? Color.positive : Color.primary).opacity(0.12)), in: Capsule())
                    .overlay(glass ? Capsule().strokeBorder(AngularGradient(colors: glowSpec, center: .center), lineWidth: 1) : nil)
                    .transition(.opacity)
            }
        }
        .accessibilityHidden(true)
        .animation(.easeOut(duration: 0.2), value: delta == nil)
        .onChange(of: delta == nil) { _, isNil in onActiveChange?(!isNil) }
        .onAppear { previous = value }
        .onChange(of: value) { old, new in
            if base == nil { base = previous ?? old }
            previous = new
            let d = new - (base ?? old)
            delta = abs(d) < 0.5 ? nil : d
            settleTask?.cancel()
            settleTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.2))
                guard !Task.isCancelled else { return }
                if announce, abs(d) >= 0.5 {
                    AccessibilityNotification.Announcement(
                        "Take-home pay \(d > 0 ? "up" : "down") \(formatMoney(abs(d))), now \(formatMoney(new))"
                    ).post()
                }
                base = nil
                delta = nil
            }
        }
    }
}

// MARK: - TRIAL: Glowline (glowline-ui skill) on the take-home card only

extension Color {
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&value)
        self.init(red: Double((value >> 16) & 0xff) / 255, green: Double((value >> 8) & 0xff) / 255, blue: Double(value & 0xff) / 255)
    }
    /// Glowline ink on the dark glass (16:1)
    static let glowInk = Color(hex: "f4f4f7")
    /// #8a8a99: the skill's dim #7d7d8c is 4.4:1 on the lighter end of the glass
    static let glowDim = Color(hex: "8a8a99")
}

let glowSpec: [Color] = ["ff9a3c", "ff4d8d", "b36bff", "5b8cff", "36e3ff", "ffd86b", "ff9a3c"].map { Color(hex: $0) }

/// Dark glass lit by one slowly rotating spectrum rim plus a soft bloom. The angle comes
/// from time (AngularGradient angles don't animate reliably) and freezes under Reduce Motion.
struct GlowRim: ViewModifier {
    var radius: CGFloat = 22
    var glow: Double = 0.45
    /// false holds the rim still (one light at a time: e.g. while the keypad is lit)
    var spinning = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion || !spinning
        TimelineView(.animation(paused: still)) { tl in
            let deg = still ? 0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 7) / 7 * 360
            let grad = AngularGradient(colors: glowSpec, center: .center, angle: .degrees(deg))
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            content
                .background(shape.fill(LinearGradient(colors: [Color(hex: "16161f"), Color(hex: "0a0a10")], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(shape.strokeBorder(grad, lineWidth: 1.5))
                .background(shape.fill(grad).padding(6).blur(radius: 18).opacity(glow))
        }
    }
}

extension View {
    func glowRim(_ radius: CGFloat = 22, glow: Double = 0.45, spinning: Bool = true) -> some View {
        modifier(GlowRim(radius: radius, glow: glow, spinning: spinning))
    }
}

/// Glow toggle (Glowline kit 2): the track fills with the spectrum and blooms when on;
/// the knob position carries the state too, so it never relies on color alone.
/// Disabled (`.disabled(true)`), the track dims and taps do nothing; the label stays readable,
/// since its caption says why the switch is locked.
struct GlowToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        GlowToggle(configuration: configuration)
    }
}

private struct GlowToggle: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    /// The haptic follows taps rather than the value, so a switch that turns on by itself
    /// (a 401(k) amount locking plan coverage on) stays quiet
    @State private var taps = 0

    var body: some View {
        let on = configuration.isOn
        let spectrum = LinearGradient(colors: glowSpec, startPoint: .leading, endPoint: .trailing)
        HStack {
            configuration.label
            Spacer(minLength: 12)
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? AnyShapeStyle(spectrum) : AnyShapeStyle(Color.primary.opacity(0.12)))
                Circle()
                    .fill(Color.white) // white in both modes, like the system switch
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
                    .padding(2)
            }
            .frame(width: 51, height: 31)
            .background(Capsule().fill(spectrum).blur(radius: 8).opacity(on ? 0.55 : 0))
            .opacity(isEnabled ? 1 : 0.45)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { toggle() }
        .sensoryFeedback(.selection, trigger: taps)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAction { toggle() }
    }

    private func toggle() {
        guard isEnabled else { return }
        configuration.isOn.toggle()
        taps += 1
    }
}

/// A toggle's title with an optional caption under it, styled like CurrencyField's caption.
struct ToggleLabel: View {
    let title: String
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
