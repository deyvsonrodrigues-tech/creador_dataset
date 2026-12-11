// Testes dos modelos (JSON de ida e volta).
// Obs.: este arquivo precisa existir para o "flutter create" não gerar o
// teste de exemplo padrão (que não se aplica a este app).

import 'package:coletor_plantas/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('slugs dos órgãos batem com o padrão dos arquivos', () {
    expect(Orgao.values.map((o) => o.slug).toList(),
        ['folha', 'casca', 'flor', 'fruto', 'planta_inteira']);
    expect(Orgao.porSlug('planta_inteira'), Orgao.plantaInteira);
    expect(Orgao.porSlug('raiz'), isNull);
  });

  test('indivíduo: JSON de ida e volta (campos Darwin Core)', () {
    final ind = Individuo(
      codigo: 'IND_001',
      dataHora: DateTime(2026, 12, 10, 8, 30),
      apelido: 'pequi perto do lago',
      especie: 'Caryocar brasiliense',
      latitude: -17.4812345,
      longitude: -48.2101234,
      precisao: 4.5,
      fotos: [Foto(arquivo: 'IND_001_folha_001.jpg', orgao: Orgao.folha, dataHora: DateTime(2026, 12, 10, 8, 31))],
    );
    final json = ind.toJson();
    expect(json['organismID'], 'IND_001');
    expect(json['scientificName'], 'Caryocar brasiliense');
    expect(json['coordinateUncertaintyInMeters'], 4.5);

    final volta = Individuo.fromJson(json, codigo: 'IND_001');
    expect(volta.apelido, ind.apelido);
    expect(volta.latitude, ind.latitude);
    expect(volta.fotos.single.orgao, Orgao.folha);
    expect(volta.dataHora.isAtSameMomentAs(ind.dataHora), isTrue);
  });

  test('indivíduo sem GPS', () {
    final ind = Individuo(codigo: 'IND_002', dataHora: DateTime.now());
    expect(ind.temGps, isFalse);
    final volta = Individuo.fromJson(ind.toJson(), codigo: 'IND_002');
    expect(volta.latitude, isNull);
    expect(volta.especie, '');
  });
}
