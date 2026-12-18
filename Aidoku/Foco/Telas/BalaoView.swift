import SwiftUI
import SwiftData

/// Folha aberta pelo botão "Ler balão" do leitor de mangá: texto reconhecido,
/// Wiktionary, frases do Tatoeba, tradução pela IA do aparelho e criação de flashcard.
struct BalaoView: View {
    let origem: String?

    @Environment(\.dismiss) private var dismiss
    @State private var texto: String
    @State private var palavra: String
    @State private var traducaoFrase: String?
    @State private var textoTraduzido: String?
    @State private var traduzindo = false
    @State private var traducaoPalavra: String?
    @State private var definicoes: [Definicao] = []
    @State private var frases: [Frase] = []
    @State private var buscando = false
    @State private var novoCartao: RascunhoCartao?

    init(texto: String, origem: String? = nil) {
        self.origem = origem
        _texto = State(initialValue: texto)
        _palavra = State(initialValue: Self.palavras(em: texto).first ?? "")
    }

    private var palavras: [String] { Self.palavras(em: texto) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Texto do balão", text: $texto, axis: .vertical)
                        .fontDesign(.serif)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button { Voz.shared.falar(texto) } label: {
                        Label("Ouvir", systemImage: "speaker.wave.2")
                    }
                } header: {
                    Text("No balão")
                } footer: {
                    Text("Se a leitura errou alguma letra, corrija aqui.")
                }

                Section("Em português (IA do aparelho)") {
                    if traduzindo {
                        HStack { ProgressView(); Text("Traduzindo…").foregroundStyle(.secondary) }
                    } else if let traducaoFrase {
                        Text(traducaoFrase).font(.headline)
                    } else {
                        Text(Redator.iaDisponivel
                             ? "Não foi possível traduzir."
                             : "A tradução precisa da Apple Intelligence ativada (iOS 26 ou mais novo).")
                            .foregroundStyle(.secondary)
                    }
                    if textoTraduzido != nil, textoTraduzido != texto, !traduzindo {
                        Button("Traduzir de novo") { Task { await traduzirFrase() } }
                    }
                }

                if !palavras.isEmpty {
                    Section("Palavras") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(palavras, id: \.self) { p in
                                    Button(p) { palavra = p }
                                        .buttonStyle(.bordered)
                                        .buttonBorderShape(.capsule)
                                        .tint(p == palavra ? .orange : .secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                if !palavra.isEmpty {
                    secaoPalavra
                    secaoFrases
                    Section {
                        Button {
                            novoCartao = RascunhoCartao(
                                frente: palavra,
                                verso: traducaoPalavra ?? definicoes.first?.texto ?? "",
                                exemplo: texto,
                                origem: origem
                            )
                        } label: {
                            Label("Criar flashcard com “\(palavra)”", systemImage: "plus.rectangle.on.rectangle")
                        }
                    }
                }
            }
            .navigationTitle("Ler balão")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
            .task { await traduzirFrase() }
            .task(id: palavra) { await buscarPalavra() }
            .sheet(item: $novoCartao) { r in NovoCartaoView(rascunho: r) }
        }
    }

    private var secaoPalavra: some View {
        Section {
            if buscando {
                HStack { ProgressView(); Text("Buscando no Wiktionary…").foregroundStyle(.secondary) }
            } else {
                if let traducaoPalavra {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Em português (IA)").font(.caption).foregroundStyle(.secondary)
                        Text(traducaoPalavra).font(.headline)
                    }
                }
                if definicoes.isEmpty {
                    Text("Nenhuma definição encontrada.").foregroundStyle(.secondary)
                }
                ForEach(definicoes) { d in
                    VStack(alignment: .leading, spacing: 4) {
                        if !d.classe.isEmpty {
                            Text(d.classe).font(.caption.weight(.semibold)).foregroundStyle(.orange)
                        }
                        Text(d.texto)
                        if let ex = d.exemplo, !ex.isEmpty {
                            Text(ex).font(.subheadline).italic().fontDesign(.serif).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } header: {
            Text(palavra)
        } footer: {
            Text("Definições em inglês do Wiktionary (CC BY-SA).")
        }
    }

    private var secaoFrases: some View {
        Section {
            if !buscando && frases.isEmpty {
                Text("Nenhuma frase encontrada.").foregroundStyle(.secondary)
            }
            ForEach(frases) { f in
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(f.texto).fontDesign(.serif)
                        if let t = f.traducao {
                            Text(t).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        if let a = f.audio { Reprodutor.shared.tocar(a) } else { Voz.shared.falar(f.texto) }
                    } label: {
                        Image(systemName: f.audio == nil ? "speaker.wave.2" : "waveform")
                    }
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text("Frases do Tatoeba")
        } footer: {
            Text("Frases da comunidade Tatoeba (CC BY 2.0 FR).")
        }
    }

    private func traduzirFrase() async {
        let alvo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !alvo.isEmpty else { return }
        traduzindo = true
        traducaoFrase = await Redator.traduzir(alvo)
        textoTraduzido = texto
        traduzindo = false
    }

    private func buscarPalavra() async {
        let p = palavra
        guard !p.isEmpty else { return }
        buscando = true
        traducaoPalavra = nil
        async let d = try? Wiktionary.definicoes(p)
        async let f = try? Tatoeba.buscar(p)
        let defs = await d ?? []
        let achadas = await f ?? []
        guard p == palavra else { return }
        definicoes = defs
        frases = achadas
        buscando = false
        if let primeira = defs.first {
            let t = await Redator.traduzir("\(p): \(primeira.texto)")
            if p == palavra { traducaoPalavra = t }
        }
    }

    /// Palavras do balão em minúsculas, sem pontuação e sem elisões (l', d', qu'…).
    static func palavras(em texto: String) -> [String] {
        let elisoes = ["jusqu'", "lorsqu'", "puisqu'", "qu'", "l'", "d'", "j'", "m'", "n'", "s'", "t'", "c'"]
        var vistas = Set<String>()
        var saida: [String] = []
        let normalizado = texto
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "-\n", with: "")
            .lowercased()
        let separadores = CharacterSet.letters.union(CharacterSet(charactersIn: "'-")).inverted
        for bruta in normalizado.components(separatedBy: separadores) {
            var p = bruta.trimmingCharacters(in: CharacterSet(charactersIn: "'-"))
            for e in elisoes where p.hasPrefix(e) && p.count > e.count {
                p = String(p.dropFirst(e.count))
                break
            }
            guard p.count > 1, !vistas.contains(p) else { continue }
            vistas.insert(p)
            saida.append(p)
        }
        return saida
    }
}
