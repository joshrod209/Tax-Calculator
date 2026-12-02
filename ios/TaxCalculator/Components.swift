import SwiftUI
import TaxEngine

/// Dollar amount field that updates its binding on every keystroke, so results stay live.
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
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        .onTapGesture { isFocused = true }
        .onAppear { text = Self.display(value) }
        .sensoryFeedback(.warning, trigger: shakes)
        .onChange(of: text) { _, newText in
            let parsed = Self.parse(newText)
            if let limit, parsed > limit {
                capped = true
                text = Self.display(limit)
                if value != limit { value = limit }
                if reduceMotion { shakes += 1 } else { withAnimation(.linear(duration: 0.32)) { shakes += 1 } }
                AccessibilityNotification.Announcement(capMessage ?? "Capped at the \(formatMoney(limit)) limit").post()
                return
            }
            if parsed != value { value = parsed }
        }
        .onChange(of: value) { _, newValue in
            // Value changed from outside (slider, reset, a lower limit)
            if Self.parse(text) != newValue { text = Self.display(newValue) }
            if capped, let limit, newValue < limit { capped = false }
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
                    Capsule().fill(Color.action)
                        .frame(width: max(0, x(value) - thumb / 2), height: 4)
                        .offset(x: thumb / 2)
                    ForEach(visibleStops, id: \.label) { stop in
                        Capsule().fill(Color.primary.opacity(0.55))
                            .frame(width: 2, height: 12)
                            .position(x: x(stop.value), y: geo.size.height / 2)
                    }
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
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
    /// Solid background for when the badge floats over other content
    var opaque = false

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
                    .foregroundStyle(delta > 0 ? Color.positive : Color.primary)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background((delta > 0 ? Color.positive : Color.primary).opacity(0.12), in: Capsule())
                    .background(opaque ? Color(.systemBackground) : .clear, in: Capsule())
                    .overlay(opaque ? Capsule().strokeBorder(Color.hairline, lineWidth: 1) : nil)
                    .transition(.opacity)
            }
        }
        .accessibilityHidden(true)
        .animation(.easeOut(duration: 0.2), value: delta == nil)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let deg = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 7) / 7 * 360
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
    func glowRim(_ radius: CGFloat = 22, glow: Double = 0.45) -> some View { modifier(GlowRim(radius: radius, glow: glow)) }
}
