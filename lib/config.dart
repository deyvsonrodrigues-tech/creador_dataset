// Configurações do app num só lugar. Mude aqui e gere o APK de novo.

import 'package:camera/camera.dart' show ResolutionPreset;

class Config {
  /// Pasta de mídia do Android onde fica o dataset. Em "Pictures" a galeria
  /// mostra as fotos em álbuns próprios, separadas das fotos da câmera (DCIM).
  static const String pastaMidia = 'Pictures';

  /// Nome da pasta do dataset dentro de [pastaMidia]
  /// (/storage/emulated/0/Pictures/dataset_plantas). É ela que aparece no PC via USB.
  static const String pastaRaiz = 'dataset_plantas';

  /// Caminho da pasta do dataset a partir do armazenamento interno.
  static const String caminhoRaiz = '$pastaMidia/$pastaRaiz';

  /// Pasta usada pelas versões antigas do app (/storage/emulated/0/dataset_plantas).
  /// Na abertura, o que estiver nela é migrado para [caminhoRaiz].
  static const String pastaAntiga = 'dataset_plantas';

  /// Nome do CSV gerado pelo botão "Exportar".
  static const String nomeCsv = 'dataset_plantas.csv';

  /// Arquivo na pasta do dataset que guarda o último código de indivíduo
  /// usado, para um código excluído nunca ser reaproveitado.
  static const String nomeControle = 'controle.json';

  /// Resolução da câmera. "max" usa o sensor inteiro (ex.: 4000x3000) e
  /// depois o app reduz para [ladoMenorPx]. Assim o enquadramento é 4:3 e não
  /// há corte da imagem.
  static const ResolutionPreset resolucaoCamera = ResolutionPreset.max;

  /// Lado menor da foto final, em pixels. 2048 gera fotos de ~2048x2731
  /// (≈5,6 MP), que ficam entre 1 e 2 MB com a qualidade abaixo.
  /// Fotos menores que isso não são ampliadas.
  static const int ladoMenorPx = 2048;

  /// Qualidade JPEG (0–100). 85 é um bom equilíbrio para treinar modelos.
  static const int qualidadeJpeg = 85;

  /// true  → cabeçalho do CSV com nomes do Darwin Core (organismID, eventDate…)
  /// false → cabeçalho em português (codigo_individuo, data_hora…)
  /// A ordem e o conteúdo das colunas são os mesmos nos dois casos.
  static const bool cabecalhoDarwinCore = true;
}
