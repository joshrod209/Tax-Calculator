import SwiftUI

@main
struct TaxCalculatorApp: App {
    @State private var model = CalculatorModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                // Glowline is a night style: the whole app runs dark
                .preferredColorScheme(.dark)
        }
    }
}
