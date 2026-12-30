import SwiftUI

@main
struct AlternaApp: App {
    @StateObject private var archivio: Archivio
    @StateObject private var coordinatore: Coordinatore
    @Environment(\.scenePhase) private var fase

    init() {
        let a = Archivio()
        _archivio = StateObject(wrappedValue: a)
        _coordinatore = StateObject(wrappedValue: Coordinatore(archivio: a))
    }

    var body: some Scene {
        WindowGroup {
            ContenutoView()
                .environmentObject(archivio)
                .environmentObject(coordinatore)
                .preferredColorScheme(.dark)
                .onAppear { coordinatore.avvia() }
                .onChange(of: fase) { nuova in
                    if nuova == .active { coordinatore.aggiornaPermessoERiprogramma(chiediSeServe: false) }
                }
        }
    }
}
