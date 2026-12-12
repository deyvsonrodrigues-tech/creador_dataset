# Formato do dataset

## Pastas e nomes de arquivo

Fica em `Armazenamento interno/Pictures/dataset_plantas` (versões antigas usavam `Armazenamento interno/dataset_plantas`; o app move tudo sozinho na primeira abertura depois da atualização).

```
dataset_plantas/
├── dataset_plantas.csv
├── controle.json        ← último código usado
├── IND_001/
│   ├── IND_001.json
│   ├── IND_001_folha_001.jpg
│   └── ...
└── IND_002/
```

| Parte | Regra |
|---|---|
| Código do indivíduo | `IND_` + número sequencial com 3 dígitos (`IND_001`… `IND_999`, depois `IND_1000`). Nunca é reutilizado, nem depois de o indivíduo ser excluído (o último número usado fica em `controle.json`). |
| Nome da foto | `<código>_<órgão>_<número>.jpg`, ex.: `IND_001_planta_inteira_003.jpg`. O número é por órgão dentro do indivíduo. |
| Órgãos (`subjectPart`) | `folha`, `casca`, `flor`, `fruto`, `planta_inteira` |
| Foto | JPEG, lado menor 2048 px (~5,6 MP), qualidade 85, rotação já aplicada, sem EXIF. Tamanho típico: 1–2 MB. |

O padrão de nome permite recuperar indivíduo e órgão **só pelo nome do arquivo**, mesmo sem o CSV:

```python
import re
m = re.match(r"^(IND_\d+)_([a-z_]+)_(\d+)\.jpg$", "IND_001_planta_inteira_003.jpg")
codigo, orgao, numero = m.group(1), m.group(2), int(m.group(3))
```

## CSV (`dataset_plantas.csv`)

Gerado pelo botão **Exportar CSV**. Uma linha por foto, UTF-8, separador vírgula, decimal com ponto.

| Coluna (Darwin Core) | Coluna (português)¹ | Conteúdo | Exemplo |
|---|---|---|---|
| `arquivo` | `arquivo` | Caminho relativo à pasta `dataset_plantas` | `IND_001/IND_001_folha_001.jpg` |
| `organismID` | `codigo_individuo` | Código do indivíduo | `IND_001` |
| `organismName` | `apelido` | Apelido dado em campo | `pequi perto do lago` |
| `scientificName` | `especie` | Espécie (pode estar vazia) | `Caryocar brasiliense` |
| `subjectPart`² | `orgao` | Órgão fotografado | `folha` |
| `eventDate` | `data_hora` | Data/hora **da foto**, ISO 8601 com fuso | `2026-12-10T08:31:12-03:00` |
| `decimalLatitude` | `latitude` | Graus decimais, WGS84 (7 casas) | `-17.4812345` |
| `decimalLongitude` | `longitude` | Graus decimais, WGS84 (7 casas) | `-48.2101234` |
| `coordinateUncertaintyInMeters` | `precisao_gps` | Precisão informada pelo GPS, em metros | `4.0` |

¹ Mude `cabecalhoDarwinCore` para `false` em `lib/config.dart` para usar os nomes em português.
² `subjectPart` é do **Audubon Core** (padrão irmão do Darwin Core para mídia), que descreve a parte do organismo mostrada na imagem. O Darwin Core não tem termo próprio para isso.

Latitude, longitude e precisão são do **indivíduo** (repetidas em todas as fotos dele). Ficam vazias se o GPS não respondeu.

### Correspondência com os órgãos do Pl@ntNet

Se for comparar com a API do Pl@ntNet, os órgãos batem assim:

| App | Pl@ntNet (`organs`) |
|---|---|
| `folha` | `leaf` |
| `flor` | `flower` |
| `fruto` | `fruit` |
| `casca` | `bark` |
| `planta_inteira` | `habit` |

## JSON de cada indivíduo (`IND_001/IND_001.json`)

É a fonte de verdade do app. O CSV é sempre gerado a partir dele.

```json
{
  "organismID": "IND_001",
  "organismName": "pequi perto do lago",
  "scientificName": "Caryocar brasiliense",
  "eventDate": "2026-12-10T08:30:05-03:00",
  "decimalLatitude": -17.4812345,
  "decimalLongitude": -48.2101234,
  "coordinateUncertaintyInMeters": 4.0,
  "geodeticDatum": "WGS84",
  "fotos": [
    {
      "arquivo": "IND_001_folha_001.jpg",
      "subjectPart": "folha",
      "eventDate": "2026-12-10T08:31:12-03:00"
    }
  ]
}
```

- `eventDate` do indivíduo = quando ele foi criado; `eventDate` da foto = quando a foto foi tirada.
- Se você **apagar uma foto pelo PC**, ela some da lista na próxima vez que o app abrir (ou ao puxar a lista para baixo).
- Se o JSON for apagado/corrompido, o app recria um a partir dos nomes das fotos (sem apelido, espécie e GPS).

## Usando no Python

### Carregar com Pandas

```python
import pandas as pd
from pathlib import Path

raiz = Path("dataset_plantas")            # pasta copiada do celular
df = pd.read_csv(raiz / "dataset_plantas.csv")
df["caminho"] = df["arquivo"].map(lambda a: str(raiz / a))

print(df.groupby(["scientificName", "subjectPart"]).size())
```

### Montar pastas por classe (classificação no YOLO / ImageFolder)

```python
import shutil

saida = Path("dataset_classificacao")
for _, linha in df.dropna(subset=["scientificName"]).iterrows():
    classe = linha["scientificName"].replace(" ", "_")
    destino = saida / classe / Path(linha["arquivo"]).name
    destino.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(linha["caminho"], destino)
```

> **Dica para treino:** separe treino/validação/teste **por indivíduo** (`organismID`), não por foto. Fotos do mesmo indivíduo são muito parecidas; se caírem em conjuntos diferentes, a acurácia fica artificialmente alta.

```python
from sklearn.model_selection import GroupShuffleSplit

gss = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
treino_idx, teste_idx = next(gss.split(df, groups=df["organismID"]))
```
