//
//  TabBarController+Foco.swift
//  Aidoku
//
//  Liga o Roteador do Foco (aba atual, pausa, respiração, ajustes) à barra de abas.
//

import SwiftUI
import UIKit

/// Hosting controller que avisa quando foi fechado (para zerar o pedido no Roteador).
final class ModalFocoController: UIHostingController<AnyView> {
    var aoFechar: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            aoFechar?()
            aoFechar = nil
        }
    }
}

/// Navegação modal dos ajustes do Aidoku, aberta pela aba Eu.
final class AjustesNavigationController: NavigationController {
    var aoFechar: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            aoFechar?()
            aoFechar = nil
        }
    }
}

extension TabBarController {
    func selecionar(_ aba: Aba) {
        guard let tab = abas[aba], selectedTab !== tab else { return }
        selectedTab = tab
    }

    /// Mostra a biblioteca de mangás e devolve a navegação dela (links do tipo aidoku://).
    func mostrarMangas() -> UINavigationController {
        Roteador.shared.segmentoLer = .mangas
        Roteador.shared.aba = .ler
        selecionar(.ler)
        lerController.mostrar(.mangas)
        return lerController.mangasNavigationController
    }

    /// Navegação visível agora, sem trocar de aba.
    var navegacaoAtual: UINavigationController? {
        if selectedViewController === lerController {
            return Roteador.shared.segmentoLer == .mangas ? lerController.mangasNavigationController : nil
        }
        return selectedViewController as? UINavigationController
    }

    func observarRoteador() {
        let roteador = Roteador.shared
        withObservationTracking {
            _ = roteador.aba
            _ = roteador.segmentoLer
            _ = roteador.mostrarPausa
            _ = roteador.mostrarRespiracao
            _ = roteador.mostrarAjustesMangas
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.aplicarRoteador()
                self?.observarRoteador()
            }
        }
    }

    private var controllerNoTopo: UIViewController {
        var topo: UIViewController = self
        while let apresentado = topo.presentedViewController, !apresentado.isBeingDismissed {
            topo = apresentado
        }
        return topo
    }

    private func aplicarRoteador() {
        let roteador = Roteador.shared
        selecionar(roteador.aba)
        lerController.mostrar(roteador.segmentoLer)

        if roteador.mostrarPausa, modalPausa == nil {
            let modal = ModalFocoController(rootView: AnyView(PausaView().ambienteFoco()))
            modal.modalPresentationStyle = .fullScreen
            modal.aoFechar = { Roteador.shared.mostrarPausa = false }
            modalPausa = modal
            controllerNoTopo.present(modal, animated: true)
        }

        if roteador.mostrarRespiracao, modalRespiracao == nil {
            let tela = NavigationStack { RespiracaoView(mostrarFechar: true) }.ambienteFoco()
            let modal = ModalFocoController(rootView: AnyView(tela))
            modal.aoFechar = { Roteador.shared.mostrarRespiracao = false }
            modalRespiracao = modal
            controllerNoTopo.present(modal, animated: true)
        }

        if roteador.mostrarAjustesMangas, modalAjustes == nil {
            let path = NavigationCoordinator(rootViewController: nil)
            let hosting = UIHostingController(rootView: SettingsView().environmentObject(path))
            let navegacao = AjustesNavigationController(rootViewController: hosting)
            navegacao.navigationBar.prefersLargeTitles = true
            path.rootViewController = navegacao
            hosting.navigationItem.leftBarButtonItem = UIBarButtonItem(
                systemItem: .close,
                primaryAction: UIAction { [weak navegacao] _ in navegacao?.dismiss(animated: true) }
            )
            navegacao.aoFechar = { Roteador.shared.mostrarAjustesMangas = false }
            modalAjustes = navegacao
            controllerNoTopo.present(navegacao, animated: true)
        }
    }
}
