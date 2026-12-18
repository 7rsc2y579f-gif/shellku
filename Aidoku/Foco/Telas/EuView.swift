import SwiftUI

struct EuView: View {
    @Environment(Roteador.self) private var roteador
    @AppStorage(Notificacoes.chaveAtivas) private var notificacoesAtivas = false

    var body: some View {
        NavigationStack {
            List {
                Section("Práticas") {
                    NavigationLink { RespiracaoView() } label: { Linha("Suspiro cíclico", "5 minutos guiados", "wind") }
                }
                Section("Personalizar") {
                    NavigationLink { TemasView() } label: { Linha("Seus temas", "O que a busca de estudos procura", "magnifyingglass") }
                    NavigationLink { CidadeView() } label: { Linha("Sua cidade", "Para o card do tempo", "cloud.sun") }
                }
                Section {
                    NavigationLink { PausaConfigView() } label: { Linha("Pausa antes de rolar", "Atalhos do iPhone", "hand.raised") }
                    Toggle(isOn: interruptor) { Linha("Dicas em 3 horários", "9h, 15h e 21h", "bell") }
                } header: {
                    Text("Celular")
                } footer: {
                    Text("Lotes fixos funcionaram melhor que notificações soltas ou que desligar tudo [R14].")
                }
                Section {
                    Button { roteador.mostrarAjustesMangas = true } label: {
                        Linha("Ajustes de leitura", "Fontes, leitor, biblioteca, backups", "gearshape")
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("Mangás")
                } footer: {
                    Text("Os ajustes do Aidoku: fontes, leitor, downloads, rastreadores e sincronização.")
                }
                Section("Conteúdo") {
                    NavigationLink { BibliotecaView() } label: {
                        Linha("Biblioteca", "\(Biblioteca.todas.count) práticas com fontes", "books.vertical")
                    }
                    NavigationLink { SobreView() } label: { Linha("Sobre", "Evidência, limites e fontes de dados", "info.circle") }
                }
                Section {
                    LabeledContent("IA no aparelho", value: Redator.iaDisponivel ? "Ativa" : "Indisponível")
                } footer: {
                    Text("Resume estudos, traduz definições e escreve as dicas no próprio iPhone. Precisa da Apple Intelligence ativada.")
                }
            }
            .navigationTitle("Eu")
        }
    }

    private var interruptor: Binding<Bool> {
        Binding(
            get: { notificacoesAtivas },
            set: { novo in
                if novo {
                    Task {
                        let ok = await Notificacoes.pedirPermissao()
                        notificacoesAtivas = ok
                        if ok { Notificacoes.agendar() }
                    }
                } else {
                    notificacoesAtivas = false
                    Notificacoes.cancelar()
                }
            }
        )
    }
}

struct TemasView: View {
    @AppStorage(Temas.chaveAtivos) private var ativos = Temas.padrao
    @AppStorage(Temas.chaveExtras) private var extras = ""

    private var conjunto: Set<String> { Set(ativos.split(separator: ",").map(String.init)) }

    var body: some View {
        Form {
            Section {
                ForEach(Temas.todos) { t in
                    Toggle(t.nome, isOn: Binding(
                        get: { conjunto.contains(t.id) },
                        set: { liga in
                            var s = conjunto
                            if liga { s.insert(t.id) } else { s.remove(t.id) }
                            ativos = s.sorted().joined(separator: ",")
                        }
                    ))
                }
            } header: {
                Text("O que importa pra você")
            } footer: {
                Text("A busca diária de estudos usa estes temas e dá prioridade aos que combinam com o seu check-in.")
            }
            Section {
                TextField("ex.: rumination, journaling", text: $extras)
                    .textInputAutocapitalization(.never)
            } header: {
                Text("Palavras-chave extras")
            } footer: {
                Text("Separe por vírgula. Em inglês funciona melhor, porque a maioria dos estudos sai em inglês.")
            }
        }
        .navigationTitle("Seus temas")
    }
}

struct CidadeView: View {
    @State private var nome = ""
    @State private var atual: Lugar? = OpenMeteo.lugarSalvo
    @State private var status: String?
    @State private var buscando = false

    var body: some View {
        Form {
            if let atual {
                Section("Atual") { Text(atual.nome) }
            }
            Section {
                TextField("Nome da cidade", text: $nome)
                    .onSubmit { Task { await salvar() } }
                Button("Salvar") { Task { await salvar() } }
                    .disabled(nome.isEmpty || buscando)
            } footer: {
                Text(status ?? "Usada só para buscar o tempo no Open-Meteo. O app não usa GPS.")
            }
        }
        .navigationTitle("Sua cidade")
    }

    private func salvar() async {
        buscando = true
        do {
            if let l = try await OpenMeteo.geocodificar(nome) {
                OpenMeteo.salvar(l)
                atual = l
                status = "Salvo: \(l.nome)"
            } else {
                status = "Não encontrei essa cidade."
            }
        } catch {
            status = "Sem conexão agora."
        }
        buscando = false
    }
}

struct BibliotecaView: View {
    var body: some View {
        List {
            ForEach(Area.allCases) { area in
                let itens = Biblioteca.todas.filter { $0.area == area.rawValue }
                if !itens.isEmpty {
                    Section(area.nome) {
                        ForEach(itens) { i in
                            NavigationLink { IntervencaoDetalheView(intervencao: i) } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(i.titulo)
                                    Text("Evidência \(i.rotuloEvidencia)\(i.verificado ? "" : " · a conferir")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Biblioteca")
    }
}

struct IntervencaoDetalheView: View {
    let intervencao: Intervencao

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label(intervencao.areaInfo.nome, systemImage: intervencao.areaInfo.icone)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
                Text(intervencao.titulo).font(.largeTitle.bold()).fontDesign(.serif)
                SeloEvidencia(intervencao: intervencao)
                Text(intervencao.comoFazer)
                if !intervencao.verificado {
                    Text("Este item veio de conhecimento geral e ainda precisa ser conferido nas fontes originais.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if !intervencao.fontes.isEmpty {
                    TituloSecao("Fontes").padding(.top, 8)
                    ForEach(Referencias.partes(intervencao.fontes), id: \.self) { cod in
                        Text(Referencias.texto(cod)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct Passo: View {
    let numero: Int
    let texto: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(numero)")
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Color.orange, in: Circle())
            Text(texto)
        }
    }
}

struct PausaConfigView: View {
    @Environment(Roteador.self) private var roteador
    @AppStorage("pausasTotal") private var pausas = 0

    var body: some View {
        List {
            Section {
                Text("Quando você abre um app que te prende, o iPhone abre o Foco antes: um suspiro de 30 segundos e uma escolha. Se escolher rolar mesmo, o Foco te deixa em paz por 10 minutos.")
            }
            Section {
                Passo(numero: 1, texto: "Abra o Foco uma vez, para as ações dele aparecerem no app Atalhos.")
                Passo(numero: 2, texto: "No Atalhos, toque em Automação e depois em +. Escolha App, selecione o Instagram (e outros) e marque É Aberto.")
                Passo(numero: 3, texto: "Marque Executar Imediatamente.")
                Passo(numero: 4, texto: "Adicione a ação Precisa pausar?, do Foco.")
                Passo(numero: 5, texto: "Adicione a ação Se, com a condição: resultado é Verdadeiro.")
                Passo(numero: 6, texto: "Dentro do Se, adicione Pausa antes de rolar, do Foco.")
            } header: {
                Text("Como configurar (uma vez)")
            } footer: {
                Text("Os nomes podem variar um pouco conforme a versão do iOS.")
            }
            Section { Button("Testar a pausa agora") { roteador.mostrarPausa = true } }
            Section("Botão de Ação") {
                Text("No iPhone 16e: Ajustes › Botão de Ação › Atalho › Foco › Respirar. Um aperto abre o suspiro guiado.")
            }
            Section { LabeledContent("Pausas até agora", value: "\(pausas)") }
        }
        .navigationTitle("Pausa antes de rolar")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SobreView: View {
    var body: some View {
        List {
            Section("O que o app promete") {
                Text("A maioria das práticas tem efeito pequeno a médio, e muitos estudos são pequenos ou observacionais. Por isso cada item mostra a força da evidência, e os não conferidos aparecem como a conferir.")
                Text("O card Da pesquisa traz estudos recentes que ninguém curou. Use para ter ideias do que testar, não como verdade fechada.")
                Text("O app não faz diagnóstico nem substitui profissional. Se estiver num momento muito difícil, o CVV atende 24 horas pelo 188.")
            }
            Section("Fontes de dados") {
                LabeledContent("Estudos", value: "Europe PMC")
                LabeledContent("Tempo", value: "Open-Meteo, CC BY 4.0")
                LabeledContent("Frases", value: "Tatoeba, CC BY 2.0 FR")
                LabeledContent("Definições", value: "Wiktionary, CC BY-SA")
                LabeledContent("Clássicos", value: "Projeto Gutenberg via Gutendex")
                LabeledContent("Livros", value: "Open Library")
            }
            Section {
                Text("O leitor de mangá é baseado no Aidoku (github.com/Aidoku/Aidoku), software livre sob a licença GNU GPL v3. Este app também é distribuído sob a GPL v3.")
            } header: {
                Text("Créditos")
            }
        }
        .navigationTitle("Sobre")
    }
}
