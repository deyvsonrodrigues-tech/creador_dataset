// Tela inicial: lista de indivíduos, botão "Novo indivíduo" e exportação do CSV.

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../modelos.dart';
import '../servicos/repositorio.dart';
import '../util.dart';
import 'tela_camera.dart';
import 'tela_individuo.dart';
import 'tela_novo_individuo.dart';

class TelaLista extends StatefulWidget {
  const TelaLista({super.key});

  @override
  State<TelaLista> createState() => _TelaListaState();
}

class _TelaListaState extends State<TelaLista> {
  final _repo = Repositorio.instancia;
  bool _exportando = false;

  /// Abre uma tela e, ao voltar, redesenha a lista (contagens podem ter mudado).
  Future<void> _abrir(Widget tela) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
    if (mounted) setState(() {});
  }

  Future<void> _recarregar() async {
    await _repo.recarregar();
    if (mounted) setState(() {});
  }

  Future<void> _exportar() async {
    setState(() => _exportando = true);
    try {
      final r = await _repo.exportarCsv();
      if (!mounted) return;
      setState(() {}); // a exportação relê o disco
      final compartilhar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('CSV gerado'),
          content: Text(
            '${r.fotos} foto(s) de ${_repo.individuos.length} indivíduo(s).\n\n'
            'Arquivo salvo em:\n${r.arquivo.path}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Fechar')),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.share),
              label: const Text('Compartilhar'),
            ),
          ],
        ),
      );
      if (compartilhar == true) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(r.arquivo.path, mimeType: 'text/csv')],
          subject: 'Dataset de plantas (${r.fotos} fotos)',
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao exportar: $e')));
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  void _mostrarAjuda() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Onde ficam as fotos?'),
        content: SingleChildScrollView(
          child: Text(
            'Pasta: ${_repo.raiz.path}\n\n'
            'No PC: ligue o celular pelo cabo USB, escolha "Transferência de arquivos" '
            'na notificação do Android e abra "Armazenamento interno" › ${Config.pastaRaiz}.\n\n'
            'Cada indivíduo tem uma pasta (IND_001, IND_002…) com as fotos '
            '(IND_001_folha_001.jpg…) e um arquivo .json com os dados.\n\n'
            'Toque em "Exportar CSV" para gerar ${Config.nomeCsv} com uma linha por foto.\n\n'
            'As fotos continuam lá mesmo se o app for desinstalado.',
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = _repo.individuos;
    final totalFotos = lista.fold<int>(0, (soma, i) => soma + i.fotos.length);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coletor de Plantas'),
        actions: [
          IconButton(
            tooltip: 'Onde ficam as fotos?',
            icon: const Icon(Icons.help_outline),
            onPressed: _mostrarAjuda,
          ),
          IconButton(
            tooltip: 'Exportar CSV',
            icon: _exportando
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
                : const Icon(Icons.file_download),
            onPressed: _exportando ? null : _exportar,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${lista.length} indivíduo(s) · $totalFotos foto(s)'),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _recarregar,
        child: lista.isEmpty
            ? ListView(
                // ListView para o "puxar para atualizar" funcionar mesmo vazio
                children: const [
                  SizedBox(height: 120),
                  Icon(Icons.eco, size: 72, color: Colors.green),
                  SizedBox(height: 16),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'Nenhum indivíduo ainda.\nToque em "Novo indivíduo" para começar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                itemCount: lista.length,
                itemBuilder: (_, i) => _CartaoIndividuo(
                  individuo: lista[i],
                  aoTocar: () => _abrir(TelaIndividuo(individuo: lista[i])),
                  aoFotografar: () => _abrir(TelaCamera(individuo: lista[i])),
                ),
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 72,
            child: FilledButton.icon(
              onPressed: () => _abrir(const TelaNovoIndividuo()),
              icon: const Icon(Icons.add_a_photo, size: 30),
              label: const Text('Novo indivíduo', style: TextStyle(fontSize: 22)),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartaoIndividuo extends StatelessWidget {
  const _CartaoIndividuo({required this.individuo, required this.aoTocar, required this.aoFotografar});

  final Individuo individuo;
  final VoidCallback aoTocar;
  final VoidCallback aoFotografar;

  @override
  Widget build(BuildContext context) {
    final ind = individuo;
    final tema = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: aoTocar,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ind.codigo, style: tema.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    if (ind.apelido.isNotEmpty) Text(ind.apelido, style: tema.titleMedium),
                    if (ind.especie.isNotEmpty)
                      Text(ind.especie, style: tema.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                    const SizedBox(height: 4),
                    Text(
                      '${ind.fotos.length} foto(s) · ${dataHoraBr(ind.dataHora)}'
                      '${ind.temGps ? '' : ' · sem GPS'}',
                      style: tema.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Continuar fotografando',
                iconSize: 32,
                padding: const EdgeInsets.all(14),
                onPressed: aoFotografar,
                icon: const Icon(Icons.photo_camera),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
