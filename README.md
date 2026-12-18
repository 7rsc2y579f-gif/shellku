# Aidoku

A free and open source manga reading application for iOS, iPadOS, and macOS.

> **Este fork (shellku)** junta o Aidoku com o Foco, um app de bem-estar e de
> francês com repetição espaçada. O app tem cinco abas: Hoje, Ler (Mangás |
> Livros), Francês, Eu e Progresso. O leitor de mangá ganhou o botão "Ler balão"
> (OCR em francês, Wiktionary, Tatoeba e criação de flashcards) e os capítulos em
> francês contam na aba Progresso. O código do Foco fica em `Aidoku/Foco`.
>
> O IPA sem assinatura é gerado a cada push na `main` e publicado na release
> [`nightly`](https://github.com/7rsc2y579f-gif/shellku/releases/tag/nightly)
> ([download direto](https://github.com/7rsc2y579f-gif/shellku/releases/download/nightly/Foco-Aidoku.ipa)).
> Instale com Sideloadly ou AltStore. Requer iOS 18 ou mais novo.
>
> Baseado no [Aidoku](https://github.com/Aidoku/Aidoku); continua sob a licença
> GNU GPL v3 (veja `LICENSE`).

<p>
	<img src="https://raw.githubusercontent.com/Aidoku/Website/refs/heads/main/static/images/library-noframe.png" width="25%" alt="Library">
	<img src="https://raw.githubusercontent.com/Aidoku/Website/refs/heads/main/static/images/source-noframe.png" width="25%" alt="Source">
	<img src="https://raw.githubusercontent.com/Aidoku/Website/refs/heads/main/static/images/reader-noframe.png" width="25%" alt="Reader">
</p>

## Features

- No ads
- Local file reading (CBZ)
- Built-in reading service providers (Komga, Kavita, Suwayomi)
- WASM external source system
- Downloads
- Tracker integration (AniList, MyAnimeList, etc.)
- OCR dictionary lookup

## Installation

For detailed installation instructions, check out [the website](https://aidoku.app).

### TestFlight

To join the TestFlight, you will need to join the [Aidoku Discord](https://discord.gg/kh2PYT8V8d).

### AltStore

We have an AltStore repo that contains the latest releases ipa. You can copy the [direct source URL](https://raw.githubusercontent.com/Aidoku/Aidoku/altstore/apps.json) and paste it into AltStore. Note that AltStore PAL is not supported.

### Manual Installation

The latest ipa file will always be available from the [releases page](https://github.com/Aidoku/Aidoku/releases). Nightly ipas are also built on each commit, but it's not recommended to use these since they may have in-progress changes that could cause issues when updating later.

## Contributing

Aidoku is still in a beta phase, and there are a lot of planned features and fixes. If you're interested in contributing, I'd first recommend checking with me on [Discord](https://discord.gg/kh2PYT8V8d) in the app development channel.

This repo (excluding translations) is licensed under [GPLv3](https://github.com/Aidoku/Aidoku/blob/main/LICENSE), but contributors must also sign the project [CLA](https://gist.github.com/Skittyblock/893952ff23f0df0e5cd02abbaddc2be9). Essentially, this just gives me (Skittyblock) the ability to distribute Aidoku via TestFlight/the App Store, but others must obtain an exception from me in order to do the same. Otherwise, GPLv3 applies and this code can be used freely as long as the modified source code is made available.

### Translations

Interested in translating Aidoku? We use [Weblate](https://hosted.weblate.org/engage/aidoku/) to crowdsource translations, so anyone can create an account and contribute!

Translations are licensed separately from the app code, under [Apache 2.0](https://spdx.org/licenses/Apache-2.0.html).
