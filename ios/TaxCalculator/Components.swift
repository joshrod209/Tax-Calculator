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
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.12))
                    Capsule().fill(Color.primary)
                        .frame(width: geo.size.width * min(1, max(0, position.progress)))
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
struct GlowToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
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
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}
