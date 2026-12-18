import SwiftUI
import SwiftData

struct RascunhoCartao: Identifiable {
    let id = UUID()
    var frente = ""
    var verso = ""
    var exemplo = ""
    var origem: String? = nil
}

struct ResultadoBusca {
    let termo: String
    let definicoes: [Definicao]
    let frases: [Frase]
    let traducao: String?
}

struct FrancesView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Flashcard.criadoEm, order: .reverse) private var cartoes: [Flashcard]
    @State private var revisando = false
    @State private var novoCartao: RascunhoCartao?
    @State private var busca = ""
    @State private var termoDicionario: TermoDicionario?
    @State private var resultado: ResultadoBusca?
    @State private var buscando = false

    private var termo: String { busca.trimmingCharacters(in: .whitespaces) }
    private var fila: [Flashcard] { SessaoRevisao.fila(de: cartoes) }
    private var filtrados: [Flashcard] {
        guard !termo.isEmpty else { return cartoes }
        return cartoes.filter { $0.frente.localizedCaseInsensitiveContains(termo) || $0.verso.localizedCaseInsensitiveContains(termo) }
    }

    var body: some View {
        NavigationStack {
            List {
                if termo.isEmpty {
                    Section { cartaoRevisao }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } else {
                    acoesBusca
                    if buscando {
                        Section { HStack { ProgressView(); Text("Buscando no Wiktionary e no Tatoeba…").foregroundStyle(.secondary) } }
                    } else if let r = resultado, r.termo == termo {
                        resultadosBusca(r)
                    } else {
                        Section { Text("Toque em Buscar no teclado para ver definições e frases reais.").foregroundStyle(.secondary) }
                    }
                }
                Section(termo.isEmpty ? "Seus cartões" : "Nos seus cartões") {
                    ForEach(filtrados) { c in
                        NavigationLink { CartaoDetalheView(cartao: c) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.frente).font(.body.weight(.medium)).fontDesign(.serif)
                                Text(c.verso).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { indices in
                        let alvo = indices.map { filtrados[$0] }
                        alvo.forEach { contexto.delete($0) }
                    }
                }
            }
            .navigationTitle("Francês")
            .searchable(text: $busca, prompt: "Palavra ou frase")
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onSubmit(of: .search) { Task { await pesquisar() } }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { novoCartao = RascunhoCartao() } label: { Image(systemName: "plus") }
                }
            }
            .fullScreenCover(isPresented: $revisando) { RevisaoView(fila: fila) }
            .sheet(item: $novoCartao) { r in NovoCartaoView(rascunho: r) }
            .sheet(item: $termoDicionario) { t in DicionarioView(termo: t.termo).ignoresSafeArea() }
        }
    }

    private var cartaoRevisao: some View {
        Cartao {
            VStack(alignment: .leading, spacing: 8) {
                Text("REVISÃO DE HOJE").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(fila.isEmpty ? "Tudo em dia" : "\(fila.count) cartões")
                    .font(.largeTitle.bold())
                    .fontDesign(.serif)
                Text("Pouco por dia vence muito de uma vez. Os errados voltam até você acertar.")
                    .foregroundStyle(.secondary)
                Button { revisando = true } label: { Text("Começar").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(fila.isEmpty)
                    .padding(.top, 6)
            }
        }
    }

    private var acoesBusca: some View {
        Section {
            Button { termoDicionario = TermoDicionario(termo: termo) } label: {
                Label("Dicionário do iPhone", systemImage: "text.book.closed")
            }
            Button { Voz.shared.falar(termo) } label: {
                Label("Ouvir pronúncia", systemImage: "speaker.wave.2")
            }
            Button { novoCartao = RascunhoCartao(frente: termo, verso: resultado?.traducao ?? "") } label: {
                Label("Criar cartão", systemImage: "plus.rectangle.on.rectangle")
            }
        }
    }

    @ViewBuilder
    private func resultadosBusca(_ r: ResultadoBusca) -> some View {
        if !r.definicoes.isEmpty {
            Section {
                if let t = r.traducao {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Em português (IA)").font(.caption).foregroundStyle(.secondary)
                        Text(t).font(.headline)
                    }
                }
                ForEach(r.definicoes) { d in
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
            } header: {
                Text("Dicionário")
            } footer: {
                Text("Definições em inglês do Wiktionary (CC BY-SA).")
            }
        }
        Section {
            if r.frases.isEmpty {
                Text("Nenhuma frase encontrada.").foregroundStyle(.secondary)
            }
            ForEach(r.frases) { f in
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
                    Button {
                        novoCartao = RascunhoCartao(frente: r.termo, verso: r.traducao ?? "", exemplo: f.texto)
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text("Frases reais")
        } footer: {
            Text("Frases da comunidade Tatoeba (CC BY 2.0 FR). O ícone de onda indica áudio gravado por uma pessoa.")
        }
    }

    private func pesquisar() async {
        let t = termo
        guard !t.isEmpty else { return }
        buscando = true
        async let d = try? Wiktionary.definicoes(t.lowercased())
        async let f = try? Tatoeba.buscar(t)
        let defs = await d ?? []
        let frases = await f ?? []
        var traducao: String? = nil
        if let primeira = defs.first {
            traducao = await Redator.traduzir("\(t): \(primeira.texto)")
        }
        resultado = ResultadoBusca(termo: t, definicoes: defs, frases: frases, traducao: traducao)
        buscando = false
    }
}

// MARK: - Revisão

struct RevisaoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @AppStorage("ultimoEstudo") private var ultimoEstudo = ""
    @State private var fila: [Flashcard]
    @State private var mostrandoVerso = false
    @State private var feitos = 0

    init(fila: [Flashcard]) {
        _fila = State(initialValue: fila)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if let atual = fila.first {
                    ProgressView(value: Double(feitos), total: Double(feitos + fila.count)).tint(.orange)
                    Spacer()
                    cartao(atual)
                    Spacer()
                    if mostrandoVerso {
                        botoes(atual)
                    } else {
                        Button { withAnimation(.snappy) { mostrandoVerso = true } } label: {
                            Text("Mostrar resposta").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .controlSize(.large)
                    }
                } else {
                    ContentUnavailableView("Tudo revisado", systemImage: "checkmark.seal",
                                           description: Text("Volte amanhã. Pouco por dia vence muito de uma vez."))
                }
            }
            .padding(24)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Revisão")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } }
            }
        }
    }

    private func cartao(_ c: Flashcard) -> some View {
        VStack(spacing: 18) {
            Text(c.frente)
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
            Button { Voz.shared.falar(c.frente) } label: {
                Image(systemName: "speaker.wave.2.fill").font(.title3)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            if mostrandoVerso {
                Divider().padding(.horizontal, 40)
                Text(c.verso).font(.title2).multilineTextAlignment(.center)
                if !c.exemplo.isEmpty {
                    Button { Voz.shared.falar(c.exemplo) } label: {
                        Text(c.exemplo)
                            .italic()
                            .fontDesign(.serif)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, minHeight: 280)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { mostrandoVerso = true } }
    }

    private func botoes(_ c: Flashcard) -> some View {
        HStack(spacing: 10) {
            ForEach(Nota.allCases) { n in
                Button { avaliar(c, n) } label: {
                    VStack(spacing: 2) {
                        Text(n.rotulo).font(.subheadline.weight(.semibold))
                        Text(FSRS.previa(c, nota: n)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .tint(n == .errei ? .red : (n == .facil ? .green : .orange))
            }
        }
    }

    private func avaliar(_ c: Flashcard, _ nota: Nota) {
        FSRS.aplicar(c, nota: nota)
        try? contexto.save()
        ultimoEstudo = DiaChave.de(.now)
        withAnimation {
            fila.removeFirst()
            if nota == .errei { fila.append(c) } else { feitos += 1 }
            mostrandoVerso = false
        }
    }
}

// MARK: - Criar e editar cartão

struct NovoCartaoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @State private var frente: String
    @State private var verso: String
    @State private var exemplo: String
    @State private var termoDicionario: TermoDicionario?
    private let origem: String?

    init(rascunho: RascunhoCartao) {
        origem = rascunho.origem
        _frente = State(initialValue: rascunho.frente)
        _verso = State(initialValue: rascunho.verso)
        _exemplo = State(initialValue: rascunho.exemplo)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Francês") {
                    TextField("palavra ou frase", text: $frente).textInputAutocapitalization(.never)
                    HStack {
                        Button("Ouvir") { Voz.shared.falar(frente) }
                        Spacer()
                        Button("Dicionário") { termoDicionario = TermoDicionario(termo: frente) }
                    }
                    .buttonStyle(.borderless)
                    .disabled(frente.isEmpty)
                }
                Section("Português") {
                    TextField("significado", text: $verso, axis: .vertical)
                }
                Section {
                    TextField("frase de exemplo (opcional)", text: $exemplo, axis: .vertical)
                } header: {
                    Text("Exemplo")
                } footer: {
                    Text("Um exemplo concreto, de preferência ligado à sua vida, ajuda a lembrar [R24].")
                }
            }
            .navigationTitle("Novo cartão")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        let cartao = Flashcard(frente: frente.trimmingCharacters(in: .whitespaces),
                                               verso: verso.trimmingCharacters(in: .whitespaces),
                                               exemplo: exemplo)
                        cartao.origem = origem
                        contexto.insert(cartao)
                        try? contexto.save()
                        if origem != nil {
                            NotificationCenter.default.post(name: .palavrasDoCapituloMudaram, object: nil)
                        }
                        dismiss()
                    }
                    .disabled(frente.isEmpty || verso.isEmpty)
                }
            }
            .sheet(item: $termoDicionario) { t in DicionarioView(termo: t.termo).ignoresSafeArea() }
        }
    }
}

struct CartaoDetalheView: View {
    @Bindable var cartao: Flashcard

    var body: some View {
        Form {
            Section("Francês") {
                TextField("Frente", text: $cartao.frente)
                Button { Voz.shared.falar(cartao.frente) } label: { Label("Ouvir", systemImage: "speaker.wave.2") }
            }
            Section("Português") { TextField("Verso", text: $cartao.verso, axis: .vertical) }
            Section("Exemplo") { TextField("Exemplo", text: $cartao.exemplo, axis: .vertical) }
            Section("Revisão") {
                LabeledContent("Próxima", value: cartao.vencimento.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Revisões", value: "\(cartao.repeticoes)")
                LabeledContent("Erros", value: "\(cartao.lapsos)")
            }
        }
        .navigationTitle(cartao.frente)
        .navigationBarTitleDisplayMode(.inline)
    }
}
