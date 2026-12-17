import SwiftUI
import SwiftData

struct HojeView: View {
    @Environment(Roteador.self) private var roteador
    @Query(sort: \CheckIn.data, order: .reverse) private var checkIns: [CheckIn]
    @Query private var cartoes: [Flashcard]
    @AppStorage("planoSeEntao") private var plano = Textos.planoSeEntao
    @AppStorage("dicaData") private var dicaData = ""
    @AppStorage("dicaID") private var dicaID = 0
    @AppStorage("dicaTexto") private var dicaTexto = ""
    @AppStorage("dicaPorIA") private var dicaPorIA = false
    @AppStorage("dicaComCheckIn") private var dicaComCheckIn = false
    @AppStorage("feitoData") private var feitoData = ""
    @State private var mostrandoCheckIn = false
    @State private var editandoPlano = false
    @State private var escrevendo = false
    @State private var estudo: EstudoDoDia? = PesquisaDoDia.cache()
    @State private var carregandoEstudo = false
    @State private var erroEstudo = false
    @State private var lugar: Lugar? = OpenMeteo.lugarSalvo
    @State private var clima: Clima?

    private var hoje: String { DiaChave.de(.now) }
    private var checkInHoje: CheckIn? { checkIns.first { Calendar.current.isDateInToday($0.data) } }
    private var dica: Intervencao? { Biblioteca.item(dicaID) }

    private var saudacao: String {
        let h = Calendar.current.component(.hour, from: .now)
        if h >= 5 && h < 12 { return "Bom dia" }
        if h >= 12 && h < 18 { return "Boa tarde" }
        return "Boa noite"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    checkInSecao
                    if let c = checkInHoje, c.humor == 1 { apoio }
                    dicaSecao
                    estudoSecao
                    climaSecao
                    planoSecao
                    atalhosSecao
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(saudacao)
            .refreshable {
                await carregarClima()
                await carregarEstudo(forcar: false)
            }
            .sheet(isPresented: $mostrandoCheckIn) { CheckInView(existente: checkInHoje) }
            .sheet(isPresented: $editandoPlano) { PlanoSeEntaoView(plano: $plano) }
            .task(id: checkInHoje?.persistentModelID) { await prepararDica() }
            .task {
                await carregarClima()
                await carregarEstudo(forcar: false)
            }
        }
    }

    // MARK: Seções

    @ViewBuilder private var checkInSecao: some View {
        if let c = checkInHoje {
            Cartao {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label {
                            Text("Check-in feito").font(.headline)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        Spacer()
                        Button("Editar") { mostrandoCheckIn = true }.font(.subheadline)
                    }
                    HStack {
                        Mini(rotulo: "Sono", valor: c.sono)
                        Mini(rotulo: "Energia", valor: c.energia)
                        Mini(rotulo: "Humor", valor: c.humor)
                        Mini(rotulo: "Foco", valor: c.foco)
                    }
                }
            }
        } else {
            Cartao {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Como você está?").font(.title2.bold()).fontDesign(.serif)
                    Text("Check-in de 30 segundos. Ele escolhe a dica e o tema da pesquisa de hoje.")
                        .foregroundStyle(.secondary)
                    Button { mostrandoCheckIn = true } label: {
                        Text("Fazer check-in").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .padding(.top, 6)
                }
            }
        }
    }

    private var apoio: some View {
        Cartao {
            VStack(alignment: .leading, spacing: 8) {
                Text("Dia pesado").font(.headline)
                Text("Você não precisa resolver tudo hoje. Falar com alguém de confiança costuma ajudar. Se estiver difícil demais, o CVV atende 24 horas pelo 188, de graça.")
                    .foregroundStyle(.secondary)
                Link("Ligar para o 188", destination: URL(string: "tel:188")!)
                    .font(.subheadline.weight(.semibold))
            }
        }
    }

    @ViewBuilder private var dicaSecao: some View {
        if let dica {
            VStack(alignment: .leading, spacing: 12) {
                TituloSecao("Para hoje")
                Cartao {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(dica.areaInfo.nome, systemImage: dica.areaInfo.icone)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text(dica.titulo).font(.title2.bold()).fontDesign(.serif)
                        Text(dicaTexto.isEmpty ? dica.comoFazer : dicaTexto)
                            .foregroundStyle(.secondary)
                            .opacity(escrevendo ? 0.4 : 1)
                        if dicaPorIA && !escrevendo {
                            Label("Escrito pela IA do iPhone a partir da biblioteca", systemImage: "sparkles")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        HStack {
                            NavigationLink { IntervencaoDetalheView(intervencao: dica) } label: {
                                SeloEvidencia(intervencao: dica)
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            if feitoData == hoje {
                                Label("Feito", systemImage: "checkmark")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.green)
                            } else {
                                Button("Fiz") { withAnimation { feitoData = hoje } }
                                    .buttonStyle(.borderedProminent)
                                    .buttonBorderShape(.capsule)
                            }
                        }
                    }
                }
            }
        }
    }

    private var estudoSecao: some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloSecao("Da pesquisa")
            Cartao {
                if let e = estudo {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(e.tema, systemImage: "doc.text.magnifyingglass")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text(e.estudo.titulo).font(.headline).fontDesign(.serif).lineLimit(4)
                        Text(e.resumo ?? "Resumo em português indisponível neste aparelho. Toque em Ler o estudo para ver o original.")
                            .foregroundStyle(.secondary)
                        Text([e.estudo.revista, e.estudo.ano].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        HStack {
                            if let link = e.estudo.link {
                                Link("Ler o estudo", destination: link).font(.subheadline.weight(.semibold))
                            }
                            Spacer()
                            Button {
                                Task { await carregarEstudo(forcar: true) }
                            } label: {
                                Label("Outro", systemImage: "arrow.clockwise")
                            }
                            .font(.subheadline)
                            .disabled(carregandoEstudo)
                        }
                    }
                    .opacity(carregandoEstudo ? 0.5 : 1)
                } else if carregandoEstudo {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Buscando estudos recentes…").foregroundStyle(.secondary)
                    }
                } else {
                    Text(erroEstudo ? "Sem conexão agora. Puxe a tela para atualizar." : "Puxe a tela para buscar um estudo.")
                        .foregroundStyle(.secondary)
                }
            }
            Text("Estudo recente do Europe PMC, escolhido pelos seus temas e pelo check-in. Não é curado: um estudo sozinho não fecha questão.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var climaSecao: some View {
        if let lugar {
            VStack(alignment: .leading, spacing: 12) {
                TituloSecao("Lá fora")
                Cartao {
                    if let c = clima {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text("\(Int(c.temperatura.rounded()))°")
                                    .font(.system(size: 34, weight: .semibold, design: .serif))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.descricao).font(.subheadline.weight(.semibold))
                                    Text(lugar.nome).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("UV \(Int(c.uvMax.rounded()))")
                                    Text("Chuva \(c.chuva)%")
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Text(c.sugestao)
                        }
                    } else {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Vendo o tempo…").foregroundStyle(.secondary)
                        }
                    }
                }
                Text("Dados do tempo: Open-Meteo (CC BY 4.0).").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var planoSecao: some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloSecao("Seu plano se-então")
            Button { editandoPlano = true } label: {
                Cartao {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(plano)
                            .fontDesign(.serif)
                            .italic()
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Text("Toque para editar").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var atalhosSecao: some View {
        let pendentes = SessaoRevisao.fila(de: cartoes).count
        return HStack(spacing: 12) {
            Bloco(titulo: "Respirar", subtitulo: "Suspiro cíclico, 5 min", icone: "wind") {
                roteador.mostrarRespiracao = true
            }
            Bloco(titulo: "Francês", subtitulo: pendentes == 0 ? "Tudo em dia" : "\(pendentes) para revisar",
                  icone: "character.book.closed") {
                roteador.aba = .frances
            }
        }
    }

    // MARK: Carregamento

    private func prepararDica() async {
        let temCheckIn = checkInHoje != nil
        if dicaData == hoje, dicaID != 0, Biblioteca.item(dicaID) != nil, dicaComCheckIn || !temCheckIn { return }
        let base = checkInHoje ?? checkIns.first
        let sinais = Recomendador.sinais(de: base)
        let anterior: Int? = dicaData == hoje ? nil : dicaID
        guard let escolhida = Recomendador.escolher(sinais, evitando: anterior) else { return }
        if escolhida.id != dicaID || dicaData != hoje { feitoData = "" }
        dicaID = escolhida.id
        dicaData = hoje
        dicaComCheckIn = temCheckIn
        dicaTexto = escolhida.comoFazer
        dicaPorIA = false
        escrevendo = true
        let resultado = await Redator.dica(para: escolhida, resumo: sinais.resumo)
        dicaTexto = resultado.texto
        dicaPorIA = resultado.porIA
        escrevendo = false
    }

    private func carregarEstudo(forcar: Bool) async {
        carregandoEstudo = true
        erroEstudo = false
        let sinais = Recomendador.sinais(de: checkInHoje ?? checkIns.first).conjunto
        do {
            estudo = try await PesquisaDoDia.obter(sinais: sinais, forcar: forcar)
        } catch {
            erroEstudo = estudo == nil
        }
        carregandoEstudo = false
    }

    private func carregarClima() async {
        lugar = OpenMeteo.lugarSalvo
        guard let l = lugar else { return }
        clima = try? await OpenMeteo.hoje(l)
    }
}

// MARK: - Check-in

struct CheckInView: View {
    var existente: CheckIn?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @AppStorage("ultimoEstudo") private var ultimoEstudo = ""
    @State private var sono = 3
    @State private var energia = 3
    @State private var humor = 3
    @State private var foco = 3
    @State private var sol = false
    @State private var movimento = false
    @State private var social = false
    @State private var aprendeu = false
    @State private var nota = ""
    @State private var carregado = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    EscalaLinha(titulo: "Sono de ontem", icone: "moon.stars", valor: $sono)
                    EscalaLinha(titulo: "Energia", icone: "bolt", valor: $energia)
                    EscalaLinha(titulo: "Humor", icone: "face.smiling", valor: $humor)
                    EscalaLinha(titulo: "Foco", icone: "scope", valor: $foco)
                } header: {
                    Text("De 1 a 5")
                }
                Section("Hoje você…") {
                    Toggle("Pegou sol", isOn: $sol)
                    Toggle("Se mexeu", isOn: $movimento)
                    Toggle("Conversou com alguém", isOn: $social)
                    Toggle("Aprendeu algo novo", isOn: $aprendeu)
                }
                Section("Uma linha sobre o dia") {
                    TextField("Opcional", text: $nota, axis: .vertical)
                }
            }
            .navigationTitle("Check-in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Salvar", action: salvar).fontWeight(.semibold) }
            }
            .onAppear(perform: carregar)
        }
    }

    private func carregar() {
        guard !carregado else { return }
        carregado = true
        if let e = existente {
            sono = e.sono; energia = e.energia; humor = e.humor; foco = e.foco
            sol = e.sol; movimento = e.movimento; social = e.social; aprendeu = e.aprendeu
            nota = e.nota
        } else {
            aprendeu = ultimoEstudo == DiaChave.de(.now)
        }
    }

    private func salvar() {
        let c = existente ?? CheckIn()
        c.sono = sono; c.energia = energia; c.humor = humor; c.foco = foco
        c.sol = sol; c.movimento = movimento; c.social = social; c.aprendeu = aprendeu
        c.nota = nota
        if existente == nil { contexto.insert(c) }
        try? contexto.save()
        dismiss()
    }
}

struct EscalaLinha: View {
    let titulo: String
    let icone: String
    @Binding var valor: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(titulo, systemImage: icone)
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { n in
                    Button { valor = n } label: {
                        Text("\(n)")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(n == valor ? Color.orange : Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(n == valor ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: valor)
    }
}

struct PlanoSeEntaoView: View {
    @Binding var plano: String
    @Environment(\.dismiss) private var dismiss
    @State private var rascunho = ""
    private let exemplos = [
        "Se eu abrir o Instagram sem pensar, então faço um suspiro e abro o francês.",
        "Se eu pegar o celular na cama, então coloco ele longe e leio 5 páginas.",
        "Se eu travar numa tarefa, então escrevo só o primeiro passo dela.",
        "Se eu me pegar adiando, então falo comigo como falaria com um amigo."
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Se…, então…", text: $rascunho, axis: .vertical).lineLimit(2...5)
                } footer: {
                    Text("Planos se-então tiveram efeito médio a grande em 94 testes [R17]. Quanto mais concreta a situação, melhor.")
                }
                Section("Exemplos") {
                    ForEach(exemplos, id: \.self) { e in
                        Button(e) { rascunho = e }.foregroundStyle(.primary)
                    }
                }
            }
            .navigationTitle("Plano se-então")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { plano = rascunho; dismiss() }
                        .disabled(rascunho.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { rascunho = plano }
        }
    }
}
