// Testes do repositório em disco: migração para Pictures/dataset_plantas,
// exclusão de indivíduo e códigos que não se repetem.
// O canal nativo (MediaStore) é simulado com cópias e exclusões de arquivo.

import 'dart:convert';
import 'dart:io';

import 'package:coletor_plantas/servicos/repositorio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('coletor_plantas/sistema');
  final repo = Repositorio.instancia;

  late Directory temp;
  late String base; // simula /storage/emulated/0
  late String novaRaiz; // Pictures/dataset_plantas
  late String antiga; // pasta das versões antigas
  late List<String> relativos; // RELATIVE_PATH recebidos por salvarImagem
  late Set<String> naoCopiar; // nomes de foto cuja cópia falha
  late Set<String> naoApagar; // nomes de arquivo que não podem ser apagados

  String nome(String caminho) => caminho.split(RegExp(r'[\\/]')).last;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('coletor_');
    base = temp.path.replaceAll('\\', '/');
    novaRaiz = '$base/Pictures/dataset_plantas';
    antiga = '$base/dataset_plantas';
    relativos = [];
    naoCopiar = {};
    naoApagar = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, (call) async {
      final a = call.arguments as Map?;
      switch (call.method) {
        case 'pastaArmazenamento':
          return base;
        case 'versaoSdk':
          return 34;
        case 'escanearArquivos':
          return null;
        case 'salvarImagem':
          final destino = File(a!['destino'] as String);
          if (naoCopiar.contains(a['nome']) || destino.existsSync()) {
            throw PlatformException(code: 'ERRO_ARQUIVO', message: 'falha simulada');
          }
          destino.parent.createSync(recursive: true);
          File(a['origem'] as String).copySync(destino.path);
          relativos.add(a['pastaRelativa'] as String);
          return destino.path;
        case 'apagarMidia':
          final falhas = <String>[];
          for (final c in (a!['caminhos'] as List).cast<String>()) {
            final f = File(c);
            if (!f.existsSync()) continue;
            if (naoApagar.contains(nome(c))) {
              falhas.add(c);
            } else {
              f.deleteSync();
            }
          }
          return falhas;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, null);
    await temp.delete(recursive: true);
  });

  /// Cria uma pasta de indivíduo no formato do app (JSON + fotos).
  void criarPasta(String raiz, String codigo, List<String> fotos, {String apelido = ''}) {
    final pasta = Directory('$raiz/$codigo')..createSync(recursive: true);
    for (final f in fotos) {
      File('${pasta.path}/$f').writeAsBytesSync(List.filled(100 + f.length, 7));
    }
    File('${pasta.path}/$codigo.json').writeAsStringSync(jsonEncode({
      'organismID': codigo,
      'organismName': apelido,
      'eventDate': '2026-12-01T10:00:00-03:00',
      'fotos': [
        for (final f in fotos) {'arquivo': f, 'subjectPart': f.split('_')[2], 'eventDate': '2026-12-01T10:05:00-03:00'},
      ],
    }));
  }

  test('migra fotos, JSON e CSV da pasta antiga para Pictures/dataset_plantas', () async {
    criarPasta(antiga, 'IND_001', ['IND_001_folha_001.jpg', 'IND_001_casca_001.jpg'], apelido: 'pequi');
    criarPasta(antiga, 'IND_002', ['IND_002_flor_001.jpg']);
    File('$antiga/dataset_plantas.csv').writeAsStringSync('arquivo\nIND_001/IND_001_folha_001.jpg\n');

    await repo.iniciar();

    expect(repo.migracao, (migradas: 3, falhas: 0));
    expect(Directory(antiga).existsSync(), isFalse, reason: 'pasta antiga deve sumir');
    expect(File('$novaRaiz/IND_001/IND_001_folha_001.jpg').existsSync(), isTrue);
    expect(File('$novaRaiz/IND_002/IND_002_flor_001.jpg').existsSync(), isTrue);
    expect(File('$novaRaiz/dataset_plantas.csv').existsSync(), isTrue);
    expect(relativos.toSet(), {'Pictures/dataset_plantas/IND_001', 'Pictures/dataset_plantas/IND_002'});

    final ind1 = repo.individuos.firstWhere((i) => i.codigo == 'IND_001');
    expect(ind1.apelido, 'pequi', reason: 'metadados preservados');
    expect(ind1.fotos.length, 2);

    // CSV continua com caminho relativo.
    final csv = await repo.exportarCsv();
    final linhas = csv.arquivo.readAsLinesSync();
    expect(linhas.skip(1).map((l) => l.split(',').first),
        containsAll(['IND_001/IND_001_casca_001.jpg', 'IND_001/IND_001_folha_001.jpg', 'IND_002/IND_002_flor_001.jpg']));
  });

  test('se uma cópia falha, o indivíduo fica inteiro na pasta antiga e migra depois', () async {
    criarPasta(antiga, 'IND_001', ['IND_001_folha_001.jpg']);
    criarPasta(antiga, 'IND_002', ['IND_002_folha_001.jpg', 'IND_002_folha_002.jpg']);
    naoCopiar.add('IND_002_folha_002.jpg');

    await repo.iniciar();
    expect(repo.migracao, (migradas: 1, falhas: 2));
    expect(File('$antiga/IND_002/IND_002_folha_001.jpg').existsSync(), isTrue);
    expect(File('$antiga/IND_002/IND_002_folha_002.jpg').existsSync(), isTrue);
    expect(File('$antiga/IND_002/IND_002.json').existsSync(), isTrue);
    expect(Directory('$novaRaiz/IND_002').existsSync(), isFalse, reason: 'cópia parcial desfeita');
    // O código da pasta que ficou para trás não é usado por um indivíduo novo.
    expect(await repo.proximoCodigo(), 'IND_003');

    naoCopiar.clear();
    await repo.iniciar();
    expect(repo.migracao, (migradas: 2, falhas: 0));
    expect(Directory(antiga).existsSync(), isFalse);
    expect(repo.individuos.firstWhere((i) => i.codigo == 'IND_002').fotos.length, 2);
  });

  test('excluir indivíduo apaga pasta e dados e não reaproveita o código', () async {
    await repo.iniciar();
    for (var i = 0; i < 5; i++) {
      await repo.criarIndividuo(apelido: 'teste $i');
    }
    // Duas fotos no IND_005 (o último) e uma no IND_003.
    for (final f in ['IND_005_folha_001.jpg', 'IND_005_casca_001.jpg']) {
      File('$novaRaiz/IND_005/$f').writeAsBytesSync([1, 2, 3]);
    }
    File('$novaRaiz/IND_003/IND_003_flor_001.jpg').writeAsBytesSync([1, 2, 3]);
    await repo.recarregar();

    final ind5 = repo.individuos.firstWhere((i) => i.codigo == 'IND_005');
    expect(ind5.fotos.length, 2);
    await repo.excluirIndividuo(ind5);
    final ind3 = repo.individuos.firstWhere((i) => i.codigo == 'IND_003');
    await repo.excluirIndividuo(ind3);

    expect(Directory('$novaRaiz/IND_005').existsSync(), isFalse);
    expect(Directory('$novaRaiz/IND_003').existsSync(), isFalse);
    expect(repo.individuos.map((i) => i.codigo), ['IND_004', 'IND_002', 'IND_001']);

    // Relendo do disco, continuam fora.
    await repo.recarregar();
    expect(repo.individuos.length, 3);

    final csv = (await repo.exportarCsv()).arquivo.readAsStringSync();
    expect(csv.contains('IND_005'), isFalse);
    expect(csv.contains('IND_003'), isFalse);

    // O último era IND_005 e foi excluído: o próximo é IND_006.
    final novo = await repo.criarIndividuo();
    expect(novo.codigo, 'IND_006');
  });

  test('se uma foto não pode ser apagada, o indivíduo fica coerente e o erro é avisado', () async {
    await repo.iniciar();
    final ind = await repo.criarIndividuo(apelido: 'teste');
    for (final f in ['IND_001_folha_001.jpg', 'IND_001_folha_002.jpg']) {
      File('$novaRaiz/IND_001/$f').writeAsBytesSync([1, 2, 3]);
    }
    await repo.recarregar();
    final recarregado = repo.individuos.single;
    expect(recarregado.fotos.length, 2);
    naoApagar.add('IND_001_folha_002.jpg');

    await expectLater(repo.excluirIndividuo(recarregado), throwsA(isA<ErroArmazenamento>()));

    expect(repo.individuos.single.codigo, ind.codigo, reason: 'continua na lista');
    expect(repo.individuos.single.fotos.map((f) => f.arquivo), ['IND_001_folha_002.jpg']);
    final json = jsonDecode(File('$novaRaiz/IND_001/IND_001.json').readAsStringSync()) as Map;
    expect((json['fotos'] as List).map((f) => (f as Map)['arquivo']), ['IND_001_folha_002.jpg'],
        reason: 'JSON bate com o disco');
    expect(json['organismName'], 'teste');

    // Liberado, a segunda tentativa conclui.
    naoApagar.clear();
    await repo.excluirIndividuo(repo.individuos.single);
    expect(repo.individuos, isEmpty);
    expect(Directory('$novaRaiz/IND_001').existsSync(), isFalse);
  });
}
