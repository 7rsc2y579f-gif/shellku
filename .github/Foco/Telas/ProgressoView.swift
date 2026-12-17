import SwiftUI
import SwiftData
import Charts

enum Metrica: String, CaseIterable, Identifiable {
    case humor = "Humor", energia = "Energia", sono = "Sono", foco = "Foco"
    var id: String { rawValue }

    func valor(_ c: CheckIn) -> Int {
        switch self {
        case .humor: return c.humor
        case .energia: return c.energia
        case .sono: return c.sono
        case .foco: return c.foco
        }
    }
}

struct ProgressoView: View {
    @Query(sort: \CheckIn.data) private var checkIns: [CheckIn]
    @Query private var cartoes: [Flashcard]
    @AppStorage("pausasTotal") private var pausas = 0
    @State private var metrica: Metrica = .humor

    private var recentes: [CheckIn] {
        let limite = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .distantPast
        return checkIns.filter { $0.data >= limite }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if recentes.count < 3 {
                        Cartao {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Seus padrões aparecem aqui").font(.headline)
                                Text("Faça o check-in por alguns dias. Com 3 já dá para ver a curva; os padrões precisam de mais dias.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Cartao { grafico }
                    }
                    TituloSecao("Padrões")
                    padroes
                    TituloSecao("Números")
                    HStack(spacing: 12) {
                        numero(checkIns.count, "check-ins")
                        numero(cartoes.filter { $0.repeticoes > 0 }.count, "palavras estudadas")
                        numero(pausas, "pausas")
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Progresso")
        }
    }

    private var grafico: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Métrica", selection: $metrica) {
                ForEach(Metrica.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Chart(recentes) { c in
                LineMark(x: .value("Dia", c.data, unit: .day), y: .value("Nota", metrica.valor(c)))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.orange)
                PointMark(x: .value("Dia", c.data, unit: .day), y: .value("Nota", metrica.valor(c)))
                    .foregroundStyle(Color.orange)
            }
            .chartYScale(domain: 1...5)
            .chartYAxis { AxisMarks(values: [1, 2, 3, 4, 5]) }
            .frame(height: 200)
            Text("Últimos 30 dias").font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var padroes: some View {
        let lista = AnalisePadroes.calcular(checkIns)
        if lista.isEmpty {
            Text("Ainda sem padrões claros. Eles aparecem quando houver pelo menos 3 dias de cada lado da comparação.")
                .foregroundStyle(.secondary)
        } else {
            ForEach(lista, id: \.self) { p in
                Cartao { Text(p) }
            }
            Text("Correlação no seu próprio dado, não prova de causa.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func numero(_ valor: Int, _ rotulo: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(valor)").font(.title.bold()).fontDesign(.serif)
            Text(rotulo).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
