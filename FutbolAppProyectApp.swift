import SwiftUI
import SwiftData

@main
struct FutbolAppProyectApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: PerfilUsuario.self)
    }
}
