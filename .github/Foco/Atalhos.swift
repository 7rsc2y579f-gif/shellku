import AppIntents

struct PrecisaPausarIntent: AppIntent {
    static let title: LocalizedStringResource = "Precisa pausar?"

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: Liberacao.precisaPausar)
    }
}

struct AbrirPausaIntent: AppIntent {
    static let title: LocalizedStringResource = "Pausa antes de rolar"
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Roteador.shared.mostrarPausa = true
        return .result()
    }
}

struct RespirarIntent: AppIntent {
    static let title: LocalizedStringResource = "Respirar"
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Roteador.shared.mostrarRespiracao = true
        return .result()
    }
}

struct FocoAtalhos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AbrirPausaIntent(),
            phrases: ["Pausa no \(.applicationName)"],
            shortTitle: "Pausa antes de rolar",
            systemImageName: "pause.circle"
        )
        AppShortcut(
            intent: RespirarIntent(),
            phrases: ["Respirar com o \(.applicationName)"],
            shortTitle: "Respirar",
            systemImageName: "wind"
        )
    }
}
