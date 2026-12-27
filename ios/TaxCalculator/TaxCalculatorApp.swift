import SwiftUI
import TaxEngine

@main
struct TaxCalculatorApp: App {
    @State private var model = CalculatorModel(store: .standard)
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                // Glowline is a night style: the whole app runs dark
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.save() }
        }
    }
}
