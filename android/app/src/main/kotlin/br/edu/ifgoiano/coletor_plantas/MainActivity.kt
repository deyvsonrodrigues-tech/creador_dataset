package br.edu.ifgoiano.coletor_plantas

import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Único código nativo do app: um canal pequeno usado por lib/servicos/sistema.dart.
 *  - versaoSdk: versão do Android (decide qual permissão de armazenamento pedir)
 *  - pastaArmazenamento: raiz do armazenamento interno (/storage/emulated/0)
 *  - escanearArquivos: avisa o MediaStore para os arquivos aparecerem no PC via USB
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "coletor_plantas/sistema")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "versaoSdk" -> result.success(Build.VERSION.SDK_INT)
                    "pastaArmazenamento" -> {
                        @Suppress("DEPRECATION")
                        val raiz = Environment.getExternalStorageDirectory().absolutePath
                        result.success(raiz)
                    }
                    "escanearArquivos" -> {
                        val caminhos = call.argument<List<String>>("caminhos") ?: emptyList()
                        if (caminhos.isNotEmpty()) {
                            MediaScannerConnection.scanFile(
                                applicationContext, caminhos.toTypedArray(), null, null
                            )
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
