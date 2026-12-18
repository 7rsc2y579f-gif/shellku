//
//  ReaderViewController+Balao.swift
//  Aidoku
//
//  Botão "Ler balão": o usuário toca num balão, o Vision lê o texto em francês
//  da região e abre a folha do Foco (Wiktionary, Tatoeba, tradução, flashcard).
//

import SwiftUI
import UIKit
import Vision

enum LeitorDeBalao {
    /// Lê o texto (fr-FR) da imagem e devolve o bloco de linhas mais perto do toque.
    /// `toque` está em pixels da imagem, com origem no canto superior esquerdo.
    static func reconhecer(_ imagem: CGImage, toque: CGPoint) async -> String? {
        await withCheckedContinuation { continuacao in
            DispatchQueue.global(qos: .userInitiated).async {
                let pedido = VNRecognizeTextRequest()
                pedido.recognitionLevel = .accurate
                pedido.recognitionLanguages = ["fr-FR"]
                pedido.usesLanguageCorrection = true
                let handler = VNImageRequestHandler(cgImage: imagem, options: [:])
                do {
                    try handler.perform([pedido])
                } catch {
                    continuacao.resume(returning: nil)
                    return
                }
                let largura = imagem.width
                let altura = imagem.height
                let linhas: [(texto: String, area: CGRect)] = (pedido.results ?? []).compactMap { observacao in
                    guard let texto = observacao.topCandidates(1).first?.string else { return nil }
                    var area = VNImageRectForNormalizedRect(observacao.boundingBox, largura, altura)
                    area.origin.y = CGFloat(altura) - area.maxY
                    return (texto, area)
                }
                continuacao.resume(returning: agrupar(linhas, toque: toque))
            }
        }
    }

    /// Junta a linha tocada (ou a mais próxima) com as linhas vizinhas do mesmo balão.
    static func agrupar(_ linhas: [(texto: String, area: CGRect)], toque: CGPoint) -> String? {
        guard !linhas.isEmpty else { return nil }
        func distancia(_ r: CGRect) -> CGFloat {
            let esquerda: CGFloat = r.minX - toque.x
            let direita: CGFloat = toque.x - r.maxX
            let acima: CGFloat = r.minY - toque.y
            let abaixo: CGFloat = toque.y - r.maxY
            let dx: CGFloat = Swift.max(Swift.max(esquerda, direita), 0)
            let dy: CGFloat = Swift.max(Swift.max(acima, abaixo), 0)
            return (dx * dx + dy * dy).squareRoot()
        }
        guard let inicio = linhas.indices.min(by: { distancia(linhas[$0].area) < distancia(linhas[$1].area) }) else {
            return nil
        }
        let alturaLinha = linhas[inicio].area.height
        // toque longe de qualquer texto
        if distancia(linhas[inicio].area) > alturaLinha * 4 { return nil }

        var grupo: Set<Int> = [inicio]
        var area = linhas[inicio].area
        var mudou = true
        while mudou {
            mudou = false
            let vizinhanca = area.insetBy(dx: -alturaLinha * 1.2, dy: -alturaLinha * 0.9)
            for i in linhas.indices where !grupo.contains(i) && vizinhanca.intersects(linhas[i].area) {
                grupo.insert(i)
                area = area.union(linhas[i].area)
                mudou = true
            }
        }
        let meiaLinha: CGFloat = alturaLinha / 2
        let selecionadas: [(texto: String, area: CGRect)] = grupo.map { linhas[$0] }
        let ordenadas = selecionadas.sorted { (a: (texto: String, area: CGRect), b: (texto: String, area: CGRect)) -> Bool in
            let diferenca: CGFloat = abs(a.area.minY - b.area.minY)
            if diferenca > meiaLinha {
                return a.area.minY < b.area.minY
            }
            return a.area.minX < b.area.minX
        }
        var texto = ""
        for linha in ordenadas {
            let parte = linha.texto.trimmingCharacters(in: .whitespaces)
            if texto.hasSuffix("-") {
                texto.removeLast()
                texto += parte
            } else {
                texto += texto.isEmpty ? parte : " " + parte
            }
        }
        return texto.isEmpty ? nil : texto
    }
}

extension ReaderViewController {
    /// Identifica o capítulo atual para o Foco ("fonte|mangá|capítulo").
    var chaveCapituloFoco: String {
        "\(manga.sourceKey)|\(manga.key)|\(chapter.key)"
    }

    func criarBotaoBalao() -> UIBarButtonItem {
        let botao = UIBarButtonItem(
            image: UIImage(systemName: "text.bubble"),
            primaryAction: UIAction { [weak self] _ in
                self?.ativarModoBalao()
            }
        )
        botao.accessibilityLabel = "Ler balão"
        return botao
    }

    func ativarModoBalao() {
        balaoAtivo = true
        hideBars()

        dicaBalao?.removeFromSuperview()
        let fundo = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        fundo.layer.cornerRadius = 20
        fundo.clipsToBounds = true
        fundo.translatesAutoresizingMaskIntoConstraints = false
        fundo.isUserInteractionEnabled = false
        let rotulo = UILabel()
        rotulo.text = "Toque num balão para ler"
        rotulo.font = .preferredFont(forTextStyle: .subheadline)
        rotulo.translatesAutoresizingMaskIntoConstraints = false
        fundo.contentView.addSubview(rotulo)
        view.addSubview(fundo)
        NSLayoutConstraint.activate([
            rotulo.leadingAnchor.constraint(equalTo: fundo.contentView.leadingAnchor, constant: 16),
            rotulo.trailingAnchor.constraint(equalTo: fundo.contentView.trailingAnchor, constant: -16),
            rotulo.topAnchor.constraint(equalTo: fundo.contentView.topAnchor, constant: 10),
            rotulo.bottomAnchor.constraint(equalTo: fundo.contentView.bottomAnchor, constant: -10),
            fundo.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            fundo.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12)
        ])
        dicaBalao = fundo
        UIAccessibility.post(notification: .announcement, argument: rotulo.text)
    }

    private func encerrarModoBalao() {
        balaoAtivo = false
        dicaBalao?.removeFromSuperview()
        dicaBalao = nil
    }

    /// Chamado pelo toque na página enquanto o modo "Ler balão" está ativo.
    func lerBalao(em ponto: CGPoint) {
        encerrarModoBalao()

        // recorte em volta do toque, do que está na tela agora
        let raio = CGSize(width: 220, height: 240)
        let recorte = CGRect(
            x: ponto.x - raio.width,
            y: ponto.y - raio.height,
            width: raio.width * 2,
            height: raio.height * 2
        ).intersection(view.bounds)
        guard !recorte.isNull, recorte.width > 10, recorte.height > 10 else { return }
        guard let alvo = view else { return }
        let imagem = UIGraphicsImageRenderer(bounds: recorte).image { _ in
            alvo.drawHierarchy(in: alvo.bounds, afterScreenUpdates: true)
        }
        guard let cgImage = imagem.cgImage else { return }
        let escala = CGFloat(cgImage.width) / recorte.width
        let toque = CGPoint(x: (ponto.x - recorte.minX) * escala, y: (ponto.y - recorte.minY) * escala)

        let indicador = UIActivityIndicatorView(style: .large)
        indicador.center = ponto
        indicador.startAnimating()
        view.addSubview(indicador)

        let origem = chaveCapituloFoco
        Task { @MainActor [weak self] in
            let texto = await LeitorDeBalao.reconhecer(cgImage, toque: toque)
            indicador.removeFromSuperview()
            guard let self else { return }
            guard let texto else {
                let alerta = UIAlertController(
                    title: "Nenhum texto aqui",
                    message: "Toque bem em cima das letras do balão.",
                    preferredStyle: .alert
                )
                alerta.addAction(UIAlertAction(title: "Tentar de novo", style: .default) { [weak self] _ in
                    self?.ativarModoBalao()
                })
                alerta.addAction(UIAlertAction(title: NSLocalizedString("CANCEL"), style: .cancel))
                self.present(alerta, animated: true)
                return
            }
            let folha = UIHostingController(rootView: BalaoView(texto: texto, origem: origem).ambienteFoco())
            if let sheet = folha.sheetPresentationController {
                sheet.detents = [.medium(), .large()]
                sheet.prefersGrabberVisible = true
            }
            self.present(folha, animated: true)
        }
    }
}
