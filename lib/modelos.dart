// Modelos de dados: Órgão, Foto e Individuo.
// Os nomes das chaves no JSON seguem o Darwin Core quando faz sentido.

import 'package:flutter/material.dart';

import 'util.dart';

/// Órgãos que podem ser fotografados. O [slug] vai no nome do arquivo.
enum Orgao {
  folha('folha', 'Folha', Icons.eco),
  casca('casca', 'Casca', Icons.texture),
  flor('flor', 'Flor', Icons.local_florist),
  fruto('fruto', 'Fruto', Icons.bubble_chart),
  plantaInteira('planta_inteira', 'Planta inteira', Icons.park);

  const Orgao(this.slug, this.rotulo, this.icone);

  final String slug;
  final String rotulo;
  final IconData icone;

  static Orgao? porSlug(String slug) {
    for (final o in Orgao.values) {
      if (o.slug == slug) return o;
    }
    return null;
  }
}

/// Uma foto já salva em disco.
class Foto {
  Foto({required this.arquivo, required this.orgao, required this.dataHora});

  /// Só o nome do arquivo (ex.: IND_001_folha_001.jpg). Fica na pasta do indivíduo.
  final String arquivo;
  final Orgao orgao;
  final DateTime dataHora;

  Map<String, dynamic> toJson() => {
        'arquivo': arquivo,
        'subjectPart': orgao.slug, // termo do Audubon Core para "parte do organismo"
        'eventDate': isoComFuso(dataHora),
      };

  static Foto? fromJson(Map<String, dynamic> j) {
    final orgao = Orgao.porSlug(j['subjectPart'] as String? ?? '');
    final arquivo = j['arquivo'] as String?;
    if (orgao == null || arquivo == null) return null;
    return Foto(
      arquivo: arquivo,
      orgao: orgao,
      dataHora: DateTime.tryParse(j['eventDate'] as String? ?? '')?.toLocal() ?? DateTime.now(),
    );
  }
}

/// Um indivíduo (uma planta) e suas fotos.
class Individuo {
  Individuo({
    required this.codigo,
    required this.dataHora,
    this.apelido = '',
    this.especie = '',
    this.latitude,
    this.longitude,
    this.precisao,
    List<Foto>? fotos,
  }) : fotos = fotos ?? [];

  final String codigo; // organismID
  final DateTime dataHora; // eventDate (criação do indivíduo)
  String apelido; // organismName
  String especie; // scientificName (pode ficar em branco)
  double? latitude; // decimalLatitude
  double? longitude; // decimalLongitude
  double? precisao; // coordinateUncertaintyInMeters
  final List<Foto> fotos;

  bool get temGps => latitude != null && longitude != null;

  int contar(Orgao orgao) => fotos.where((f) => f.orgao == orgao).length;

  Map<String, dynamic> toJson() => {
        'organismID': codigo,
        'organismName': apelido,
        'scientificName': especie,
        'eventDate': isoComFuso(dataHora),
        'decimalLatitude': latitude,
        'decimalLongitude': longitude,
        'coordinateUncertaintyInMeters': precisao,
        'geodeticDatum': 'WGS84',
        'fotos': fotos.map((f) => f.toJson()).toList(),
      };

  static Individuo fromJson(Map<String, dynamic> j, {required String codigo}) {
    double? decimal(String chave) => (j[chave] as num?)?.toDouble();
    return Individuo(
      codigo: codigo, // o nome da pasta manda; evita divergência
      apelido: j['organismName'] as String? ?? '',
      especie: j['scientificName'] as String? ?? '',
      dataHora: DateTime.tryParse(j['eventDate'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      latitude: decimal('decimalLatitude'),
      longitude: decimal('decimalLongitude'),
      precisao: decimal('coordinateUncertaintyInMeters'),
      fotos: ((j['fotos'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Foto.fromJson)
          .whereType<Foto>()
          .toList(),
    );
  }
}
