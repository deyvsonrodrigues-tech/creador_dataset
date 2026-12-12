# 🌿 Coletor de Plantas

App Android simples e leve, feito em Flutter, para **coletar fotos de plantas em campo** e montar na hora um **dataset organizado para visão computacional** — separado por indivíduo e por órgão, sem precisar arrumar a galeria depois.

Feito para o projeto PIBITI de identificação de plantas do Cerrado (IF Goiano – Campus Urutaí), mas serve para qualquer coleta de imagens botânicas.

- Sem login, sem servidor, sem internet. Tudo fica no celular.
- Interface em português, botões grandes para usar com uma mão.
- Fotos com ~1–2 MB (≈5,6 MP), boas para treinar modelos (YOLO, ViT, CNNs…).
- Metadados com nomes do **Darwin Core** (organismID, scientificName, eventDate, decimalLatitude…).

---

## Sumário

- [Funcionalidades](#funcionalidades)
- [Como os arquivos ficam no celular](#como-os-arquivos-ficam-no-celular)
- [Instalar o APK pronto](#instalar-o-apk-pronto-sem-instalar-flutter)
- [Rodar e compilar no seu PC](#rodar-e-compilar-no-seu-pc)
- [Como testar no celular](#como-testar-no-celular)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Dependências](#dependências)
- [Configurações](#configurações)
- [Documentação detalhada](#documentação-detalhada)
- [Limitações conhecidas](#limitações-conhecidas)

---

## Funcionalidades

| # | O que faz |
|---|-----------|
| 1 | **Tela inicial** com a lista de indivíduos (código, apelido, espécie, nº de fotos, data) e um botão grande **“Novo indivíduo”**. |
| 2 | **Novo indivíduo**: código sequencial automático (`IND_001`, `IND_002`…), apelido e espécie opcionais, data/hora e **GPS** (latitude, longitude e precisão). O GPS fica ligado enquanto a tela está aberta e guarda a **melhor leitura**. Se falhar, salva mesmo assim com a localização em branco. |
| 3 | **Câmera do indivíduo**: preview grande e uma fileira de botões **Folha · Casca · Flor · Fruto · Planta inteira**. Cada botão tira a foto na hora, salva com o órgão certo, vibra e mostra “✓ salvo”. Contador de fotos por órgão em cada botão. Toque no preview para focar; botão de flash. |
| 4 | **Continuar depois**: pela lista, toque no ícone de câmera de um indivíduo (ou abra os detalhes › “Continuar fotografando”). |
| 5 | **Organização em disco**: pasta `Pictures/dataset_plantas` › uma pasta por indivíduo › arquivos `IND_001_folha_001.jpg`. Acessível ao ligar o celular no PC. Na galeria, as fotos ficam em álbuns próprios (um por indivíduo), separadas das fotos da câmera. |
| 6 | **Exportar CSV** (ícone ⬇ na barra): gera `dataset_plantas.csv` na pasta raiz, uma linha por foto, e permite **compartilhar** (WhatsApp, Drive, e-mail…). |
| 7 | **Editar** apelido e espécie depois, **atualizar o GPS** e **apagar uma foto errada** (com confirmação). |
| 8 | **Excluir um indivíduo inteiro**: deslize o item da lista para a esquerda, segure o dedo nele ou use a lixeira na tela do indivíduo. Apaga as fotos (também da galeria e do PC), o JSON e a pasta. O código excluído **não é reaproveitado**: se o último era `IND_005`, o próximo é `IND_006`. |

## Como os arquivos ficam no celular

```
Armazenamento interno/
└── Pictures/
    └── dataset_plantas/
        ├── dataset_plantas.csv            ← gerado pelo botão "Exportar CSV"
        ├── controle.json                  ← último código usado (não mexa)
        ├── IND_001/
        │   ├── IND_001.json               ← dados do indivíduo + lista de fotos
        │   ├── IND_001_folha_001.jpg
        │   ├── IND_001_folha_002.jpg
        │   ├── IND_001_casca_001.jpg
        │   └── IND_001_planta_inteira_001.jpg
        └── IND_002/
            └── ...
```

Exemplo de CSV:

```csv
arquivo,organismID,organismName,scientificName,subjectPart,eventDate,decimalLatitude,decimalLongitude,coordinateUncertaintyInMeters
IND_001/IND_001_folha_001.jpg,IND_001,pequi perto do lago,Caryocar brasiliense,folha,2026-12-10T08:31:12-03:00,-17.4812345,-48.2101234,4.0
```

Detalhes de cada coluna, o formato do JSON e um exemplo de como carregar no Pandas estão em **[docs/DATASET.md](docs/DATASET.md)**.

> As fotos **não são apagadas** se você desinstalar o app. Ao reinstalar, a lista é reconstruída a partir das pastas.

---

## Instalar o APK pronto (sem instalar Flutter)

Este repositório tem um GitHub Actions (`.github/workflows/apk.yml`) que compila o APK sozinho:

1. Vá em **Releases** (lado direito da página do repositório) e baixe `coletor-plantas.apk` da versão mais recente.
   – ou – vá em **Actions › Gerar APK › (última execução) › Artifacts › coletor-plantas-apk**.
2. Passe o APK para o celular (cabo, Drive, WhatsApp) e abra.
3. O Android vai pedir para **permitir instalar apps desta fonte** — permita.

Para publicar uma nova versão em Releases: `git tag v1.0.1 && git push --tags`.

---

## Rodar e compilar no seu PC

### Pré-requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) (canal **stable**) — confira com `flutter doctor`.
- Android SDK (vem com o Android Studio) e um celular Android 7.0+ com **Depuração USB** ligada.

### Passo a passo

```bash
git clone https://github.com/deyvsonrodrigues-tech/coletor-plantas.git
cd coletor-plantas

# 1) Gera os arquivos padrão do Android (Gradle, ícones, temas).
#    Só precisa rodar uma vez. No Windows: preparar_android.bat
./preparar_android.sh

# 2) Roda no celular conectado (modo debug, com hot reload)
flutter run

# 3) Gera o APK de instalação
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

> **Por que o script?** O repositório guarda só o que é específico deste app (código Dart, `AndroidManifest.xml` com as permissões e `MainActivity.kt` com o canal nativo). O resto da pasta `android/` é o padrão do Flutter e é gerado pelo `flutter create`, que **não sobrescreve** os arquivos que já existem. Assim o projeto funciona com qualquer versão estável do Flutter.

APK menor (um por arquitetura): `flutter build apk --release --split-per-abi` → use o `app-arm64-v8a-release.apk` na maioria dos celulares atuais.

Testes automáticos: `flutter test`.

---

## Como testar no celular

Roteiro rápido (o completo, com checklist, está em **[docs/TESTE_NO_CELULAR.md](docs/TESTE_NO_CELULAR.md)**):

1. **Permissões**: abra o app › permita Câmera › em Arquivos, o Android abre “Acesso a todos os arquivos”: ligue a chave e volte › permita Localização › **Continuar**.
2. **Novo indivíduo**: toque em *Novo indivíduo*, digite um apelido, espere o GPS mostrar a precisão (ideal ≤ 10 m, em céu aberto) e toque em *Criar e fotografar*.
3. **Fotos**: toque em *Folha* 2 vezes e em *Casca* 1 vez. Deve vibrar, aparecer “✓ salvo” e os contadores irem para 2 e 1.
4. **Voltar e continuar**: volte para a lista, toque no ícone 📷 do indivíduo e tire mais uma foto de *Flor*.
5. **Editar / apagar**: toque no cartão do indivíduo › *Editar* (mude a espécie) › toque numa miniatura › *Apagar* › confirme.
6. **Excluir indivíduo**: na lista, deslize um indivíduo de teste para a esquerda › *Excluir*. Ele some da lista e aparece “Indivíduo excluído”.
7. **Exportar**: na lista, toque em ⬇ › *Compartilhar* e mande o CSV para você mesmo.
8. **No PC**: ligue o cabo USB, escolha **Transferência de arquivos** na notificação do Android e abra *Armazenamento interno › Pictures › dataset_plantas*.

---

## Estrutura do projeto

```
coletor-plantas/
├── lib/
│   ├── main.dart                    # Entrada do app, tema e escolha da 1ª tela
│   ├── config.dart                  # Pasta raiz, resolução, qualidade JPEG, cabeçalho do CSV
│   ├── modelos.dart                 # Orgao, Foto, Individuo (+ JSON Darwin Core)
│   ├── util.dart                    # Funções puras: nomes, datas ISO, CSV, leitura de JPEG
│   ├── servicos/
│   │   ├── repositorio.dart         # Lê/grava pastas, JSON, fotos comprimidas e CSV
│   │   ├── permissoes.dart          # Câmera, localização e armazenamento
│   │   └── sistema.dart             # Ponte com o código nativo (MainActivity.kt)
│   ├── widgets/
│   │   └── painel_gps.dart          # Cartão de GPS com a melhor leitura
│   └── telas/
│       ├── tela_permissoes.dart     # Explica e pede as permissões
│       ├── tela_lista.dart          # Lista de indivíduos + Exportar CSV
│       ├── tela_novo_individuo.dart # Código, apelido, espécie, GPS
│       ├── tela_camera.dart         # Preview + botões por órgão
│       └── tela_individuo.dart      # Detalhes, editar, GPS, fotos, apagar
├── android/app/src/main/
│   ├── AndroidManifest.xml          # Permissões
│   └── kotlin/br/edu/ifgoiano/coletor_plantas/MainActivity.kt
├── test/                            # Testes (flutter test)
├── docs/                            # Documentação detalhada
├── .github/workflows/apk.yml        # CI: compila o APK no GitHub
├── preparar_android.sh / .bat       # Gera o restante da pasta android/
└── pubspec.yaml
```

Arquitetura, fluxo entre telas e decisões técnicas: **[docs/ARQUITETURA.md](docs/ARQUITETURA.md)**.

## Dependências

| Pacote | Para quê |
|---|---|
| [`camera`](https://pub.dev/packages/camera) | Preview e captura das fotos |
| [`geolocator`](https://pub.dev/packages/geolocator) | Latitude, longitude e precisão do GPS |
| [`permission_handler`](https://pub.dev/packages/permission_handler) | Pedir câmera, localização e armazenamento com explicação |
| [`flutter_image_compress`](https://pub.dev/packages/flutter_image_compress) | Redimensionar/comprimir a foto de forma nativa (rápido, sem travar a tela) |
| [`share_plus`](https://pub.dev/packages/share_plus) | Compartilhar o CSV |

Metadados em **JSON** (um arquivo por indivíduo, sem banco de dados). O `path_provider` não foi necessário: a pasta raiz vem de um canal nativo de 3 funções em `MainActivity.kt`.

## Configurações

Tudo em [`lib/config.dart`](lib/config.dart):

| Constante | Padrão | O que muda |
|---|---|---|
| `pastaRaiz` | `dataset_plantas` | Nome da pasta do dataset dentro de `Pictures` |
| `nomeCsv` | `dataset_plantas.csv` | Nome do CSV exportado |
| `resolucaoCamera` | `ResolutionPreset.max` | Resolução de captura (antes de reduzir) |
| `ladoMenorPx` | `2048` | Lado menor da foto final (2048 → ~2048×2731) |
| `qualidadeJpeg` | `85` | Qualidade JPEG (tamanho × qualidade) |
| `cabecalhoDarwinCore` | `true` | `true`: cabeçalho Darwin Core; `false`: `codigo_individuo, data_hora…` |

## Documentação detalhada

- [docs/DATASET.md](docs/DATASET.md) — formato das pastas, JSON, CSV, Darwin Core, como carregar no Pandas/YOLO.
- [docs/ARQUITETURA.md](docs/ARQUITETURA.md) — telas, fluxo, armazenamento, permissões e decisões.
- [docs/TESTE_NO_CELULAR.md](docs/TESTE_NO_CELULAR.md) — roteiro de testes e solução de problemas.

## Limitações conhecidas

- **Só Android.** Não há versão iOS.
- A permissão “Acesso a todos os arquivos” é aceita para uso próprio/pesquisa, mas a **Google Play** restringe apps que a usam. Para publicar na loja, seria preciso trocar para pastas de mídia (`Pictures/`) via MediaStore.
- A localização é do **indivíduo** (registrada ao criar ou ao tocar em *Atualizar GPS*), não de cada foto.
- As fotos são salvas **sem EXIF** (a rotação já é aplicada nos pixels); data, órgão e GPS ficam no JSON/CSV.
