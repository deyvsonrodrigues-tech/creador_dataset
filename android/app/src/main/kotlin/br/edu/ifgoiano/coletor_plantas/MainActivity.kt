package br.edu.ifgoiano.coletor_plantas

import android.content.ContentValues
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.Executors

/**
 * Único código nativo do app: um canal pequeno usado por lib/servicos/sistema.dart.
 *  - versaoSdk: versão do Android (decide qual permissão de armazenamento pedir)
 *  - pastaArmazenamento: raiz do armazenamento interno (/storage/emulated/0)
 *  - escanearArquivos: avisa o MediaStore para os arquivos aparecerem no PC via USB
 *  - salvarImagem: grava uma foto pelo MediaStore em Pictures/dataset_plantas/<código>
 *  - apagarMidia: apaga arquivos do disco e do MediaStore (galeria e PC)
 */
class MainActivity : FlutterActivity() {
    private val trabalho = Executors.newSingleThreadExecutor()
    private val principal = Handler(Looper.getMainLooper())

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
                        escanear(caminhos)
                        result.success(null)
                    }
                    "salvarImagem" -> emSegundoPlano(result) {
                        salvarImagem(
                            origem = call.argument<String>("origem")!!,
                            pastaRelativa = call.argument<String>("pastaRelativa")!!,
                            nome = call.argument<String>("nome")!!,
                            destino = call.argument<String>("destino")!!,
                            dataMs = call.argument<Number>("dataMs")?.toLong(),
                        )
                    }
                    "apagarMidia" -> emSegundoPlano(result) {
                        apagarMidia(call.argument<List<String>>("caminhos") ?: emptyList())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Roda [tarefa] fora da thread da interface e devolve o resultado ao Flutter. */
    private fun emSegundoPlano(result: MethodChannel.Result, tarefa: () -> Any?) {
        trabalho.execute {
            try {
                val valor = tarefa()
                principal.post { result.success(valor) }
            } catch (e: Exception) {
                principal.post { result.error("ERRO_ARQUIVO", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun escanear(caminhos: List<String>) {
        if (caminhos.isNotEmpty()) {
            MediaScannerConnection.scanFile(applicationContext, caminhos.toTypedArray(), null, null)
        }
    }

    /**
     * Copia a foto [origem] para [destino] (= Pictures/dataset_plantas/<código>/<nome>)
     * registrando-a no MediaStore com RELATIVE_PATH. Assim a galeria mostra a foto
     * no álbum do dataset, e nunca na pasta da câmera. Devolve o caminho final.
     */
    private fun salvarImagem(
        origem: String,
        pastaRelativa: String,
        nome: String,
        destino: String,
        dataMs: Long?,
    ): String {
        val alvo = File(destino)
        if (alvo.exists()) throw IllegalStateException("$nome já existe")

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Android 9 ou anterior: não há RELATIVE_PATH; grava direto e escaneia.
            alvo.parentFile?.mkdirs()
            File(origem).copyTo(alvo)
            escanear(listOf(destino))
            return destino
        }

        val resolver = contentResolver
        val colecao = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        // Um registro antigo com o mesmo nome (de um arquivo já apagado) faria o
        // MediaStore renomear a foto para "nome (1).jpg". Remove antes.
        apagarRegistro(destino)

        val valores = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, nome)
            put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$pastaRelativa/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
            put(MediaStore.Images.ImageColumns.DATE_TAKEN, dataMs ?: System.currentTimeMillis())
        }
        val uri = resolver.insert(colecao, valores)
            ?: throw IllegalStateException("o MediaStore recusou $nome")
        try {
            val saida = resolver.openOutputStream(uri)
                ?: throw IllegalStateException("não foi possível abrir $nome para gravar")
            saida.use { out -> FileInputStream(origem).use { it.copyTo(out) } }
            valores.clear()
            valores.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, valores, null, null)

            // Confere se a foto foi parar exatamente onde o app espera.
            @Suppress("DEPRECATION")
            val real = resolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)
                ?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
            if (real != null && File(real).canonicalPath != alvo.canonicalPath) {
                throw IllegalStateException("a foto foi salva como $real")
            }
            return destino
        } catch (e: Exception) {
            try {
                resolver.delete(uri, null, null)
            } catch (_: Exception) {
            }
            throw e
        }
    }

    /**
     * Apaga cada arquivo do MediaStore e do disco. Devolve os caminhos que
     * NÃO puderam ser apagados (lista vazia = tudo certo).
     */
    private fun apagarMidia(caminhos: List<String>): List<String> {
        val falhas = mutableListOf<String>()
        for (caminho in caminhos) {
            val arquivo = File(caminho)
            if (arquivo.isDirectory) continue
            apagarRegistro(caminho)
            if (arquivo.exists() && !arquivo.delete()) falhas.add(caminho)
        }
        // Garante que o PC (MTP) e a galeria deixem de mostrar os arquivos.
        escanear(caminhos)
        return falhas
    }

    /** Remove do MediaStore o registro do arquivo (e o próprio arquivo, se houver). */
    private fun apagarRegistro(caminho: String) {
        try {
            @Suppress("DEPRECATION")
            contentResolver.delete(
                MediaStore.Files.getContentUri("external"),
                "${MediaStore.MediaColumns.DATA}=?",
                arrayOf(caminho),
            )
        } catch (_: Exception) {
            // Sem acesso ao registro: o arquivo é apagado direto e o scan limpa o resto.
        }
    }
}
