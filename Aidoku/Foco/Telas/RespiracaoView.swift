import SwiftUI

enum FaseRespiracao: Equatable {
    case pronto, inspira, inspiraMais, expira, fim

    var texto: String {
        switch self {
        case .pronto: return "Pronto?"
        case .inspira: return "Inspire"
        case .inspiraMais: return "Mais um pouco"
        case .expira: return "Solte devagar"
        case .fim: return "Pronto"
        }
    }
}

struct RespiracaoView: View {
    var duracao: TimeInterval = 300
    var compacta = false
    var iniciarSozinha = false
    var mostrarFechar = false
    var aoTerminar: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var fase: FaseRespiracao = .pronto
    @State private var escala: CGFloat = 0.55
    @State private var fim: Date?
    @State private var tarefa: Task<Void, Never>?

    var body: some View {
        VStack(spacing: compacta ? 20 : 32) {
            if !compacta {
                Text("Inspire pelo nariz, puxe mais um pouquinho de ar e solte devagar pela boca.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color.orange.opacity(0.55), Color.orange.opacity(0.12)],
                                         center: .center, startRadius: 10, endRadius: 160))
                    .scaleEffect(escala)
                Circle().stroke(Color.orange.opacity(0.25), lineWidth: 1)
                Text(fase.texto).font(.title3.weight(.semibold)).fontDesign(.serif)
            }
            .frame(width: compacta ? 220 : 280, height: compacta ? 220 : 280)
            .sensoryFeedback(.impact(weight: .light), trigger: fase)

            if let fim {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(restante(ate: fim, agora: ctx.date))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if !compacta {
                Button(tarefa == nil ? "Começar" : "Parar") {
                    if tarefa == nil { iniciar() } else { parar() }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: compacta ? nil : CGFloat.infinity)
        .navigationTitle(compacta ? "" : "Suspiro cíclico")
        .toolbar {
            if mostrarFechar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { parar(); dismiss() }
                }
            }
        }
        .onAppear { if iniciarSozinha && tarefa == nil { iniciar() } }
        .onDisappear { parar() }
    }

    private func restante(ate fim: Date, agora: Date) -> String {
        let s = max(0, Int(fim.timeIntervalSince(agora)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func iniciar() {
        let limite = Date.now.addingTimeInterval(duracao)
        fim = limite
        tarefa = Task { @MainActor in
            while !Task.isCancelled && Date.now < limite {
                await etapa(.inspira, escala: 0.85, segundos: 2.5)
                await etapa(.inspiraMais, escala: 1.0, segundos: 1.0)
                await etapa(.expira, escala: 0.55, segundos: 6.5)
            }
            guard !Task.isCancelled else { return }
            fase = .fim
            tarefa = nil
            fim = nil
            aoTerminar?()
        }
    }

    private func etapa(_ f: FaseRespiracao, escala nova: CGFloat, segundos: Double) async {
        guard !Task.isCancelled else { return }
        fase = f
        withAnimation(.easeInOut(duration: segundos)) { escala = nova }
        try? await Task.sleep(for: .seconds(segundos))
    }

    private func parar() {
        tarefa?.cancel()
        tarefa = nil
        fim = nil
        fase = .pronto
        withAnimation { escala = 0.55 }
    }
}

struct PausaView: View {
    @Environment(Roteador.self) private var roteador
    @Environment(\.dismiss) private var dismiss
    @AppStorage("pausasTotal") private var pausasTotal = 0
    @AppStorage("planoSeEntao") private var plano = Textos.planoSeEntao
    @State private var respirou = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            if !respirou {
                Text("Antes de rolar…").font(.largeTitle.bold()).fontDesign(.serif)
                Text("Um suspiro cíclico. Leva 30 segundos.").foregroundStyle(.secondary)
                RespiracaoView(duracao: 30, compacta: true, iniciarSozinha: true, aoTerminar: {
                    withAnimation { respirou = true }
                })
                Button("Pular") { withAnimation { respirou = true } }
                    .foregroundStyle(.secondary)
            } else {
                Text("E agora?").font(.largeTitle.bold()).fontDesign(.serif)
                Text(plano)
                    .italic()
                    .fontDesign(.serif)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                VStack(spacing: 12) {
                    BotaoGrande(titulo: "5 minutos de francês", icone: "character.book.closed") { ir(.frances) }
                    BotaoGrande(titulo: "Ler um pouco", icone: "book") {
                        roteador.segmentoLer = .livros
                        ir(.ler)
                    }
                    Button {
                        Liberacao.liberar(minutos: 10)
                        dismiss()
                    } label: {
                        VStack(spacing: 2) {
                            Text("Vou rolar mesmo, tudo bem")
                            Text("Sem culpa. Volto a perguntar em 10 minutos.").font(.caption)
                        }
                    }
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                }
            }
            Spacer()
        }
        .padding(24)
        .onAppear { pausasTotal += 1 }
    }

    private func ir(_ aba: Aba) {
        roteador.aba = aba
        dismiss()
    }
}
