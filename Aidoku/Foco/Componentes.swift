import SwiftUI
import UIKit

enum Aparencia {
    static func configurar() {
        let grande = UIFont.systemFont(ofSize: 34, weight: .bold)
        let pequena = UIFont.systemFont(ofSize: 17, weight: .semibold)
        guard let dg = grande.fontDescriptor.withDesign(.serif),
              let dp = pequena.fontDescriptor.withDesign(.serif) else { return }
        let barra = UINavigationBar.appearance()
        barra.largeTitleTextAttributes = [.font: UIFont(descriptor: dg, size: 34)]
        barra.titleTextAttributes = [.font: UIFont(descriptor: dp, size: 17)]
    }
}

struct Cartao<Conteudo: View>: View {
    @ViewBuilder var conteudo: Conteudo

    var body: some View {
        conteudo
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct TituloSecao: View {
    let texto: String
    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto)
            .font(.title2.bold())
            .fontDesign(.serif)
    }
}

struct SeloEvidencia: View {
    let intervencao: Intervencao

    var body: some View {
        HStack(spacing: 4) {
            Text("Evidência \(intervencao.rotuloEvidencia)")
            if !intervencao.verificado { Text("· a conferir") }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(.tertiarySystemFill), in: Capsule())
    }
}

struct Linha: View {
    let titulo: String
    let subtitulo: String
    let icone: String

    init(_ titulo: String, _ subtitulo: String, _ icone: String) {
        self.titulo = titulo
        self.subtitulo = subtitulo
        self.icone = icone
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icone)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.orange.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(titulo)
                Text(subtitulo).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct BotaoGrande: View {
    let titulo: String
    let icone: String
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            Label(titulo, systemImage: icone)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
    }
}

struct Bloco: View {
    let titulo: String
    let subtitulo: String
    let icone: String
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icone).font(.title2).foregroundStyle(.orange)
                Spacer(minLength: 12)
                Text(titulo).font(.headline)
                Text(subtitulo).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct Mini: View {
    let rotulo: String
    let valor: Int

    var body: some View {
        VStack(spacing: 2) {
            Text("\(valor)").font(.title2.bold()).fontDesign(.serif)
            Text(rotulo).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct CapaView: View {
    let capaID: Int?
    let titulo: String
    var tamanho = "M"

    var body: some View {
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                if let url = OpenLibrary.capa(capaID, tamanho: tamanho) {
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

struct CapaGenerica: View {
    let titulo: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.orange.opacity(0.8), Color.brown.opacity(0.9)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(titulo)
                .font(.system(.caption, design: .serif).weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .padding(8)
        }
    }
}

struct TermoDicionario: Identifiable {
    let id = UUID()
    let termo: String
}

struct DicionarioView: UIViewControllerRepresentable {
    let termo: String

    func makeUIViewController(context: Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term: termo)
    }

    func updateUIViewController(_ controller: UIReferenceLibraryViewController, context: Context) {}
}
