import Foundation
import SwiftData

extension Notification.Name {
    /// Um flashcard foi salvo a partir do leitor de mangá.
    static let palavrasDoCapituloMudaram = Notification.Name("Foco.palavrasDoCapituloMudaram")
}

/// Ponte entre o leitor de mangá (Aidoku) e o Foco: capítulos em francês e palavras novas.
enum LeituraFrances {
    /// Meta da aba Progresso.
    static let metaDiaria = 1

    /// Mangá aberto no leitor ("fonte|mangá") e o idioma da fonte, para as telas de fim de capítulo.
    static var mangaAberto: String?
    static var idiomaDaFonte: String?

    static func ehFrances(_ idioma: String?) -> Bool {
        guard let idioma = idioma?.lowercased() else { return false }
        return idioma == "fr" || idioma.hasPrefix("fr-") || idioma.hasPrefix("fr_")
    }

    /// Registra o capítulo uma única vez (a chave é "fonte|mangá|capítulo").
    static func concluir(chave: String, manga: String, titulo: String) {
        let contexto = ModelContext(Foco.container)
        let alvo = chave
        var busca = FetchDescriptor<CapituloLido>(predicate: #Predicate { $0.chave == alvo })
        busca.fetchLimit = 1
        guard ((try? contexto.fetchCount(busca)) ?? 0) == 0 else { return }
        contexto.insert(CapituloLido(chave: chave, manga: manga, titulo: titulo))
        try? contexto.save()
    }

    /// Flashcards criados com "Ler balão" durante o capítulo.
    static func palavras(doCapitulo chave: String) -> [String] {
        let contexto = ModelContext(Foco.container)
        let alvo: String? = chave
        let busca = FetchDescriptor<Flashcard>(
            predicate: #Predicate { $0.origem == alvo },
            sortBy: [SortDescriptor(\.criadoEm)]
        )
        return ((try? contexto.fetch(busca)) ?? []).map(\.frente)
    }

    /// Texto das palavras novas para a tela de fim de capítulo, ou nil se o capítulo não for em francês.
    static func textoPalavrasNovas(capitulo: String, idioma: String?) -> String? {
        guard ehFrances(idioma ?? idiomaDaFonte), let mangaAberto else { return nil }
        let lista = palavras(doCapitulo: "\(mangaAberto)|\(capitulo)")
        if lista.isEmpty {
            return "Nenhuma palavra salva neste capítulo. Use “Ler balão” para guardar as próximas."
        }
        return lista.joined(separator: " · ")
    }
}
