import SwiftUI
import SwiftData

// O Foco era um app separado com @main. No app unificado o ponto de entrada é o
// AppDelegate do Aidoku, que chama `Foco.configurar()`; as telas do Foco recebem
// o ambiente delas por `.ambienteFoco()`.

enum Foco {
    /// Dados do Foco (check-ins, flashcards, livros, capítulos lidos).
    /// Arquivo próprio e sem CloudKit: o app tem a entitlement de iCloud do Aidoku,
    /// e o SwiftData tentaria sincronizar sozinho (o que não aceita `.unique`).
    static let esquema = Schema([CheckIn.self, Flashcard.self, LivroSalvo.self])

    static let container: ModelContainer = {
        let pasta = URL.applicationSupportDirectory.appending(path: "Foco", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        let configuracao = ModelConfiguration(
            "Foco",
            schema: esquema,
            url: pasta.appending(path: "Foco.store"),
            cloudKitDatabase: .none
        )
        if let container = try? ModelContainer(for: esquema, configurations: [configuracao]) {
            return container
        }
        // se o arquivo estiver corrompido, o app continua abrindo (sem persistir)
        let memoria = ModelConfiguration("FocoMemoria", schema: esquema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: esquema, configurations: [memoria])
        } catch {
            fatalError("Não foi possível criar o armazenamento do Foco: \(error)")
        }
    }()

    @MainActor
    static func configurar() {
        Aparencia.configurar()
        BaralhoInicial.semearUmaVez(container.mainContext)
    }

    @MainActor
    static func aoAtivar() {
        Notificacoes.reagendarSeAtivas()
    }
}

extension View {
    /// Ambiente que o `FocoApp` dava às telas: roteador, dados e cor de destaque.
    func ambienteFoco() -> some View {
        self
            .environment(Roteador.shared)
            .modelContainer(Foco.container)
            .tint(.orange)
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

/// Pausa e respiração, apresentadas por cima de qualquer aba (antes ficavam no RaizView).
struct ApresentacoesFoco: ViewModifier {
    @Environment(Roteador.self) private var roteador

    func body(content: Content) -> some View {
        @Bindable var roteador = roteador
        content
            .fullScreenCover(isPresented: $roteador.mostrarPausa) { PausaView() }
            .sheet(isPresented: $roteador.mostrarRespiracao) {
                NavigationStack { RespiracaoView(mostrarFechar: true) }
            }
    }
}
