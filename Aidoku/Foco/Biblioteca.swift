import Foundation

struct Intervencao: Codable, Identifiable, Hashable {
    let id: Int
    let titulo: String
    let comoFazer: String
    let area: String
    let evidencia: String
    let verificado: Bool
    let fontes: String
    let acao: Bool
    let gatilhos: [String]

    var rotuloEvidencia: String {
        switch evidencia {
        case "forte": return "forte"
        case "media": return "média"
        default: return "fraca"
        }
    }
    var areaInfo: Area { Area(rawValue: area) ?? .vida }
}

enum Area: String, CaseIterable, Identifiable {
    case sono, corpo, celular, mente, execucao, aprendizado, vida
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .sono: return "Sono"
        case .corpo: return "Corpo"
        case .celular: return "Celular"
        case .mente: return "Mente"
        case .execucao: return "Execução"
        case .aprendizado: return "Aprendizado"
        case .vida: return "Vida"
        }
    }
    var icone: String {
        switch self {
        case .sono: return "moon.stars"
        case .corpo: return "figure.walk"
        case .celular: return "iphone"
        case .mente: return "brain.head.profile"
        case .execucao: return "checkmark.circle"
        case .aprendizado: return "graduationcap"
        case .vida: return "heart"
        }
    }
}

enum Biblioteca {
    static let todas: [Intervencao] = {
        guard let url = Bundle.main.url(forResource: "intervencoes", withExtension: "json"),
              let dados = try? Data(contentsOf: url),
              let lista = try? JSONDecoder().decode([Intervencao].self, from: dados) else { return [] }
        return lista
    }()
    static var acoes: [Intervencao] { todas.filter { $0.acao } }
    static func item(_ id: Int) -> Intervencao? { todas.first { $0.id == id } }
}

struct Sinais {
    var conjunto: Set<String>
    var resumo: String
}

enum Recomendador {
    static func sinais(de c: CheckIn?, data: Date = .now) -> Sinais {
        var s: Set<String> = ["sempre"]
        let cal = Calendar.current
        if cal.component(.weekday, from: data) == 2 || cal.component(.day, from: data) == 1 {
            s.insert("recomeco")
        }
        guard let c else { return Sinais(conjunto: s, resumo: "sem check-in recente") }
        if c.sono <= 2 { s.insert("sono_baixo") }
        if c.energia <= 2 { s.insert("energia_baixa") }
        if c.humor <= 2 { s.insert("humor_baixo") }
        if c.foco <= 2 { s.insert("foco_baixo") }
        if !c.sol { s.insert("sem_sol") }
        if !c.movimento { s.insert("sem_movimento") }
        if !c.social { s.insert("sem_social") }
        if !c.aprendeu { s.insert("sem_aprender") }
        var partes = ["sono \(c.sono)/5", "energia \(c.energia)/5", "humor \(c.humor)/5", "foco \(c.foco)/5"]
        if !c.sol { partes.append("não pegou sol") }
        if !c.movimento { partes.append("não se mexeu") }
        if !c.social { partes.append("pouco contato social") }
        return Sinais(conjunto: s, resumo: partes.joined(separator: ", "))
    }

    static func escolher(_ sinais: Sinais, evitando: Int? = nil, data: Date = .now) -> Intervencao? {
        let pontuadas: [(Intervencao, Int)] = Biblioteca.acoes.compactMap { i in
            if let evitando, i.id == evitando { return nil }
            let batem = i.gatilhos.filter { sinais.conjunto.contains($0) }
            guard !batem.isEmpty else { return nil }
            let especificos = batem.filter { $0 != "sempre" }.count
            let peso = i.evidencia == "forte" ? 2 : (i.evidencia == "media" ? 1 : 0)
            return (i, especificos * 3 + peso)
        }
        guard let melhor = pontuadas.map({ $0.1 }).max() else { return nil }
        let topo = pontuadas.filter { $0.1 >= melhor - 1 }.map { $0.0 }
        let dia = Calendar.current.ordinality(of: .day, in: .era, for: data) ?? 0
        return topo[dia % topo.count]
    }
}

enum AnalisePadroes {
    static func calcular(_ cs: [CheckIn]) -> [String] {
        var saida: [String] = []
        func media(_ xs: [Int]) -> Double { Double(xs.reduce(0, +)) / Double(max(xs.count, 1)) }
        func fmt(_ x: Double) -> String { x.formatted(.number.precision(.fractionLength(1))) }
        func comparar(_ condicao: String, _ cond: (CheckIn) -> Bool, _ nome: String, _ metrica: (CheckIn) -> Int) {
            let com = cs.filter { cond($0) }.map { metrica($0) }
            let sem = cs.filter { !cond($0) }.map { metrica($0) }
            guard com.count >= 3, sem.count >= 3 else { return }
            let a = media(com)
            let b = media(sem)
            guard abs(a - b) >= 0.4 else { return }
            saida.append("Nos dias \(condicao), \(nome) ficou em \(fmt(a)) em média, contra \(fmt(b)) nos outros.")
        }
        comparar("com movimento", { $0.movimento }, "a energia", { $0.energia })
        comparar("com sol", { $0.sol }, "o humor", { $0.humor })
        comparar("com contato social", { $0.social }, "o humor", { $0.humor })
        comparar("depois de dormir bem", { $0.sono >= 4 }, "o foco", { $0.foco })
        comparar("com movimento", { $0.movimento }, "o sono", { $0.sono })
        return saida
    }
}

enum Referencias {
    static let lista: [String: String] = [
        "R1": "Livingston et al. Comissão Lancet sobre demência. The Lancet, 2024.",
        "R2": "American College of Physicians. Diretriz para insônia crônica, 2016.",
        "R3": "Edinger et al. Revisão e meta-análise da AASM. J Clin Sleep Med, 2021.",
        "R4": "Componentes da TCC-I, meta-análise em rede. JAMA Psychiatry, 2024.",
        "R5": "TCC-I em pessoas com doenças crônicas. JAMA Intern Med, 2025.",
        "R6": "Haghayegh et al. Banho morno antes de dormir. Sleep Med Rev, 2019.",
        "R7": "Drake et al. Cafeína 0, 3 ou 6 h antes de dormir. J Clin Sleep Med, 2013.",
        "R8": "Stamatakis et al. Atividade vigorosa intermitente e mortalidade. Nat Med, 2022.",
        "R9": "Wu e Huang, Front Psychiatry, 2025; Landrigan et al., Psychol Res, 2020.",
        "R10": "Meta-análise em rede sobre tipo e dose de exercício para cognição em idosos, 2026.",
        "R11": "Albulescu et al. Meta-análise de micro-pausas. PLoS ONE, 2022.",
        "R12": "Castelo et al. Bloqueio de internet móvel. PNAS Nexus, 2025.",
        "R13": "Pieh et al. Redução do tempo de tela. BMC Med, 2025.",
        "R14": "Fitz et al. Notificações em lote. Comput Hum Behav, 2019.",
        "R15": "Balban et al. Práticas respiratórias breves. Cell Rep Med, 2023.",
        "R16": "Bratman et al. Natureza e ruminação. PNAS, 2015.",
        "R17": "Gollwitzer e Sheeran. Meta-análise de planos se-então, 2006.",
        "R18": "Wang, Wang e Gai. Meta-análise de MCII. Front Psychol, 2021.",
        "R19": "Sirois. Procrastinação, estresse e autocompaixão. Self and Identity, 2014.",
        "R20": "Nie et al. Procrastinação e emoções negativas. Front Psychiatry, 2025.",
        "R21": "Milkman, Minson e Volpp. Temptation bundling. Manage Sci, 2014.",
        "R22": "Kirgios et al. Temptation bundling em campo. OBHDP, 2020.",
        "R23": "Rozental et al. Tratamentos para procrastinação. Front Psychol, 2018.",
        "R24": "Weinstein, Madan e Sumeracki. Teaching the science of learning, 2018.",
        "R25": "Carpenter, Pan e Butler. Espaçamento e recuperação. Nat Rev Psychol, 2022.",
        "R26": "Dunlosky et al. Guia de relearning sucessivo.",
        "R27": "Schultz et al. Segunda língua em idosos. Front Aging Neurosci, 2024.",
        "R28": "Baycrest e York University. Espanhol vs treino cerebral em idosos (comunicado).",
        "R29": "Harvard Study of Adult Development; Waldinger e Schulz, The Good Life, 2023."
    ]
    static func partes(_ fontes: String) -> [String] {
        fontes.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
    static func texto(_ codigo: String) -> String {
        if let t = lista[codigo] { return "[\(codigo)] \(t)" }
        return codigo
    }
}
