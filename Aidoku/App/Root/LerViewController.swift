//
//  LerViewController.swift
//  Aidoku
//
//  Aba "Ler": junta a biblioteca de mangás do Aidoku (com busca, fontes e
//  histórico) e a aba Livros do Foco, com um controle segmentado Mangás | Livros.
//

import SwiftUI
import UIKit

class LerViewController: UIViewController {
    let mangasNavigationController: NavigationController
    let searchController = SearchViewController()
    private lazy var browseController = BrowseViewController()
    private lazy var historyController: UIViewController = {
        let path = NavigationCoordinator(rootViewController: nil)
        let hosting = UIHostingController(rootView: HistoryView().environmentObject(path))
        path.rootViewController = hosting
        return hosting
    }()
    private lazy var livrosController: UIViewController = UIHostingController(rootView: LivrosView().ambienteFoco())

    private let cabecalho = UIView()
    private let seletor = UISegmentedControl(items: ["Mangás", "Livros"])
    private let botoes = UIStackView()
    private let conteudo = UIView()
    private weak var atual: UIViewController?
    private var botaoFontes: UIButton?

    init() {
        mangasNavigationController = NavigationController(rootViewController: LibraryViewController())
        mangasNavigationController.navigationBar.prefersLargeTitles = true
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground

        seletor.selectedSegmentIndex = Roteador.shared.segmentoLer.rawValue
        seletor.addAction(UIAction { [weak self] _ in
            guard let self, let segmento = SegmentoLer(rawValue: self.seletor.selectedSegmentIndex) else { return }
            Roteador.shared.segmentoLer = segmento
            self.mostrar(segmento)
        }, for: .valueChanged)
        seletor.translatesAutoresizingMaskIntoConstraints = false

        botoes.axis = .horizontal
        botoes.spacing = 4
        botoes.translatesAutoresizingMaskIntoConstraints = false
        botoes.addArrangedSubview(criarBotao("magnifyingglass", rotulo: "Buscar mangá") { [weak self] in
            guard let self else { return }
            self.abrir(self.searchController)
        })
        let fontes = criarBotao("globe", rotulo: "Fontes") { [weak self] in
            guard let self else { return }
            self.abrir(self.browseController)
        }
        botaoFontes = fontes
        botoes.addArrangedSubview(fontes)
        botoes.addArrangedSubview(criarBotao("clock", rotulo: "Histórico") { [weak self] in
            guard let self else { return }
            self.abrir(self.historyController)
        })

        cabecalho.translatesAutoresizingMaskIntoConstraints = false
        cabecalho.addSubview(seletor)
        cabecalho.addSubview(botoes)
        view.addSubview(cabecalho)

        conteudo.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(conteudo)

        NSLayoutConstraint.activate([
            cabecalho.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cabecalho.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cabecalho.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cabecalho.heightAnchor.constraint(equalToConstant: 44),

            seletor.leadingAnchor.constraint(equalTo: cabecalho.layoutMarginsGuide.leadingAnchor),
            seletor.centerYAnchor.constraint(equalTo: cabecalho.centerYAnchor),
            seletor.widthAnchor.constraint(equalToConstant: 200),

            botoes.trailingAnchor.constraint(equalTo: cabecalho.layoutMarginsGuide.trailingAnchor),
            botoes.centerYAnchor.constraint(equalTo: cabecalho.centerYAnchor),
            botoes.leadingAnchor.constraint(greaterThanOrEqualTo: seletor.trailingAnchor, constant: 8),

            conteudo.topAnchor.constraint(equalTo: cabecalho.bottomAnchor),
            conteudo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            conteudo.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            conteudo.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        mostrar(Roteador.shared.segmentoLer)
    }

    private func criarBotao(_ simbolo: String, rotulo: String, acao: @escaping () -> Void) -> UIButton {
        var configuracao = UIButton.Configuration.plain()
        configuracao.image = UIImage(systemName: simbolo)
        configuracao.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .body)
        let botao = UIButton(configuration: configuracao, primaryAction: UIAction { _ in acao() })
        botao.accessibilityLabel = rotulo
        botao.showsLargeContentViewer = true
        botao.largeContentTitle = rotulo
        return botao
    }

    func mostrar(_ segmento: SegmentoLer) {
        loadViewIfNeeded()
        if seletor.selectedSegmentIndex != segmento.rawValue {
            seletor.selectedSegmentIndex = segmento.rawValue
        }
        botoes.isHidden = segmento != .mangas

        let novo: UIViewController = segmento == .mangas ? mangasNavigationController : livrosController
        guard atual !== novo else { return }
        if let atual {
            atual.willMove(toParent: nil)
            atual.view.removeFromSuperview()
            atual.removeFromParent()
        }
        addChild(novo)
        novo.view.frame = conteudo.bounds
        novo.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        conteudo.addSubview(novo.view)
        novo.didMove(toParent: self)
        atual = novo
    }

    /// Mostra a parte de mangás e empilha uma tela (busca, fontes, histórico) sobre a biblioteca.
    func abrir(_ controller: UIViewController, animated: Bool = true) {
        Roteador.shared.segmentoLer = .mangas
        mostrar(.mangas)
        mangasNavigationController.popToRootViewController(animated: false)
        mangasNavigationController.pushViewController(controller, animated: animated)
    }

    func search(for query: String) {
        abrir(searchController, animated: false)
        searchController.search(for: query)
    }

    /// Quantidade de fontes com atualização (antes era o selo da aba Navegar).
    func definirAtualizacoesFontes(_ quantidade: Int) {
        loadViewIfNeeded()
        botaoFontes?.accessibilityValue = quantidade > 0 ? "\(quantidade) atualizações" : nil
    }
}
