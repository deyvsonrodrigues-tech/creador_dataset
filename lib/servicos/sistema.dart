// Ponte para o pouco de código nativo Android que o app usa
// (android/app/src/main/kotlin/.../MainActivity.kt).

import 'package:flutter/services.dart';

class Sistema {
  static const _canal = MethodChannel('coletor_plantas/sistema');

  /// Versão da API do Android (ex.: 34 = Android 14).
  static Future<int> versaoSdk() async =>
      await _canal.invokeMethod<int>('versaoSdk') ?? 0;

  /// Raiz do armazenamento interno compartilhado (normalmente /storage/emulated/0).
  static Future<String> pastaArmazenamento() async =>
      await _canal.invokeMethod<String>('pastaArmazenamento') ??
      '/storage/emulated/0';

  /// Avisa o Android que arquivos foram criados/apagados, para eles
  /// aparecerem (ou sumirem) imediatamente no PC via USB e na galeria.
  static Future<void> escanear(List<String> caminhos) async {
    try {
      await _canal.invokeMethod('escanearArquivos', {'caminhos': caminhos});
    } catch (_) {
      // Não é crítico: no pior caso o arquivo aparece no PC depois.
    }
  }
}
