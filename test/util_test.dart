// Testes das funções puras. Rode com: flutter test

import 'dart:typed_data';

import 'package:coletor_plantas/util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('códigos de indivíduo', () {
    expect(codigoIndividuo(1), 'IND_001');
    expect(codigoIndividuo(42), 'IND_042');
    expect(codigoIndividuo(1000), 'IND_1000');
    expect(numeroDoCodigo('IND_012'), 12);
    expect(numeroDoCodigo('IND_1000'), 1000);
    expect(numeroDoCodigo('outra_pasta'), isNull);
  });

  test('nome do arquivo da foto', () {
    expect(nomeArquivoFoto('IND_001', 'folha', 1), 'IND_001_folha_001.jpg');
    expect(nomeArquivoFoto('IND_007', 'planta_inteira', 12), 'IND_007_planta_inteira_012.jpg');
  });

  test('analisar nome da foto', () {
    final a = analisarNomeFoto('IND_003_planta_inteira_004.jpg')!;
    expect(a.codigo, 'IND_003');
    expect(a.orgao, 'planta_inteira');
    expect(a.numero, 4);
    expect(analisarNomeFoto('IMG_20261210.jpg'), isNull);
    expect(analisarNomeFoto('IND_001.json'), isNull);
  });

  test('CSV escapa vírgulas, aspas e quebras de linha', () {
    expect(escaparCsv('simples'), 'simples');
    expect(escaparCsv('pequi, perto do lago'), '"pequi, perto do lago"');
    expect(escaparCsv('o "grande"'), '"o ""grande"""');
    expect(escaparCsv('linha1\nlinha2'), '"linha1\nlinha2"');
  });

  test('data ISO 8601 com fuso volta para o mesmo instante', () {
    final agora = DateTime(2026, 12, 10, 17, 52, 3);
    final texto = isoComFuso(agora);
    expect(texto, matches(RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d$')));
    expect(DateTime.parse(texto).isAtSameMomentAs(agora), isTrue);
  });

  test('lê dimensões do cabeçalho JPEG', () {
    final bytes = Uint8List.fromList([
      0xFF, 0xD8, // SOI
      0xFF, 0xE1, 0x00, 0x06, 0x45, 0x78, 0x69, 0x66, // APP1 (EXIF) curto
      0xFF, 0xC0, 0x00, 0x11, 0x08, // SOF0, tamanho, precisão
      0x0B, 0xB8, // altura 3000
      0x0F, 0xA0, // largura 4000
      0x03, 0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
    ]);
    final d = lerDimensoesJpeg(bytes)!;
    expect(d.largura, 4000);
    expect(d.altura, 3000);
    expect(lerDimensoesJpeg(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('amostragem evita decodificar fotos gigantes', () {
    expect(calcularAmostragem(3000, 2048), 1);
    expect(calcularAmostragem(1500, 2048), 1);
    expect(calcularAmostragem(6000, 2048), 2);
    expect(calcularAmostragem(12000, 2048), 4);
  });
  test('texto de confirmação ao excluir indivíduo', () {
    expect(textoExcluirIndividuo('IND_003', 'pequi', 7),
        'Excluir IND_003 (pequi) e suas 7 fotos? Isso não pode ser desfeito.');
    expect(textoExcluirIndividuo('IND_003', '', 1), 'Excluir IND_003 e sua 1 foto? Isso não pode ser desfeito.');
    expect(textoExcluirIndividuo('IND_003', '  ', 0), 'Excluir IND_003? Isso não pode ser desfeito.');
  });
}
