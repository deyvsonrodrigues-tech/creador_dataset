// Funções puras (sem Flutter) usadas pelo app e testadas em test/util_test.dart.

import 'dart:typed_data';

String _dois(int n) => n.toString().padLeft(2, '0');

/// IND_001, IND_002, ... (passa de 999 sem problema: IND_1000).
String codigoIndividuo(int numero) => 'IND_${numero.toString().padLeft(3, '0')}';

/// 'IND_012' → 12. Retorna null se o texto não for um código válido.
int? numeroDoCodigo(String codigo) {
  final m = RegExp(r'^IND_(\d+)$').firstMatch(codigo);
  return m == null ? null : int.parse(m.group(1)!);
}

/// IND_001_folha_001.jpg
String nomeArquivoFoto(String codigo, String orgaoSlug, int numero) =>
    '${codigo}_${orgaoSlug}_${numero.toString().padLeft(3, '0')}.jpg';

/// Desmonta um nome no formato IND_001_planta_inteira_003.jpg.
/// Retorna null se o nome não seguir o padrão.
({String codigo, String orgao, int numero})? analisarNomeFoto(String nome) {
  final m = RegExp(r'^(IND_\d+)_([a-z_]+)_(\d+)\.jpg$').firstMatch(nome);
  if (m == null) return null;
  return (codigo: m.group(1)!, orgao: m.group(2)!, numero: int.parse(m.group(3)!));
}

/// Pergunta mostrada antes de excluir um indivíduo, ex.:
/// "Excluir IND_003 (pequi) e suas 7 fotos? Isso não pode ser desfeito."
String textoExcluirIndividuo(String codigo, String apelido, int fotos) {
  final nome = apelido.trim().isEmpty ? codigo : '$codigo (${apelido.trim()})';
  final complemento = switch (fotos) {
    0 => '',
    1 => ' e sua 1 foto',
    _ => ' e suas $fotos fotos',
  };
  return 'Excluir $nome$complemento? Isso não pode ser desfeito.';
}

/// Data/hora no padrão ISO 8601 com fuso, ex.: 2026-12-10T17:52:03-03:00.
/// É o formato recomendado para o campo eventDate do Darwin Core.
String isoComFuso(DateTime data) {
  final l = data.toLocal();
  final fuso = l.timeZoneOffset;
  final sinal = fuso.isNegative ? '-' : '+';
  final abs = fuso.abs();
  return '${l.year.toString().padLeft(4, '0')}-${_dois(l.month)}-${_dois(l.day)}'
      'T${_dois(l.hour)}:${_dois(l.minute)}:${_dois(l.second)}'
      '$sinal${_dois(abs.inHours)}:${_dois(abs.inMinutes % 60)}';
}

/// Data/hora para mostrar na tela: 10/12/2026 17:52
String dataHoraBr(DateTime data) {
  final l = data.toLocal();
  return '${_dois(l.day)}/${_dois(l.month)}/${l.year} ${_dois(l.hour)}:${_dois(l.minute)}';
}

/// Coloca aspas no campo do CSV quando necessário (vírgula, aspas ou quebra de linha).
String escaparCsv(String valor) {
  if (valor.contains(RegExp(r'[",\n\r]'))) {
    return '"${valor.replaceAll('"', '""')}"';
  }
  return valor;
}

/// Lê largura e altura de um JPEG olhando só o cabeçalho (marcador SOF),
/// sem decodificar a imagem. Retorna null se não encontrar.
({int largura, int altura})? lerDimensoesJpeg(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  while (i + 9 < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final marcador = b[i + 1];
    // Marcadores sem tamanho (preenchimento, RSTn, TEM)
    if (marcador == 0xFF) {
      i++;
      continue;
    }
    if ((marcador >= 0xD0 && marcador <= 0xD7) || marcador == 0x01) {
      i += 2;
      continue;
    }
    final tamanho = (b[i + 2] << 8) | b[i + 3];
    final ehSof = marcador >= 0xC0 &&
        marcador <= 0xCF &&
        marcador != 0xC4 && // DHT
        marcador != 0xC8 && // JPG
        marcador != 0xCC; // DAC
    if (ehSof) {
      final altura = (b[i + 5] << 8) | b[i + 6];
      final largura = (b[i + 7] << 8) | b[i + 8];
      return (largura: largura, altura: altura);
    }
    if (marcador == 0xDA) return null; // início dos dados da imagem: desistir
    i += 2 + tamanho;
  }
  return null;
}

/// Fator de amostragem (1, 2, 4...) aplicado ao decodificar a foto, para não
/// estourar a memória com sensores de 50 MP+. Garante que o lado menor
/// continue >= [alvo] depois da amostragem.
int calcularAmostragem(int ladoMenor, int alvo) {
  var amostra = 1;
  while (ladoMenor ~/ (amostra * 2) >= alvo) {
    amostra *= 2;
  }
  return amostra;
}
