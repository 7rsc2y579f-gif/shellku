import SwiftUI
import SwiftData

enum ModoLivros: String, CaseIterable, Identifiable {
    case estante = "Minha estante"
    case classicos = "Clássicos em francês"
    var id: String { rawValue }
}

struct LivrosView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \LivroSalvo.adicionadoEm, order: .reverse) private var livros: [LivroSalvo]
    @State private var modo: ModoLivros = .estante
    @State private var estante: EstadoLivro = .lendo
    @State private var busca = ""
    @State private var resultados: [OLDoc] = []
    @State private var classicos: [LivroLivre] = []
    @State private var carregando = false
    @State private var erro: String?

    private let colunas = [GridItem(.adaptive(minimum: 104, maximum: 140), spacing: 18, alignment: .top)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Modo", selection: $modo) {
                        ForEach(ModoLivros.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if carregando {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    } else if let erro {
                        ContentUnavailableView("Sem conexão", systemImage: "wifi.slash", description: Text(erro))
                    } else if modo == .estante {
                        if busca.isEmpty { estanteView } else { resultadosView }
                    } else {
                        classicosView
                    }
                }
                .padding(20)
            }
            .navigationTitle("Livros")
            .searchable(text: $busca, prompt: modo == .estante ? "Título, autor ou assunto" : "Buscar em francês")
            .onSubmit(of: .search) { Task { await buscar() } }
            .onChange(of: busca) { _, novo in
                if novo.isEmpty {
                    resultados = []
                    erro = nil
                    if modo == .classicos { Task { await buscar() } }
                }
            }
            .onChange(of: modo) { _, _ in
                erro = nil
                if modo == .classicos && classicos.isEmpty { Task { await buscar() } }
            }
        }
    }

    private var estanteView: some View {
        VStack(alignment: .leading, spacing: 20) {
            Picker("Estante", selection: $estante) {
                ForEach(EstadoLivro.allCases) { Text($0.nome).tag($0) }
            }
            .pickerStyle(.segmented)
            let lista = livros.filter { $0.estado == estante }
            if lista.isEmpty {
                ContentUnavailableView("Nada aqui ainda", systemImage: "books.vertical",
                                       description: Text("Busque um livro acima e adicione à estante."))
            } else {
                LazyVGrid(columns: colunas, alignment: .leading, spacing: 24) {
                    ForEach(lista) { livro in
                        NavigationLink { LivroDetalheView(livro: livro) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CapaView(capaID: livro.capaID, titulo: livro.titulo)
                                Text(livro.titulo).font(.footnote.weight(.semibold)).lineLimit(2)
                                Text(livro.autor).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var resultadosView: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if resultados.isEmpty {
                Text("Toque em Buscar no teclado.").foregroundStyle(.secondary)
            }
            ForEach(resultados) { doc in
                HStack(alignment: .top, spacing: 16) {
                    CapaView(capaID: doc.cover_i, titulo: doc.title ?? "").frame(width: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(doc.title ?? "Sem título").font(.headline).fontDesign(.serif).lineLimit(2)
                        Text(doc.autor).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        if let ano = doc.first_publish_year {
                            Text(String(ano)).font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    Spacer()
                    if let salvo = livros.first(where: { $0.chave == doc.key }) {
                        Text(salvo.estado.nome).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    } else {
                        Menu {
                            ForEach(EstadoLivro.allCases) { e in
                                Button(e.acao) { adicionar(doc, e) }
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                    }
                }
                .padding(.vertical, 12)
                Divider()
            }
            Text("Busca: Open Library.").font(.caption).foregroundStyle(.secondary).padding(.top, 12)
        }
    }

    private var classicosView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Livros em francês em domínio público. Leia um pouco por dia e selecione uma palavra para pesquisar ou traduzir.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: colunas, alignment: .leading, spacing: 24) {
                ForEach(classicos) { l in
                    NavigationLink { LeitorView(livro: l) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            CapaRemota(url: l.capa, titulo: l.titulo)
                            Text(l.titulo).font(.footnote.weight(.semibold)).lineLimit(2)
                            Text(l.autor).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(l.texto == nil)
                }
            }
            Text("Projeto Gutenberg, via Gutendex.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func buscar() async {
        let termo = busca.trimmingCharacters(in: .whitespaces)
        if modo == .estante && termo.isEmpty { return }
        carregando = true
        erro = nil
        do {
            if modo == .estante {
                resultados = try await OpenLibrary.buscar(termo)
            } else {
                classicos = try await Gutendex.buscar(termo)
            }
        } catch {
            erro = "Não deu para buscar agora. Confira a internet."
        }
        carregando = false
    }

    private func adicionar(_ d: OLDoc, _ e: EstadoLivro) {
        contexto.insert(LivroSalvo(chave: d.key, titulo: d.title ?? "Sem título", autor: d.autor,
                                   ano: d.first_publish_year, capaID: d.cover_i, estado: e))
        try? contexto.save()
    }
}

struct CapaRemota: View {
    let url: URL?
    let titulo: String

    var body: some View {
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                if let url {
                    AsyncImage(url: url) { fase in
                        if let imagem = fase.image {
                            imagem.resizable().scaledToFill()
                        } else {
                            CapaGenerica(titulo: titulo)
                        }
                    }
                } else {
                    CapaGenerica(titulo: titulo)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
    }
}

struct LivroDetalheView: View {
    @Bindable var livro: LivroSalvo
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                CapaView(capaID: livro.capaID, titulo: livro.titulo, tamanho: "L").frame(width: 180)
                Text(livro.titulo).font(.title.bold()).fontDesign(.serif).multilineTextAlignment(.center)
                Text(livro.autor).foregroundStyle(.secondary)
                Picker("Estado", selection: $livro.estado) {
                    ForEach(EstadoLivro.allCases) { Text($0.acao).tag($0) }
                }
                .pickerStyle(.segmented)
                Button("Remover da estante", role: .destructive) {
                    contexto.delete(livro)
                    try? contexto.save()
                    dismiss()
                }
                .padding(.top, 12)
            }
            .padding(24)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LeitorView: View {
    let livro: LivroLivre
    @AppStorage private var posicao: Int
    @State private var paragrafos: [String] = []
    @State private var carregando = true
    @State private var erro = false
    @State private var novoCartao: RascunhoCartao?

    init(livro: LivroLivre) {
        self.livro = livro
        _posicao = AppStorage(wrappedValue: 0, "leitura-\(livro.id)")
    }

    var body: some View {
        ScrollViewReader { leitor in
            ScrollView {
                if carregando {
                    ProgressView().padding(60)
                } else if erro {
                    ContentUnavailableView("Não deu para abrir", systemImage: "book.closed",
                                           description: Text("Confira a internet e tente de novo."))
                } else {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        Text(livro.titulo).font(.largeTitle.bold()).fontDesign(.serif)
                        Text(livro.autor).foregroundStyle(.secondary).padding(.bottom, 12)
                        ForEach(Array(paragrafos.enumerated()), id: \.offset) { i, p in
                            Text(p)
                                .font(.system(.body, design: .serif))
                                .lineSpacing(5)
                                .textSelection(.enabled)
                                .id(i)
                                .onAppear { posicao = i }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                }
            }
            .task {
                await carregar()
                if posicao > 0 { leitor.scrollTo(posicao, anchor: .top) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { novoCartao = RascunhoCartao() } label: { Image(systemName: "plus.rectangle.on.rectangle") }
            }
        }
        .sheet(item: $novoCartao) { r in NovoCartaoView(rascunho: r) }
    }

    private func carregar() async {
        guard paragrafos.isEmpty, let url = livro.texto else { carregando = false; return }
        do {
            paragrafos = try await Gutendex.paragrafos(url)
        } catch {
            erro = true
        }
        carregando = false
    }
}
