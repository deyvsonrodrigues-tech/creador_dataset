# Arquitetura

O app tem **5 telas**, **3 serviços** e um modelo de dados simples. Não há gerenciador de estado: o repositório é um singleton com a lista de indivíduos em memória, e cada tela chama `setState` ao voltar de outra.

## Fluxo entre telas

```mermaid
flowchart TD
    A[main.dart] -->|permissões OK| L[TelaLista]
    A -->|falta permissão| P[TelaPermissoes]
    P -->|Continuar| L
    L -->|Novo indivíduo| N[TelaNovoIndividuo]
    N -->|Criar e fotografar| C[TelaCamera]
    L -->|ícone 📷| C
    L -->|toque no cartão| I[TelaIndividuo]
    I -->|Continuar fotografando| C
    L -->|⬇ Exportar| CSV[(dataset_plantas.csv)]
```

## Camadas

```mermaid
flowchart LR
    subgraph Telas
      T1[tela_lista] --- T2[tela_novo_individuo] --- T3[tela_camera] --- T4[tela_individuo] --- T5[tela_permissoes]
    end
    subgraph Serviços
      R[Repositorio] --> S[Sistema]
      PE[Permissoes] --> S
    end
    Telas --> R
    Telas --> PE
    S -->|MethodChannel| K[MainActivity.kt]
    R --> D[(dataset_plantas/ no armazenamento interno)]
```

| Arquivo | Responsabilidade |
|---|---|
| `modelos.dart` | `Orgao` (enum com slug, rótulo e ícone), `Foto`, `Individuo`, conversão JSON com nomes Darwin Core. |
| `servicos/repositorio.dart` | Única classe que toca no disco: cria pastas, grava JSON de forma atômica, comprime e salva fotos, apaga fotos, sincroniza com o disco e exporta o CSV. |
| `servicos/permissoes.dart` | Decide qual permissão de armazenamento pedir conforme a versão do Android. |
| `servicos/sistema.dart` + `MainActivity.kt` | Canal nativo mínimo: versão do Android, raiz do armazenamento e *media scan*. |
| `widgets/painel_gps.dart` | Liga o GPS em fluxo contínuo e guarda a leitura de menor erro. Reusado em "Novo indivíduo" e "Atualizar GPS". |
| `util.dart` | Funções puras e testadas: códigos, nomes de arquivo, datas ISO com fuso, CSV, leitura do tamanho do JPEG. |

## Decisões técnicas

**Onde salvar.** As fotos vão para `/storage/emulated/0/dataset_plantas`, visível no PC via USB (MTP). No Android 11+ isso exige a permissão *Acesso a todos os arquivos* (`MANAGE_EXTERNAL_STORAGE`); no Android 10 ou anterior, a permissão clássica de armazenamento (`requestLegacyExternalStorage` no manifesto). Alternativas descartadas:
- *Pasta privada do app* (`Android/data/...`): é apagada ao desinstalar — risco de perder a coleta — e fica escondida em vários celulares.
- *MediaStore em `Pictures/`*: não permite gravar o JSON junto das fotos nem ler de novo depois de reinstalar.

**Media scan.** Depois de criar ou apagar um arquivo, o app chama `MediaScannerConnection.scanFile`. Sem isso, em alguns celulares o arquivo só aparece no PC depois de reiniciar.

**JSON por indivíduo, não banco de dados.** Cada pasta `IND_xxx` é autossuficiente: dá para copiar, mover ou apagar uma pasta inteira pelo PC. O JSON é gravado num `.tmp` e renomeado, para não corromper se a bateria acabar no meio. Ao abrir, o app relê as pastas e sincroniza com os arquivos existentes.

**Câmera e compressão.** A captura usa `ResolutionPreset.max` (sensor inteiro, 4:3) e o `flutter_image_compress` reduz de forma nativa para lado menor de 2048 px, qualidade 85 (~1–2 MB). Antes de decodificar, o app lê a largura/altura no cabeçalho do JPEG; em sensores enormes (50 MP+) decodifica já reduzido (`inSampleSize`) para não faltar memória. A rotação do EXIF é aplicada nos pixels.

**Preview sem corte.** O preview ocupa a largura toda na proporção real da foto, então o que aparece na tela é exatamente o que será salvo (importante para garantir que a folha preenche o quadro). Os botões ficam na faixa preta abaixo.

**GPS.** Em vez de uma leitura única, o app escuta o GPS continuamente enquanto a tela está aberta e guarda a de menor erro (`accuracy`). Em campo, a precisão costuma melhorar nos primeiros 10–30 segundos.

**Uma foto por vez.** Os botões ficam desativados enquanto a foto é tirada e salva (~1 s). Isso evita fotos duplicadas por toque duplo e garante a numeração sequencial.

## Pasta `android/`

Só dois arquivos vão no repositório:

- `AndroidManifest.xml` — permissões de câmera, localização e armazenamento.
- `MainActivity.kt` — o canal nativo.

O restante (Gradle, ícones, temas) é gerado por `preparar_android.sh`, que roda `flutter create` sem sobrescrever esses dois. Isso evita incompatibilidade de versões do Gradle/AGP entre o Flutter de quem clona e o Flutter usado para escrever o projeto. O mesmo script roda no GitHub Actions.

## Ideias para próximas versões

- GPS por foto (além do GPS do indivíduo).
- Campo de observações livres (`occurrenceRemarks`).
- Exportar um `.zip` com fotos + CSV direto pelo compartilhamento.
- Lista de espécies do Cerrado para autocompletar o campo espécie.
