import Foundation
import SwiftData

@Model
final class CheckIn {
    var data: Date
    var sono: Int
    var energia: Int
    var humor: Int
    var foco: Int
    var sol: Bool
    var movimento: Bool
    var social: Bool
    var aprendeu: Bool
    var nota: String

    init(data: Date = .now) {
        self.data = data
        self.sono = 3
        self.energia = 3
        self.humor = 3
        self.foco = 3
        self.sol = false
        self.movimento = false
        self.social = false
        self.aprendeu = false
        self.nota = ""
    }
}

@Model
final class Flashcard {
    var frente: String
    var verso: String
    var exemplo: String
    var criadoEm: Date
    var vencimento: Date
    var estabilidade: Double
    var dificuldade: Double
    var repeticoes: Int
    var lapsos: Int
    var ultimaRevisao: Date?
    var primeiraRevisao: Date?
    /// Capítulo de mangá em que a palavra foi salva ("fonte|mangá|capítulo"), se veio do leitor.
    var origem: String? = nil

    init(frente: String, verso: String, exemplo: String = "") {
        self.frente = frente
        self.verso = verso
        self.exemplo = exemplo
        self.criadoEm = .now
        self.vencimento = .now
        self.estabilidade = 0
        self.dificuldade = 5
        self.repeticoes = 0
        self.lapsos = 0
        self.ultimaRevisao = nil
        self.primeiraRevisao = nil
    }
}

enum EstadoLivro: String, CaseIterable, Identifiable {
    case lendo, quero, lido
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .lendo: return "Lendo"
        case .quero: return "Quero ler"
        case .lido: return "Lidos"
        }
    }
    var acao: String {
        switch self {
        case .lendo: return "Estou lendo"
        case .quero: return "Quero ler"
        case .lido: return "Já li"
        }
    }
}

@Model
final class LivroSalvo {
    @Attribute(.unique) var chave: String
    var titulo: String
    var autor: String
    var ano: Int?
    var capaID: Int?
    var estadoBruto: String
    var adicionadoEm: Date

    var estado: EstadoLivro {
        get { EstadoLivro(rawValue: estadoBruto) ?? .quero }
        set { estadoBruto = newValue.rawValue }
    }

    init(chave: String, titulo: String, autor: String, ano: Int?, capaID: Int?, estado: EstadoLivro) {
        self.chave = chave
        self.titulo = titulo
        self.autor = autor
        self.ano = ano
        self.capaID = capaID
        self.estadoBruto = estado.rawValue
        self.adicionadoEm = .now
    }
}

/// Capítulo de mangá em francês terminado no leitor (conta na aba Progresso).
@Model
final class CapituloLido {
    @Attribute(.unique) var chave: String
    var manga: String
    var titulo: String
    var data: Date

    init(chave: String, manga: String, titulo: String, data: Date = .now) {
        self.chave = chave
        self.manga = manga
        self.titulo = titulo
        self.data = data
    }
}
