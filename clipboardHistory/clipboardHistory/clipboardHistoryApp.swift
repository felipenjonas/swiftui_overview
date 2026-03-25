import SwiftUI

@main
struct ClipboardHistoryApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar) // Opcional: deixa a janela mais limpa
        .commands {
            // Remove comandos padrão se quiser simplificar
        }
    }
}
