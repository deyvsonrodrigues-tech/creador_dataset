// Tudo que lê e grava em disco: indivíduos, fotos e o CSV.
//
// Organização:
//   /storage/emulated/0/dataset_plantas/
//     IND_001/
//       IND_001.json              ← metadados do indivíduo e lista de fotos
//       IND_001_folha_001.jpg
//       IND_001_casca_001.jpg
//     IND_002/ ...
//     dataset_plantas.csv         ← gerado pelo botão "Exportar"
//
// Cada pasta de indivíduo é autossuficiente. Ao abrir o app, as pastas são
// lidas de novo e sincronizadas com o que existe em disco: fotos apagadas pelo
// PC somem da lista e fotos "soltas" com nome no padrão são incorporadas.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import '../config.dart';
import '../modelos.dart';
import '../util.dart';
import 'sistema.dart';

class Repositorio {
  Repositorio._();
  static final Repositorio instancia = Repositorio._();

  late Directory raiz;

  /// Lista em memória, do mais novo para o mais antigo.
  final List<Individuo> individuos = [];

  bool _iniciado = false;
  bool get iniciado => _iniciado;

  Future<void> iniciar() async {
    final base = await Sistema.pastaArmazenamento();
    raiz = Directory('$base/${Config.pastaRaiz}');
    await raiz.create(recursive: true);
    await recarregar();
    _iniciado = true;
  }

  Directory pastaDe(Individuo ind) => Directory('${raiz.path}/${ind.codigo}');
  String caminhoFoto(Individuo ind, Foto foto) => '${pastaDe(ind).path}/${foto.arquivo}';
  File _arquivoJson(Individuo ind) => File('${pastaDe(ind).path}/${ind.codigo}.json');

  // ---------------------------------------------------------------------------
  // Leitura
  // ---------------------------------------------------------------------------

  /// Relê todas as pastas IND_xxx do disco.
  Future<void> recarregar() async {
    final lidos = <Individuo>[];
    await for (final entidade in raiz.list()) {
      if (entidade is! Directory) continue;
      final codigo = entidade.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (numeroDoCodigo(codigo) == null) continue;
      lidos.add(await _lerIndividuo(entidade, codigo));
    }
    lidos.sort((a, b) => numeroDoCodigo(b.codigo)!.compareTo(numeroDoCodigo(a.codigo)!));
    individuos
      ..clear()
      ..addAll(lidos);
  }

  Future<Individuo> _lerIndividuo(Directory pasta, String codigo) async {
    final json = File('${pasta.path}/$codigo.json');
    Individuo ind;
    var mudou = false;
    try {
      ind = Individuo.fromJson(
        jsonDecode(await json.readAsString()) as Map<String, dynamic>,
        codigo: codigo,
      );
    } catch (_) {
      // JSON ausente ou corrompido: recria a partir das fotos da pasta.
      ind = Individuo(codigo: codigo, dataHora: (await pasta.stat()).modified);
      mudou = true;
    }

    // Sincroniza a lista de fotos com os arquivos que existem de verdade.
    final noDisco = <String, File>{};
    await for (final e in pasta.list()) {
      if (e is File) noDisco[e.uri.pathSegments.last] = e;
    }
    final antes = ind.fotos.length;
    ind.fotos.removeWhere((f) => !noDisco.containsKey(f.arquivo));
    if (ind.fotos.length != antes) mudou = true;

    final conhecidos = ind.fotos.map((f) => f.arquivo).toSet();
    for (final entrada in noDisco.entries) {
      if (conhecidos.contains(entrada.key)) continue;
      final partes = analisarNomeFoto(entrada.key);
      final orgao = partes == null ? null : Orgao.porSlug(partes.orgao);
      if (partes == null || orgao == null || partes.codigo != codigo) continue;
      ind.fotos.add(Foto(
        arquivo: entrada.key,
        orgao: orgao,
        dataHora: (await entrada.value.stat()).modified,
      ));
      mudou = true;
    }
    ind.fotos.sort((a, b) => a.arquivo.compareTo(b.arquivo));

    if (mudou) await salvarIndividuo(ind);
    return ind;
  }

  // ---------------------------------------------------------------------------
  // Gravação
  // ---------------------------------------------------------------------------

  /// Grava o JSON do indivíduo de forma segura (arquivo temporário + rename),
  /// para não corromper os dados se o celular desligar no meio.
  Future<void> salvarIndividuo(Individuo ind) async {
    await pastaDe(ind).create(recursive: true);
    final destino = _arquivoJson(ind);
    final temp = File('${destino.path}.tmp');
    await temp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(ind.toJson()),
      flush: true,
    );
    await temp.rename(destino.path);
    await Sistema.escanear([destino.path]);
  }

  /// Próximo código livre (IND_001, IND_002...), olhando também as pastas em disco.
  Future<String> proximoCodigo() async {
    var maior = 0;
    for (final i in individuos) {
      maior = max(maior, numeroDoCodigo(i.codigo) ?? 0);
    }
    var codigo = codigoIndividuo(maior + 1);
    while (await Directory('${raiz.path}/$codigo').exists()) {
      maior++;
      codigo = codigoIndividuo(maior + 1);
    }
    return codigo;
  }

  Future<Individuo> criarIndividuo({
    String apelido = '',
    String especie = '',
    double? latitude,
    double? longitude,
    double? precisao,
  }) async {
    final ind = Individuo(
      codigo: await proximoCodigo(),
      dataHora: DateTime.now(),
      apelido: apelido.trim(),
      especie: especie.trim(),
      latitude: latitude,
      longitude: longitude,
      precisao: precisao,
    );
    await salvarIndividuo(ind);
    individuos.insert(0, ind);
    return ind;
  }

  Future<void> editarIndividuo(Individuo ind, {required String apelido, required String especie}) async {
    ind.apelido = apelido.trim();
    ind.especie = especie.trim();
    await salvarIndividuo(ind);
  }

  Future<void> atualizarGps(Individuo ind, {required double latitude, required double longitude, required double precisao}) async {
    ind.latitude = latitude;
    ind.longitude = longitude;
    ind.precisao = precisao;
    await salvarIndividuo(ind);
  }

  /// Comprime a foto tirada pela câmera ([origem], arquivo temporário) e a
  /// grava na pasta do indivíduo com o nome padronizado.
  Future<Foto> salvarFoto(Individuo ind, Orgao orgao, String origem) async {
    final pasta = pastaDe(ind);
    await pasta.create(recursive: true);

    // Próximo número livre para este órgão (nunca sobrescreve nada).
    var numero = 1;
    for (final f in ind.fotos.where((f) => f.orgao == orgao)) {
      numero = max(numero, (analisarNomeFoto(f.arquivo)?.numero ?? 0) + 1);
    }
    var nome = nomeArquivoFoto(ind.codigo, orgao.slug, numero);
    while (await File('${pasta.path}/$nome').exists()) {
      numero++;
      nome = nomeArquivoFoto(ind.codigo, orgao.slug, numero);
    }
    final destino = '${pasta.path}/$nome';

    await _comprimir(origem, destino);
    try {
      await File(origem).delete();
    } catch (_) {}

    final foto = Foto(arquivo: nome, orgao: orgao, dataHora: DateTime.now());
    ind.fotos.add(foto);
    await salvarIndividuo(ind);
    await Sistema.escanear([destino]);
    return foto;
  }

  Future<void> _comprimir(String origem, String destino) async {
    // Descobre o tamanho da foto pelo cabeçalho e, se ela for enorme
    // (ex.: 50 MP), decodifica já reduzida para não faltar memória.
    var amostra = 1;
    try {
      final arquivo = await File(origem).open();
      final cabecalho = await arquivo.read(512 * 1024);
      await arquivo.close();
      final dim = lerDimensoesJpeg(cabecalho);
      if (dim != null) {
        amostra = calcularAmostragem(min(dim.largura, dim.altura), Config.ladoMenorPx);
      }
    } catch (_) {}

    final resultado = await FlutterImageCompress.compressAndGetFile(
      origem,
      destino,
      minWidth: Config.ladoMenorPx,
      minHeight: Config.ladoMenorPx,
      quality: Config.qualidadeJpeg,
      inSampleSize: amostra,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true, // aplica a rotação do EXIF nos pixels
      keepExif: false,
    );
    // Se a compressão falhar, guarda a foto original para não perder nada.
    if (resultado == null || !await File(destino).exists()) {
      await File(origem).copy(destino);
    }
  }

  Future<void> apagarFoto(Individuo ind, Foto foto) async {
    final caminho = caminhoFoto(ind, foto);
    final arquivo = File(caminho);
    if (await arquivo.exists()) await arquivo.delete();
    ind.fotos.remove(foto);
    await salvarIndividuo(ind);
    await Sistema.escanear([caminho]);
  }

  // ---------------------------------------------------------------------------
  // Exportação
  // ---------------------------------------------------------------------------

  /// Colunas do CSV: (nome em português, nome Darwin Core / Audubon Core).
  static const colunas = [
    ('arquivo', 'arquivo'),
    ('codigo_individuo', 'organismID'),
    ('apelido', 'organismName'),
    ('especie', 'scientificName'),
    ('orgao', 'subjectPart'),
    ('data_hora', 'eventDate'),
    ('latitude', 'decimalLatitude'),
    ('longitude', 'decimalLongitude'),
    ('precisao_gps', 'coordinateUncertaintyInMeters'),
  ];

  /// Gera o CSV na pasta raiz (uma linha por foto) e devolve o arquivo e o
  /// número de fotos exportadas.
  Future<({File arquivo, int fotos})> exportarCsv() async {
    await recarregar(); // garante que o CSV reflete o que está no disco

    final linhas = <String>[
      colunas.map((c) => Config.cabecalhoDarwinCore ? c.$2 : c.$1).join(','),
    ];
    var total = 0;
    // Ordem crescente (IND_001 primeiro) fica mais natural na planilha.
    for (final ind in individuos.reversed) {
      for (final f in ind.fotos) {
        linhas.add([
          '${ind.codigo}/${f.arquivo}', // caminho relativo à pasta raiz
          ind.codigo,
          ind.apelido,
          ind.especie,
          f.orgao.slug,
          isoComFuso(f.dataHora),
          ind.latitude?.toStringAsFixed(7) ?? '',
          ind.longitude?.toStringAsFixed(7) ?? '',
          ind.precisao?.toStringAsFixed(1) ?? '',
        ].map(escaparCsv).join(','));
        total++;
      }
    }

    final arquivo = File('${raiz.path}/${Config.nomeCsv}');
    await arquivo.writeAsString('${linhas.join('\n')}\n', flush: true);
    await Sistema.escanear([arquivo.path]);
    return (arquivo: arquivo, fotos: total);
  }
}
