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

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                InputFormView()
                    .navigationTitle("Calculator")
                    .safeAreaInset(edge: .bottom) {
                        VStack(spacing: 10) {
                            if let result = model.result {
                                LiveSummaryBar(result: result) { keypad.dismiss(); tab = .results }
                            }
                            // The Glowline keypad stands in for the system keyboard on amount fields
                            if keypad.activeID != nil {
                                GlowKeypad()
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: keypad.activeID == nil)
                    }
                    // The keypad takes the tab bar's place while it's up
                    .toolbar(keypad.activeID == nil ? .visible : .hidden, for: .tabBar)
            }
            .tabItem { Label("Calculator", systemImage: "square.and.pencil") }
            .tag(Tab.inputs)

            NavigationStack {
                ResultsView()
                    .navigationTitle("Results")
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
struct LiveSummaryBar: View {
    let result: TaxCalculationResult
    let onTap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private func stat(_ label: String, _ value: String, id: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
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
                    Text("Take-Home").font(.caption).foregroundStyle(.secondary)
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
                Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color.action)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.hairline, lineWidth: 1))
            // Floats on the bar's top edge so it never pushes the numbers around
            .overlay(alignment: .topTrailing) {
                ChangeBadge(value: result.takeHomePay, announce: true, opaque: true)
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

#Preview {
    ContentView().environment(CalculatorModel())
}
