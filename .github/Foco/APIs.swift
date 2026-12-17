import Foundation
import AVFoundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Rede

enum Rede {
    static func url(_ base: String, _ itens: [(String, String)]) -> URL {
        var c = URLComponents(string: base)!
        c.queryItems = itens.map { URLQueryItem(name: $0.0, value: $0.1) }
        return c.url!
    }

    static func dados(_ url: URL) async throws -> Data {
        var pedido = URLRequest(url: url, timeoutInterval: 20)
        pedido.setValue("Foco/0.1 (app pessoal de estudo)", forHTTPHeaderField: "User-Agent")
        let (dados, resposta) = try await URLSession.shared.data(for: pedido)
        if let http = resposta as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return dados
    }

    static func json<T: Decodable>(_ tipo: T.Type, _ url: URL) async throws -> T {
        let d = try await dados(url)
        return try JSONDecoder().decode(T.self, from: d)
    }

    static func semHTML(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (de, para) in [("&amp;", "&"), ("&nbsp;", " "), ("&#39;", "'"), ("&quot;", "\""), ("&lt;", "<"), ("&gt;", ">")] {
            t = t.replacingOccurrences(of: de, with: para)
        }
        return t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Temas (palavras-chave do seu objetivo)

struct Tema: Identifiable, Hashable {
    let id: String
    let nome: String
    let consulta: String
    let sinais: [String]
}

enum Temas {
    static let chaveAtivos = "temasAtivos"
    static let chaveExtras = "palavrasExtras"
    static let padrao = "foco,procrastinacao,sono,humor,idiomas"

    static let todos: [Tema] = [
        Tema(id: "foco", nome: "Foco e celular",
             consulta: "(smartphone OR \"screen time\" OR \"social media\") AND (attention OR wellbeing)", sinais: ["foco_baixo"]),
        Tema(id: "procrastinacao", nome: "Procrastinação", consulta: "procrastination", sinais: ["foco_baixo"]),
        Tema(id: "sono", nome: "Sono", consulta: "insomnia OR \"sleep quality\"", sinais: ["sono_baixo"]),
        Tema(id: "ansiedade", nome: "Ansiedade",
             consulta: "anxiety AND (breathing OR mindfulness OR \"self-help\")", sinais: ["humor_baixo"]),
        Tema(id: "humor", nome: "Humor",
             consulta: "\"depressive symptoms\" AND (exercise OR \"behavioral activation\" OR nature)", sinais: ["humor_baixo"]),
        Tema(id: "habitos", nome: "Hábitos",
             consulta: "\"habit formation\" OR \"implementation intentions\"", sinais: []),
        Tema(id: "idiomas", nome: "Aprender idiomas",
             consulta: "\"second language\" OR \"spaced repetition\" OR \"retrieval practice\"", sinais: ["sem_aprender"]),
        Tema(id: "exercicio", nome: "Exercício e cérebro",
             consulta: "exercise AND (cognition OR mood OR fatigue)", sinais: ["sem_movimento", "energia_baixa"]),
        Tema(id: "relacoes", nome: "Relações", consulta: "loneliness OR \"social connection\"", sinais: ["sem_social"])
    ]

    static func ativos() -> [Tema] {
        let ids = Set((UserDefaults.standard.string(forKey: chaveAtivos) ?? padrao).split(separator: ",").map(String.init))
        var lista = todos.filter { ids.contains($0.id) }
        let extras = (UserDefaults.standard.string(forKey: chaveExtras) ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        lista += extras.map { Tema(id: "extra-\($0)", nome: $0, consulta: $0, sinais: []) }
        return lista.isEmpty ? todos : lista
    }

    static func escolher(sinais: Set<String>, deslocamento: Int = 0) -> Tema {
        let lista = ativos()
        let batem = lista.filter { !Set($0.sinais).isDisjoint(with: sinais) }
        let base = batem.isEmpty ? lista : batem
        let dia = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return base[(dia + deslocamento) % base.count]
    }
}

// MARK: - API 1: Europe PMC (estudos)

struct Estudo: Codable, Hashable, Identifiable {
    let id: String
    let titulo: String
    let resumo: String
    let ano: String
    let revista: String
    let link: URL?
}

enum EuropePMC {
    private struct Resposta: Decodable { let resultList: Lista }
    private struct Lista: Decodable { let result: [Item]? }
    private struct Item: Decodable {
        let id: String?
        let title: String?
        let abstractText: String?
        let pubYear: String?
        let doi: String?
        let pmid: String?
        let journalTitle: String?
        let journalInfo: InfoRevista?
    }
    private struct InfoRevista: Decodable { let journal: Revista? }
    private struct Revista: Decodable { let title: String? }

    static func buscar(_ consulta: String) async throws -> [Estudo] {
        let ano = Calendar.current.component(.year, from: .now)
        let q = "(\(consulta)) AND (TITLE:\"meta-analysis\" OR TITLE:\"systematic review\" OR TITLE:\"randomized\" OR TITLE:\"randomised\") AND PUB_YEAR:[\(ano - 3) TO \(ano)] AND HAS_ABSTRACT:y"
        let url = Rede.url("https://www.ebi.ac.uk/europepmc/webservices/rest/search",
                           [("query", q), ("format", "json"), ("resultType", "core"), ("pageSize", "20")])
        let r = try await Rede.json(Resposta.self, url)
        return (r.resultList.result ?? []).compactMap { i in
            guard let id = i.id, let t = i.title, let a = i.abstractText, !a.isEmpty else { return nil }
            var link: URL? = nil
            if let doi = i.doi { link = URL(string: "https://doi.org/\(doi)") }
            else if let pmid = i.pmid { link = URL(string: "https://europepmc.org/article/MED/\(pmid)") }
            return Estudo(id: id, titulo: Rede.semHTML(t), resumo: Rede.semHTML(a), ano: i.pubYear ?? "",
                          revista: i.journalInfo?.journal?.title ?? i.journalTitle ?? "", link: link)
        }
    }
}

struct EstudoDoDia: Codable {
    let dia: String
    let tema: String
    let estudo: Estudo
    var resumo: String?
}

enum PesquisaDoDia {
    static let chave = "estudoDoDia"
    static let chaveVistos = "estudosVistos"

    static func cache() -> EstudoDoDia? {
        guard let d = UserDefaults.standard.data(forKey: chave) else { return nil }
        return try? JSONDecoder().decode(EstudoDoDia.self, from: d)
    }

    static func obter(sinais: Set<String>, forcar: Bool) async throws -> EstudoDoDia {
        let hoje = DiaChave.de(.now)
        if !forcar, let c = cache(), c.dia == hoje { return c }
        let tema = Temas.escolher(sinais: sinais, deslocamento: forcar ? Int.random(in: 1..<50) : 0)
        var vistos = UserDefaults.standard.stringArray(forKey: chaveVistos) ?? []
        let lista = try await EuropePMC.buscar(tema.consulta)
        guard let escolhido = lista.first(where: { !vistos.contains($0.id) }) ?? lista.first else {
            throw URLError(.zeroByteResource)
        }
        var novo = EstudoDoDia(dia: hoje, tema: tema.nome, estudo: escolhido, resumo: nil)
        novo.resumo = await Redator.resumir(escolhido)
        if let d = try? JSONEncoder().encode(novo) { UserDefaults.standard.set(d, forKey: chave) }
        vistos.append(escolhido.id)
        UserDefaults.standard.set(Array(vistos.suffix(300)), forKey: chaveVistos)
        return novo
    }
}

// MARK: - IA no aparelho: resumo e tradução

extension Redator {
    static func resumir(_ e: Estudo) async -> String? {
        await gerar(instrucoes: """
        Você resume estudos científicos para uma pessoa leiga, em português do Brasil, em no máximo 3 frases curtas. \
        Diga o que foi testado, o que se encontrou e, só se o próprio resumo sustentar, uma ação pequena para testar. \
        Use apenas o texto recebido. Não invente números. Se o efeito for pequeno ou incerto, diga isso.
        """, pedido: "Título: \(e.titulo)\n\nResumo: \(String(e.resumo.prefix(2500)))")
    }

    static func traduzir(_ texto: String) async -> String? {
        await gerar(instrucoes: "Traduza para português do Brasil. Responda só com a tradução, curta.", pedido: texto)
    }

    private static func gerar(instrucoes: String, pedido: String) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                let sessao = LanguageModelSession(instructions: instrucoes)
                if let r = try? await sessao.respond(to: pedido) {
                    let t = r.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    return t.isEmpty ? nil : t
                }
            }
        }
        #endif
        return nil
    }
}

// MARK: - API 2: Open-Meteo (tempo, UV, sol)

struct Lugar: Codable, Hashable {
    let nome: String
    let lat: Double
    let lon: Double
}

struct Clima {
    let temperatura: Double
    let codigo: Int
    let uvMax: Double
    let chuva: Int
    let nascer: String
    let por: String

    var descricao: String {
        switch codigo {
        case 0: return "Céu limpo"
        case 1...3: return "Parcialmente nublado"
        case 45, 48: return "Neblina"
        case 51...67: return "Chuva"
        case 80...82: return "Pancadas de chuva"
        case 95...99: return "Trovoadas"
        default: return "Tempo variável"
        }
    }

    var sugestao: String {
        if chuva >= 70 {
            return "Chuva provável hoje. Troque a caminhada por rajadas de escada ou um treino curto em casa."
        }
        if uvMax >= 8 {
            return "UV alto (\(Int(uvMax.rounded()))). Pegue a luz da manhã logo cedo, perto das \(nascer), e evite o sol forte do meio do dia."
        }
        return "Bom dia para caminhar lá fora. O sol nasce às \(nascer); luz natural cedo ajuda a ancorar o sono."
    }
}

enum OpenMeteo {
    static let chaveLugar = "lugar"

    static var lugarSalvo: Lugar? {
        guard let d = UserDefaults.standard.data(forKey: chaveLugar) else { return nil }
        return try? JSONDecoder().decode(Lugar.self, from: d)
    }

    static func salvar(_ l: Lugar) {
        if let d = try? JSONEncoder().encode(l) { UserDefaults.standard.set(d, forKey: chaveLugar) }
    }

    static func geocodificar(_ nome: String) async throws -> Lugar? {
        struct R: Decodable { let results: [I]? }
        struct I: Decodable { let name: String; let latitude: Double; let longitude: Double; let admin1: String? }
        let url = Rede.url("https://geocoding-api.open-meteo.com/v1/search",
                           [("name", nome), ("count", "1"), ("language", "pt"), ("format", "json")])
        guard let i = try await Rede.json(R.self, url).results?.first else { return nil }
        let completo = [i.name, i.admin1].compactMap { $0 }.joined(separator: ", ")
        return Lugar(nome: completo, lat: i.latitude, lon: i.longitude)
    }

    static func hoje(_ l: Lugar) async throws -> Clima {
        struct R: Decodable { let current: C; let daily: D }
        struct C: Decodable { let temperature_2m: Double; let weather_code: Int }
        struct D: Decodable {
            let uv_index_max: [Double?]
            let precipitation_probability_max: [Int?]
            let sunrise: [String]
            let sunset: [String]
        }
        let url = Rede.url("https://api.open-meteo.com/v1/forecast", [
            ("latitude", String(l.lat)), ("longitude", String(l.lon)),
            ("current", "temperature_2m,weather_code"),
            ("daily", "uv_index_max,precipitation_probability_max,sunrise,sunset"),
            ("timezone", "auto"), ("forecast_days", "1")
        ])
        let r = try await Rede.json(R.self, url)
        let uv = r.daily.uv_index_max.first ?? nil
        let chuva = r.daily.precipitation_probability_max.first ?? nil
        return Clima(temperatura: r.current.temperature_2m, codigo: r.current.weather_code,
                     uvMax: uv ?? 0, chuva: chuva ?? 0,
                     nascer: String((r.daily.sunrise.first ?? "").suffix(5)),
                     por: String((r.daily.sunset.first ?? "").suffix(5)))
    }
}

// MARK: - API 3: Tatoeba (frases reais com áudio)

struct Frase: Identifiable, Hashable {
    let id: Int
    let texto: String
    let traducao: String?
    let audio: URL?
}

enum Tatoeba {
    private struct Resposta: Decodable { let data: [Sentenca] }
    private struct Sentenca: Decodable {
        let id: Int
        let text: String
        let translations: [Traducao]?
        let audios: [Audio]?
    }
    private struct Traducao: Decodable { let text: String }
    private struct Audio: Decodable { let download_url: String? }

    static func frases(_ termo: String, traducaoEm idioma: String) async throws -> [Frase] {
        let url = Rede.url("https://api.tatoeba.org/v1/sentences", [
            ("lang", "fra"), ("q", termo), ("sort", "relevance"),
            ("trans:lang", idioma), ("is_unapproved", "no"),
            ("include", "audios"), ("limit", "8")
        ])
        let r = try await Rede.json(Resposta.self, url)
        return r.data.map { s in
            let audio = s.audios?.compactMap { $0.download_url }.first.flatMap { URL(string: $0) }
            return Frase(id: s.id, texto: s.text, traducao: s.translations?.first?.text, audio: audio)
        }
    }

    static func buscar(_ termo: String) async throws -> [Frase] {
        let pt = try await frases(termo, traducaoEm: "por")
        if !pt.isEmpty { return pt }
        return try await frases(termo, traducaoEm: "eng")
    }
}

// MARK: - API 4: Wiktionary (definições)

struct Definicao: Identifiable, Hashable {
    let id = UUID()
    let classe: String
    let texto: String
    let exemplo: String?
}

enum Wiktionary {
    private struct Uso: Decodable { let partOfSpeech: String?; let definitions: [Def]? }
    private struct Def: Decodable { let definition: String?; let examples: [String]? }

    private static let classes = ["Noun": "substantivo", "Verb": "verbo", "Adjective": "adjetivo",
                                  "Adverb": "advérbio", "Interjection": "interjeição", "Phrase": "expressão",
                                  "Preposition": "preposição", "Pronoun": "pronome"]

    static func definicoes(_ termo: String) async throws -> [Definicao] {
        let titulo = termo.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "_")
        guard let caminho = titulo.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://en.wiktionary.org/api/rest_v1/page/definition/\(caminho)") else { return [] }
        let todos = try await Rede.json([String: [Uso]].self, url)
        var saida: [Definicao] = []
        for uso in todos["fr"] ?? [] {
            for d in uso.definitions ?? [] {
                let t = Rede.semHTML(d.definition ?? "")
                guard !t.isEmpty else { continue }
                let classe = classes[uso.partOfSpeech ?? ""] ?? (uso.partOfSpeech ?? "")
                let exemplo = d.examples?.first.map { Rede.semHTML($0) }
                saida.append(Definicao(classe: classe, texto: t, exemplo: exemplo))
            }
        }
        return Array(saida.prefix(6))
    }
}

// MARK: - API 5: Gutendex (livros em francês, domínio público)

struct LivroLivre: Identifiable, Hashable {
    let id: Int
    let titulo: String
    let autor: String
    let capa: URL?
    let texto: URL?
}

enum Gutendex {
    private struct Resposta: Decodable { let results: [Livro] }
    private struct Livro: Decodable {
        let id: Int
        let title: String
        let authors: [Pessoa]
        let formats: [String: String]
    }
    private struct Pessoa: Decodable { let name: String }

    static func buscar(_ termo: String = "") async throws -> [LivroLivre] {
        var itens: [(String, String)] = [("languages", "fr")]
        if !termo.isEmpty { itens.append(("search", termo)) }
        let r = try await Rede.json(Resposta.self, Rede.url("https://gutendex.com/books/", itens))
        return r.results.map { l in
            let texto = l.formats.first { $0.key.hasPrefix("text/plain") && !$0.value.hasSuffix(".zip") }?.value
            let autor = l.authors.first.map { inverter($0.name) } ?? "Autor desconhecido"
            return LivroLivre(id: l.id, titulo: l.title, autor: autor,
                              capa: l.formats["image/jpeg"].flatMap { URL(string: $0) },
                              texto: texto.flatMap { URL(string: $0) })
        }
    }

    static func inverter(_ nome: String) -> String {
        let p = nome.components(separatedBy: ", ")
        return p.count == 2 ? "\(p[1]) \(p[0])" : nome
    }

    static func paragrafos(_ url: URL) async throws -> [String] {
        let dados = try await Rede.dados(url)
        var s = String(data: dados, encoding: .utf8) ?? String(decoding: dados, as: UTF8.self)
        s = s.replacingOccurrences(of: "\r\n", with: "\n")
        if let r = s.range(of: "*** START"), let fim = s[r.upperBound...].firstIndex(of: "\n") {
            s = String(s[s.index(after: fim)...])
        }
        if let r = s.range(of: "*** END") { s = String(s[..<r.lowerBound]) }
        return s.components(separatedBy: "\n\n")
            .map { $0.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Áudio remoto

final class Reprodutor {
    static let shared = Reprodutor()
    private var player: AVPlayer?

    func tocar(_ url: URL) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        player = AVPlayer(url: url)
        player?.play()
    }
}
