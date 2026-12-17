import SwiftUI
import SwiftData

@main
struct FocoApp: App {
    init() {
        Aparencia.configurar()
    }

    var body: some Scene {
        WindowGroup {
            RaizView()
                .environment(Roteador.shared)
                .tint(.orange)
        }
        .modelContainer(for: [CheckIn.self, Flashcard.self, LivroSalvo.self])
    }
}

enum Aba: Hashable {
    case hoje, frances, livros, eu, progresso
}

@Observable
final class Roteador {
    static let shared = Roteador()
    var aba: Aba = .hoje
    var mostrarPausa = false
    var mostrarRespiracao = false
}

struct RaizView: View {
    @Environment(Roteador.self) private var roteador
    @Environment(\.modelContext) private var contexto
    @Environment(\.scenePhase) private var fase

    var body: some View {
        @Bindable var roteador = roteador
        TabView(selection: $roteador.aba) {
            Tab("Hoje", systemImage: "sun.max", value: Aba.hoje) { HojeView() }
            Tab("Francês", systemImage: "character.book.closed", value: Aba.frances) { FrancesView() }
            Tab("Livros", systemImage: "books.vertical", value: Aba.livros) { LivrosView() }
            Tab("Eu", systemImage: "leaf", value: Aba.eu) { EuView() }
            Tab("Progresso", systemImage: "chart.line.uptrend.xyaxis", value: Aba.progresso) { ProgressoView() }
        }
        .fullScreenCover(isPresented: $roteador.mostrarPausa) { PausaView() }
        .sheet(isPresented: $roteador.mostrarRespiracao) {
            NavigationStack { RespiracaoView(mostrarFechar: true) }
        }
        .task { BaralhoInicial.semearUmaVez(contexto) }
        .onChange(of: fase) { _, nova in
            if nova == .active { Notificacoes.reagendarSeAtivas() }
        }
    }
}
