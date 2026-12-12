// Tudo que lê e grava em disco: indivíduos, fotos e o CSV.
//
// Organização:
//   /storage/emulated/0/Pictures/dataset_plantas/
//     IND_001/
//       IND_001.json              ← metadados do indivíduo e lista de fotos
//       IND_001_folha_001.jpg
//       IND_001_casca_001.jpg
//     IND_002/ ...
//     dataset_plantas.csv         ← gerado pelo botão "Exportar"
//     controle.json               ← último código usado (códigos não se repetem)
//
// As fotos ficam em Pictures/ e são gravadas pelo MediaStore (RELATIVE_PATH),
// então a galeria as mostra em álbuns próprios, longe das fotos da câmera.
//
// Cada pasta de indivíduo é autossuficiente. Ao abrir o app, as pastas são
// lidas de novo e sincronizadas com o que existe em disco: fotos apagadas pelo
// PC somem da lista e fotos "soltas" com nome no padrão são incorporadas.
//
// Versões antigas gravavam em /storage/emulated/0/dataset_plantas. Na abertura,
// o que estiver lá é migrado para a pasta nova (ver _migrarPastaAntiga).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import '../config.dart';
import '../modelos.dart';
import '../util.dart';
import 'sistema.dart';

/// Erro com mensagem pronta para mostrar ao usuário.
class ErroArmazenamento implements Exception {
  ErroArmazenamento(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

class Repositorio {
  Repositorio._();
  static final Repositorio instancia = Repositorio._();

  /// Pasta do dataset: /storage/emulated/0/Pictures/dataset_plantas
  late Directory raiz;

  /// Raiz do armazenamento interno (/storage/emulated/0).
  late String _base;

  /// Lista em memória, do mais novo para o mais antigo.
  final List<Individuo> individuos = [];

  /// Resultado da migração da pasta antiga feita em [iniciar] (null se não
  /// havia nada para migrar). A tela inicial mostra o aviso e zera o campo.
  ({int migradas, int falhas})? migracao;

  bool _iniciado = false;
  bool get iniciado => _iniciado;

  Future<void> iniciar() async {
    _base = await Sistema.pastaArmazenamento();
    raiz = Directory('$_base/${Config.caminhoRaiz}');
    await raiz.create(recursive: true);
    migracao = await _migrarPastaAntiga();
    await recarregar();
    _iniciado = true;
  }

  Directory pastaDe(Individuo ind) => Directory('${raiz.path}/${ind.codigo}');
  String caminhoFoto(Individuo ind, Foto foto) => '${pastaDe(ind).path}/${foto.arquivo}';
  File _arquivoJson(Individuo ind) => File('${pastaDe(ind).path}/${ind.codigo}.json');

  /// RELATIVE_PATH do MediaStore para as fotos do indivíduo.
  String _pastaRelativa(String codigo) => '${Config.caminhoRaiz}/$codigo';

  Directory get _pastaAntiga => Directory('$_base/${Config.pastaAntiga}');

  static String _nome(FileSystemEntity e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last;

  static bool _ehJpeg(String nome) {
    final n = nome.toLowerCase();
    return n.endsWith('.jpg') || n.endsWith('.jpeg');
  }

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

  File get _arquivoControle => File('${raiz.path}/${Config.nomeControle}');

  /// Último número de indivíduo já usado (inclusive os excluídos).
  Future<int> _ultimoNumero() async {
    try {
      final j = jsonDecode(await _arquivoControle.readAsString()) as Map<String, dynamic>;
      return (j['ultimoCodigo'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0; // arquivo ainda não existe (ou foi apagado pelo PC)
    }
  }

  /// Guarda [numero] como último código usado, se for maior que o atual.
  Future<void> _registrarNumero(int numero) async {
    if (numero <= await _ultimoNumero()) return;
    final temp = File('${_arquivoControle.path}.tmp');
    await temp.writeAsString(jsonEncode({'ultimoCodigo': numero}), flush: true);
    await temp.rename(_arquivoControle.path);
    await Sistema.escanear([_arquivoControle.path]);
  }

  /// Próximo código livre (IND_001, IND_002...). Nunca reaproveita o código de
  /// um indivíduo excluído: se o último foi IND_005, o próximo é IND_006 mesmo
  /// que o IND_005 (ou outro) tenha sido excluído.
  Future<String> proximoCodigo() async {
    var maior = await _ultimoNumero();
    for (final i in individuos) {
      maior = max(maior, numeroDoCodigo(i.codigo) ?? 0);
    }
    var numero = maior + 1;
    // Confere também as pastas em disco (inclusive alguma que ainda não saiu
    // da pasta antiga porque a migração falhou).
    while (await Directory('${raiz.path}/${codigoIndividuo(numero)}').exists() ||
        await Directory('${_pastaAntiga.path}/${codigoIndividuo(numero)}').exists()) {
      numero++;
    }
    return codigoIndividuo(numero);
  }

  Future<Individuo> criarIndividuo({
    String apelido = '',
    String especie = '',
    double? latitude,
    double? longitude,
    double? precisao,
  }) async {
    final codigo = await proximoCodigo();
    await _registrarNumero(numeroDoCodigo(codigo)!);
    final ind = Individuo(
      codigo: codigo,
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

  /// Comprime a foto tirada pela câmera ([origem], arquivo temporário no cache
  /// do app, que a galeria não vê) e a grava pelo MediaStore em
  /// Pictures/dataset_plantas/IND_xxx/ com o nome padronizado. Os temporários
  /// são sempre apagados, então nenhuma cópia extra fica para trás.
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
    final comprimida = '${origem}_comprimida.jpg'; // também no cache do app

    final agora = DateTime.now();
    try {
      await _comprimir(origem, comprimida);
      await Sistema.salvarImagem(
        origem: comprimida,
        pastaRelativa: _pastaRelativa(ind.codigo),
        nome: nome,
        destino: destino,
        data: agora,
      );
    } finally {
      for (final temp in [origem, comprimida]) {
        try {
          final f = File(temp);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }

    final foto = Foto(arquivo: nome, orgao: orgao, dataHora: agora);
    ind.fotos.add(foto);
    await salvarIndividuo(ind);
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
    // Apaga do disco e do MediaStore (some da galeria e do PC).
    final falhas = await Sistema.apagarMidia([caminhoFoto(ind, foto)]);
    if (falhas.isNotEmpty) throw ErroArmazenamento('Não foi possível apagar ${foto.arquivo}.');
    ind.fotos.remove(foto);
    await salvarIndividuo(ind);
  }

  /// Exclui o indivíduo inteiro: fotos (disco e MediaStore), JSON e pasta.
  ///
  /// Disco e metadados nunca ficam divergentes: se alguma foto não puder ser
  /// apagada, o JSON é regravado só com as fotos que sobraram, o indivíduo
  /// continua na lista e um [ErroArmazenamento] é lançado (dá para tentar de novo).
  /// O código excluído fica registrado em controle.json e não é reaproveitado.
  Future<void> excluirIndividuo(Individuo ind) async {
    await _registrarNumero(numeroDoCodigo(ind.codigo) ?? 0);

    final pasta = pastaDe(ind);
    final json = _arquivoJson(ind);

    // 1) Fotos: as da lista e qualquer outro arquivo que esteja na pasta.
    final arquivos = <String>{for (final f in ind.fotos) caminhoFoto(ind, f)};
    if (await pasta.exists()) {
      await for (final e in pasta.list()) {
        if (e is File && _nome(e) != '${ind.codigo}.json') arquivos.add('${pasta.path}/${_nome(e)}');
      }
    }
    final restantes = (await Sistema.apagarMidia(arquivos.toList())).toSet();
    if (restantes.isNotEmpty) {
      ind.fotos.removeWhere((f) => !restantes.contains(caminhoFoto(ind, f)));
      await salvarIndividuo(ind);
      throw ErroArmazenamento(
        '${restantes.length} arquivo(s) de ${ind.codigo} não puderam ser apagados. '
        'O indivíduo foi mantido com o que sobrou; tente excluir de novo.',
      );
    }

    // 2) Metadados e pasta, por último.
    try {
      final falhas = await Sistema.apagarMidia([json.path]);
      if (falhas.isNotEmpty) throw ErroArmazenamento('JSON não apagado');
      if (await pasta.exists()) await pasta.delete(recursive: true);
    } catch (_) {
      // As fotos já foram apagadas: deixa o indivíduo coerente (sem fotos).
      ind.fotos.clear();
      try {
        await salvarIndividuo(ind);
      } catch (_) {}
      throw ErroArmazenamento(
        'As fotos de ${ind.codigo} foram apagadas, mas a pasta não. Tente excluir de novo.',
      );
    }
    await Sistema.escanear([pasta.path]);
    individuos.remove(ind);
  }

  // ---------------------------------------------------------------------------
  // Migração da pasta antiga (/storage/emulated/0/dataset_plantas)
  // ---------------------------------------------------------------------------

  /// Move tudo da pasta usada pelas versões antigas para Pictures/dataset_plantas.
  /// Nada é apagado da pasta antiga antes de a cópia ser conferida. Se algo
  /// falhar, o indivíduo continua inteiro na pasta antiga e a migração é
  /// tentada de novo na próxima abertura do app.
  Future<({int migradas, int falhas})?> _migrarPastaAntiga() async {
    final antiga = _pastaAntiga;
    if (antiga.path == raiz.path || !await antiga.exists()) return null;

    final pastas = <Directory>[];
    await for (final e in antiga.list()) {
      if (e is Directory && numeroDoCodigo(_nome(e)) != null) pastas.add(e);
    }
    var migradas = 0;
    var falhas = 0;
    for (final pasta in pastas) {
      final r = await _migrarIndividuo(pasta);
      migradas += r.migradas;
      falhas += r.falhas;
    }

    // CSV antigo: vai para a pasta nova (a coluna "arquivo" continua valendo).
    try {
      final csvAntigo = File('${antiga.path}/${Config.nomeCsv}');
      if (await csvAntigo.exists()) {
        final csvNovo = File('${raiz.path}/${Config.nomeCsv}');
        if (!await csvNovo.exists()) await _copiarArquivo(csvAntigo, csvNovo);
        await Sistema.apagarMidia([csvAntigo.path]);
      }
    } catch (_) {}

    await _apagarPastaSeVazia(antiga);
    if (pastas.isEmpty) return null;
    return (migradas: migradas, falhas: falhas);
  }

  Future<({int migradas, int falhas})> _migrarIndividuo(Directory origem) async {
    final codigo = _nome(origem);
    final destino = Directory('${raiz.path}/$codigo');
    final jsonNovo = File('${destino.path}/$codigo.json');

    final fotos = <File>[];
    final outros = <File>[]; // JSON e qualquer outro arquivo
    final lixo = <File>[]; // .tmp de gravações interrompidas
    await for (final e in origem.list()) {
      if (e is! File) continue;
      final nome = _nome(e);
      if (nome.endsWith('.tmp')) {
        lixo.add(e);
      } else if (_ehJpeg(nome)) {
        fotos.add(e);
      } else {
        outros.add(e);
      }
    }
    // O JSON é copiado por último: se ele já existe na pasta nova, uma
    // abertura anterior copiou tudo e só faltou apagar a pasta antiga.
    outros.sort((a, b) => (_nome(a) == '$codigo.json' ? 1 : 0).compareTo(_nome(b) == '$codigo.json' ? 1 : 0));

    if (!await jsonNovo.exists()) {
      try {
        await destino.create(recursive: true);
        for (final f in fotos) {
          final alvo = File('${destino.path}/${_nome(f)}');
          final tamanho = await f.length();
          if (await alvo.exists()) {
            if (await alvo.length() == tamanho) continue; // copiada numa tentativa anterior
            final falhou = await Sistema.apagarMidia([alvo.path]);
            if (falhou.isNotEmpty) throw ErroArmazenamento('não deu para substituir ${alvo.path}');
          }
          await Sistema.salvarImagem(
            origem: f.path,
            pastaRelativa: _pastaRelativa(codigo),
            nome: _nome(f),
            destino: alvo.path,
            data: (await f.stat()).modified,
          );
          if (!await alvo.exists() || await alvo.length() != tamanho) {
            throw ErroArmazenamento('cópia incompleta de ${_nome(f)}');
          }
        }
        for (final f in outros) {
          final alvo = File('${destino.path}/${_nome(f)}');
          if (!await alvo.exists()) await _copiarArquivo(f, alvo);
        }
      } catch (_) {
        // Desfaz: a pasta antiga continua com tudo.
        try {
          await Sistema.apagarMidia([for (final f in [...fotos, ...outros]) '${destino.path}/${_nome(f)}']);
          await _apagarPastaSeVazia(destino);
        } catch (_) {}
        return (migradas: 0, falhas: fotos.length);
      }
    }

    // Tudo copiado e conferido: apaga a pasta antiga (e as fotos da galeria).
    try {
      await Sistema.apagarMidia([for (final f in [...fotos, ...outros, ...lixo]) f.path]);
      await _apagarPastaSeVazia(origem);
    } catch (_) {
      // Sobrou algo na pasta antiga: as cópias já estão na nova; na próxima
      // abertura o app tenta apagar de novo.
    }
    return (migradas: fotos.length, falhas: 0);
  }

  /// Copia um arquivo comum (JSON, CSV) de forma segura: .tmp + rename.
  Future<void> _copiarArquivo(File origem, File alvo) async {
    final temp = File('${alvo.path}.tmp');
    await origem.copy(temp.path);
    await temp.rename(alvo.path);
    await Sistema.escanear([alvo.path]);
  }

  Future<void> _apagarPastaSeVazia(Directory pasta) async {
    if (!await pasta.exists()) return;
    if (!await pasta.list().isEmpty) return;
    await pasta.delete();
    await Sistema.escanear([pasta.path]);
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
