import SwiftUI
import TaxEngine

struct ContentView: View {
    enum Tab: Hashable { case inputs, results }

    @Environment(CalculatorModel.self) private var model
    @State private var keypad = KeypadController()
    @State private var tab: Tab = {
        #if DEBUG
        // Screenshot helper: `-initialTab results`
        if UserDefaults.standard.string(forKey: "initialTab") == "results" { return .results }
        #endif
        return .inputs
    }()

    /// What the estimate covers, under the large title: "2026 Tax Year · Federal + California"
    private var subtitle: String {
        "\(String(model.inputs.year.rawValue)) Tax Year · Federal\(model.inputs.state == .CA ? " + California" : "")"
    }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                InputFormView()
                    .navigationTitle("Calculator")
                    .glowSubtitle(subtitle)
                    .safeAreaInset(edge: .bottom) {
                        VStack(spacing: 10) {
                            if let result = model.result {
                                LiveSummaryBar(result: result, quiet: keypad.activeID != nil) { keypad.dismiss(); tab = .results }
                            } else if keypad.activeID != nil {
                                // Holds the bar's place while the first digit is typed, so the
                                // bottom area doesn't re-lay out under the user's fingers
                                SummaryPlaceholderBar()
                            }
                            // The Glowline keypad stands in for the system keyboard on amount fields
                            if keypad.activeID != nil {
                                GlowKeypad()
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                        // Quick and without overshoot: keys still moving under a finger miss taps
                        .animation(.easeOut(duration: 0.2), value: keypad.activeID == nil)
                    }
                    // The keypad takes the tab bar's place while it's up
                    .toolbar(keypad.activeID == nil ? .visible : .hidden, for: .tabBar)
            }
            .tabItem { Label("Calculator", systemImage: "square.and.pencil") }
            .tag(Tab.inputs)

            NavigationStack {
                ResultsView()
                    .navigationTitle("Results")
                    .glowSubtitle(subtitle)
            }
            .tabItem { Label("Results", systemImage: "chart.pie") }
            .tag(Tab.results)
        }
        .tint(Color.action)
        .environment(keypad)
        .onChange(of: tab) { _, _ in keypad.dismiss() }
    }
}

/// Pinned above the tab bar while editing, so the estimate is visible as you type.
/// Glowline glass bar: one rotating spectrum rim; the bloom brightens while the take-home
/// is changing (the change badge is up), so the light marks cause and effect.
struct LiveSummaryBar: View {
    let result: TaxCalculationResult
    /// The keypad is open: hold this rim still so only one light moves
    var quiet = false
    let onTap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var changing = false

    private func stat(_ label: String, _ value: String, id: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(Color.glowDim)
            Text(value).font(.headline).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .accessibilityIdentifier(id ?? label)
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Take-Home").font(.caption).foregroundStyle(Color.glowDim)
                    Text(formatMoney(result.takeHomePay)).font(.headline).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("summaryTakeHome")
                }
                // At accessibility text sizes the bar shows take-home only, so it never
                // grows to cover the form; the full numbers are one tap away.
                if !typeSize.isAccessibilitySize {
                    stat(result.netIncomeTax < 0 ? "Fed. Refund" : "Federal", formatMoney(abs(result.netIncomeTax)), id: "summaryTax")
                    if result.stateTax != nil {
                        stat("California", formatMoney(result.stateIncomeTax))
                    } else {
                        stat("Effective", formatPercentage(result.effectiveRate))
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.glowInk)
            }
            .foregroundStyle(Color.glowInk)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .glowRim(20, glow: changing ? 0.85 : 0.45, spinning: !quiet)
            .animation(.easeOut(duration: 0.4), value: changing)
            // Floats on the bar's top edge so it never pushes the numbers around
            .overlay(alignment: .topTrailing) {
                ChangeBadge(value: result.takeHomePay, announce: true, glass: true) { changing = $0 }
                    .offset(x: -14, y: -11)
            }
            .padding(.horizontal)
            .padding(.bottom, 6)
            .animation(.snappy, value: result.takeHomePay)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Take-home \(formatMoney(result.takeHomePay)), federal income tax \(result.netIncomeTax < 0 ? "refund" : "owed") \(formatMoney(abs(result.netIncomeTax)))\(result.stateTax != nil ? ", California income tax \(formatMoney(result.stateIncomeTax))" : "")")
        .accessibilityHint("Shows full results")
        .accessibilityAddTraits(.isButton)
    }
}

/// The summary bar before there's anything to sum up
struct SummaryPlaceholderBar: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Take-Home").font(.caption).foregroundStyle(Color.glowDim)
            Text("Enter an amount to see it").font(.headline).foregroundStyle(Color.glowInk)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glowRim(20, spinning: false)
        .padding(.horizontal)
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ContentView().environment(CalculatorModel())
}
