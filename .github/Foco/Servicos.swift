import Foundation
import SwiftData
import UserNotifications
import AVFoundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum DiaChave {
    static func de(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
}

enum Textos {
    static let planoSeEntao = "Se eu abrir o Instagram sem pensar, então faço um suspiro e abro o francês."
}

enum Liberacao {
    static let chave = "liberadoAte"
    static func liberar(minutos: Double) {
        UserDefaults.standard.set(Date.now.addingTimeInterval(minutos * 60).timeIntervalSince1970, forKey: chave)
    }
    static var precisaPausar: Bool {
        Date.now.timeIntervalSince1970 > UserDefaults.standard.double(forKey: chave)
    }
}

// MARK: - IA no aparelho

enum Redator {
    static var iaDisponivel: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    static func dica(para i: Intervencao, resumo: String) async -> (texto: String, porIA: Bool) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                let sessao = LanguageModelSession(instructions: """
                Você reescreve uma dica de bem-estar em português do Brasil, em no máximo duas frases curtas, \
                com tom informal, gentil e direto. Use apenas o conteúdo da dica recebida. Não invente estudos, \
                números, diagnósticos nem conselhos médicos. Não use emojis nem listas.
                """)
                let pedido = """
                Dica: \(i.titulo).
                Como fazer: \(i.comoFazer)
                Como a pessoa está: \(resumo).
                Reescreva a dica falando diretamente com ela.
                """
                if let resposta = try? await sessao.respond(to: pedido) {
                    let texto = resposta.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !texto.isEmpty { return (texto, true) }
                }
            }
        }
        #endif
        return (i.comoFazer, false)
    }
}

// MARK: - Notificações em 3 lotes

enum Notificacoes {
    static let chaveAtivas = "notificacoesAtivas"

    static func pedirPermissao() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func reagendarSeAtivas() {
        if UserDefaults.standard.bool(forKey: chaveAtivas) { agendar() }
    }

    static func cancelar() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func agendar() {
        let centro = UNUserNotificationCenter.current()
        centro.removeAllPendingNotificationRequests()
        let cal = Calendar.current
        let manha = Biblioteca.acoes
        let tarde = Biblioteca.acoes.filter { ["corpo", "mente", "celular"].contains($0.area) }
        guard !manha.isEmpty, !tarde.isEmpty else { return }
        let base = cal.ordinality(of: .day, in: .era, for: .now) ?? 0

        for d in 0..<7 {
            guard let dia = cal.date(byAdding: .day, value: d, to: .now) else { continue }
            let m = manha[(base + d) % manha.count]
            let t = tarde[(base + d * 2) % tarde.count]
            let lotes: [(Int, String, String)] = [
                (9, "Para hoje: \(m.titulo)", m.comoFazer),
                (15, "Pausa da tarde: \(t.titulo)", t.comoFazer),
                (21, "Fechando o dia", "Check-in de 30 segundos e, se der, uma revisão rápida de francês.")
            ]
            for (hora, titulo, corpo) in lotes {
                var comp = cal.dateComponents([.year, .month, .day], from: dia)
                comp.hour = hora
                comp.minute = 0
                guard let quando = cal.date(from: comp), quando > .now else { continue }
                let conteudo = UNMutableNotificationContent()
                conteudo.title = titulo
                conteudo.body = corpo
                let gatilho = UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)
                centro.add(UNNotificationRequest(identifier: "foco-\(d)-\(hora)", content: conteudo, trigger: gatilho))
            }
        }
    }
}

// MARK: - Repetição espaçada (FSRS-4.5, versão simplificada)

enum Nota: Int, CaseIterable, Identifiable {
    case errei = 1, dificil, bom, facil
    var id: Int { rawValue }
    var rotulo: String {
        switch self {
        case .errei: return "Errei"
        case .dificil: return "Difícil"
        case .bom: return "Bom"
        case .facil: return "Fácil"
        }
    }
}

enum FSRS {
    static let w: [Double] = [0.4872, 1.4003, 3.7145, 13.8206, 5.1618, 1.2298, 0.8975, 0.031,
                              1.6474, 0.1367, 1.0461, 2.1072, 0.0793, 0.3246, 1.587, 0.2272, 2.8755]
    static let retencao = 0.9
    static let decaimento = -0.5
    static let fator = 19.0 / 81.0

    struct Resultado {
        let estabilidade: Double
        let dificuldade: Double
        let vencimento: Date
    }

    static func limitar(_ d: Double) -> Double { Swift.min(Swift.max(d, 1), 10) }
    static func dificuldadeInicial(_ g: Int) -> Double { limitar(w[4] - Double(g - 3) * w[5]) }
    static func recuperabilidade(dias t: Double, estabilidade s: Double) -> Double { pow(1 + fator * t / s, decaimento) }
    static func intervaloEmDias(_ s: Double) -> Double { s / fator * (pow(retencao, 1 / decaimento) - 1) }

    static func proximo(_ c: Flashcard, nota: Nota, agora: Date = .now) -> Resultado {
        let g = nota.rawValue
        let s: Double
        let d: Double
        if c.repeticoes == 0 || c.estabilidade <= 0 {
            s = w[g - 1]
            d = dificuldadeInicial(g)
        } else {
            let t = Swift.max(0, agora.timeIntervalSince(c.ultimaRevisao ?? agora) / 86_400)
            let r = recuperabilidade(dias: t, estabilidade: c.estabilidade)
            let d0 = c.dificuldade
            let s0 = c.estabilidade
            if g == 1 {
                s = w[11] * pow(d0, -w[12]) * (pow(s0 + 1, w[13]) - 1) * exp(w[14] * (1 - r))
            } else {
                let dificil = g == 2 ? w[15] : 1
                let facil = g == 4 ? w[16] : 1
                s = s0 * (exp(w[8]) * (11 - d0) * pow(s0, -w[9]) * (exp(w[10] * (1 - r)) - 1) * dificil * facil + 1)
            }
            let nova = d0 - w[6] * Double(g - 3)
            d = limitar(w[7] * dificuldadeInicial(4) + (1 - w[7]) * nova)
        }
        let vencimento: Date
        if g == 1 {
            vencimento = agora.addingTimeInterval(10 * 60)
        } else {
            let dias = Swift.min(Swift.max(1, intervaloEmDias(s).rounded()), 365)
            vencimento = agora.addingTimeInterval(dias * 86_400)
        }
        return Resultado(estabilidade: s, dificuldade: d, vencimento: vencimento)
    }

    static func aplicar(_ c: Flashcard, nota: Nota, agora: Date = .now) {
        let r = proximo(c, nota: nota, agora: agora)
        if c.repeticoes == 0 { c.primeiraRevisao = agora }
        if nota == .errei && c.repeticoes > 0 { c.lapsos += 1 }
        c.estabilidade = r.estabilidade
        c.dificuldade = r.dificuldade
        c.vencimento = r.vencimento
        c.repeticoes += 1
        c.ultimaRevisao = agora
    }

    static func previa(_ c: Flashcard, nota: Nota, agora: Date = .now) -> String {
        let segundos = proximo(c, nota: nota, agora: agora).vencimento.timeIntervalSince(agora)
        if segundos < 3600 { return "\(Int(segundos / 60)) min" }
        let dias = Int((segundos / 86_400).rounded())
        return dias < 60 ? "\(dias) d" : "\(dias / 30) m"
    }
}

enum SessaoRevisao {
    static let novosPorDia = 10

    static func fila(de cartoes: [Flashcard], agora: Date = .now) -> [Flashcard] {
        let cal = Calendar.current
        let revisoes = cartoes
            .filter { $0.repeticoes > 0 && $0.vencimento <= agora }
            .sorted { $0.vencimento < $1.vencimento }
        let novosHoje = cartoes.filter { c in
            if let p = c.primeiraRevisao { return cal.isDateInToday(p) }
            return false
        }.count
        let vagas = max(0, novosPorDia - novosHoje)
        let novos = cartoes
            .filter { $0.repeticoes == 0 }
            .sorted { $0.criadoEm < $1.criadoEm }
            .prefix(vagas)
        return revisoes + Array(novos)
    }
}

// MARK: - Voz

final class Voz {
    static let shared = Voz()
    private let sintetizador = AVSpeechSynthesizer()

    func falar(_ texto: String, idioma: String = "fr-FR") {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        let fala = AVSpeechUtterance(string: texto)
        fala.voice = AVSpeechSynthesisVoice(language: idioma)
        fala.rate = 0.42
        sintetizador.stopSpeaking(at: .immediate)
        sintetizador.speak(fala)
    }
}

// MARK: - Open Library

struct OLResposta: Decodable {
    let docs: [OLDoc]
}

struct OLDoc: Decodable, Identifiable {
    let key: String
    let title: String?
    let author_name: [String]?
    let cover_i: Int?
    let first_publish_year: Int?

    var id: String { key }
    var autor: String {
        guard let nomes = author_name, !nomes.isEmpty else { return "Autor desconhecido" }
        return nomes.prefix(2).joined(separator: ", ")
    }
}

enum OpenLibrary {
    static func buscar(_ termo: String) async throws -> [OLDoc] {
        var c = URLComponents(string: "https://openlibrary.org/search.json")!
        c.queryItems = [
            URLQueryItem(name: "q", value: termo),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "fields", value: "key,title,author_name,cover_i,first_publish_year")
        ]
        var pedido = URLRequest(url: c.url!)
        pedido.setValue("Foco/0.1 (app pessoal)", forHTTPHeaderField: "User-Agent")
        let (dados, _) = try await URLSession.shared.data(for: pedido)
        return try JSONDecoder().decode(OLResposta.self, from: dados).docs
    }

    static func capa(_ id: Int?, tamanho: String = "M") -> URL? {
        guard let id else { return nil }
        return URL(string: "https://covers.openlibrary.org/b/id/\(id)-\(tamanho).jpg")
    }
}

// MARK: - Baralho inicial de francês

enum BaralhoInicial {
    static let cartoes: [(String, String, String)] = [
        ("bonjour", "bom dia, olá", "Bonjour, ça va ?"),
        ("merci", "obrigado", "Merci beaucoup !"),
        ("s'il vous plaît", "por favor", "Un café, s'il vous plaît."),
        ("je voudrais", "eu gostaria", "Je voudrais un croissant."),
        ("où est… ?", "onde fica…?", "Où est la gare ?"),
        ("combien", "quanto", "C'est combien ?"),
        ("aujourd'hui", "hoje", "Aujourd'hui, il fait beau."),
        ("demain", "amanhã", "À demain !"),
        ("hier", "ontem", "Hier, j'ai lu un livre."),
        ("toujours", "sempre", "Il est toujours en retard."),
        ("parfois", "às vezes", "Parfois, je cours le matin."),
        ("maintenant", "agora", "Je dois partir maintenant."),
        ("lire", "ler", "J'aime lire le soir."),
        ("apprendre", "aprender", "J'apprends le français."),
        ("comprendre", "entender", "Je ne comprends pas."),
        ("parler", "falar", "Tu parles français ?"),
        ("savoir", "saber", "Je ne sais pas."),
        ("pouvoir", "poder", "Je peux entrer ?"),
        ("vouloir", "querer", "Qu'est-ce que tu veux ?"),
        ("aller", "ir", "Je vais à la plage."),
        ("faire", "fazer", "Il fait chaud aujourd'hui."),
        ("avoir besoin de", "precisar de", "J'ai besoin d'aide."),
        ("le livre", "o livro", "Ce livre est génial."),
        ("la semaine", "a semana", "À la semaine prochaine !"),
        ("le travail", "o trabalho", "Je suis au travail."),
        ("peut-être", "talvez", "Peut-être demain."),
        ("d'accord", "combinado, tá bom", "D'accord, on y va."),
        ("vite", "rápido", "Viens vite !"),
        ("lentement", "devagar", "Parlez plus lentement, s'il vous plaît."),
        ("encore", "de novo, ainda", "Encore une fois !")
    ]

    @MainActor
    static func semearUmaVez(_ contexto: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: "baralhoSemeado") else { return }
        for (frente, verso, exemplo) in cartoes {
            contexto.insert(Flashcard(frente: frente, verso: verso, exemplo: exemplo))
        }
        try? contexto.save()
        UserDefaults.standard.set(true, forKey: "baralhoSemeado")
    }
}
