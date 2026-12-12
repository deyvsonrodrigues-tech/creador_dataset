// Detalhes de um indivíduo: editar apelido/espécie, atualizar GPS,
// continuar fotografando, ver/apagar fotos e excluir o indivíduo.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../modelos.dart';
import '../servicos/repositorio.dart';
import '../util.dart';
import '../widgets/dialogo_excluir_individuo.dart';
import '../widgets/painel_gps.dart';
import 'tela_camera.dart';

class TelaIndividuo extends StatefulWidget {
  const TelaIndividuo({super.key, required this.individuo});

  final Individuo individuo;

  @override
  State<TelaIndividuo> createState() => _TelaIndividuoState();
}

class _TelaIndividuoState extends State<TelaIndividuo> {
  final _repo = Repositorio.instancia;
  Individuo get _ind => widget.individuo;

  void _avisar(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _editar() async {
    final apelido = TextEditingController(text: _ind.apelido);
    final especie = TextEditingController(text: _ind.especie);
    final salvar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Editar ${_ind.codigo}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: apelido,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Apelido'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: especie,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Espécie', hintText: 'pode ficar em branco'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (salvar == true) {
      try {
        await _repo.editarIndividuo(_ind, apelido: apelido.text, especie: especie.text);
        if (mounted) setState(() {});
      } catch (e) {
        if (mounted) _avisar('Erro ao salvar: $e');
      }
    }
    apelido.dispose();
    especie.dispose();
  }

  Future<void> _atualizarGps() async {
    Position? melhor;
    final usar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialogo) => AlertDialog(
          title: const Text('Atualizar localização'),
          content: SingleChildScrollView(
            child: PainelGps(aoMudar: (p) => setStateDialogo(() => melhor = p)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: melhor == null ? null : () => Navigator.pop(ctx, true),
              child: const Text('Usar esta posição'),
            ),
          ],
        ),
      ),
    );
    final p = melhor;
    if (usar == true && p != null) {
      await _repo.atualizarGps(_ind, latitude: p.latitude, longitude: p.longitude, precisao: p.accuracy);
      if (mounted) setState(() {});
    }
  }

  Future<void> _verFoto(Foto foto) async {
    final caminho = _repo.caminhoFoto(_ind, foto);
    final apagar = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: Image.file(File(caminho), fit: BoxFit.contain),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('${foto.arquivo}\n${dataHoraBr(foto.dataHora)}', textAlign: TextAlign.center),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Fechar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.delete),
                      label: const Text('Apagar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (apagar != true || !mounted) return;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar foto?'),
        content: Text('${foto.arquivo} será apagada do celular. Não dá para desfazer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    try {
      await _repo.apagarFoto(_ind, foto);
      // Limpa o cache de imagens: um nome apagado pode ser reutilizado depois.
      PaintingBinding.instance.imageCache.clear();
      if (!mounted) return;
      setState(() {});
      _avisar('${foto.arquivo} apagada.');
    } catch (e) {
      if (mounted) _avisar('Erro ao apagar: $e');
    }
  }

  Future<void> _excluir() async {
    final excluido = await excluirIndividuoComConfirmacao(context, _ind);
    if (!mounted) return;
    if (excluido) {
      Navigator.of(context).pop(); // a lista se redesenha ao voltar
    } else {
      setState(() {}); // exclusão parcial pode ter mudado as fotos
    }
  }

  Future<void> _fotografar() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TelaCamera(individuo: _ind)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ind = _ind;
    final tema = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(ind.codigo),
        actions: [
          IconButton(tooltip: 'Editar apelido e espécie', icon: const Icon(Icons.edit), onPressed: _editar),
          IconButton(tooltip: 'Excluir indivíduo', icon: const Icon(Icons.delete_outline), onPressed: _excluir),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Linha('Apelido', ind.apelido.isEmpty ? '—' : ind.apelido),
                  _Linha('Espécie', ind.especie.isEmpty ? 'não identificada' : ind.especie,
                      italico: ind.especie.isNotEmpty),
                  _Linha('Criado em', dataHoraBr(ind.dataHora)),
                  _Linha(
                    'Localização',
                    ind.temGps
                        ? '${ind.latitude!.toStringAsFixed(6)}, ${ind.longitude!.toStringAsFixed(6)}'
                            '${ind.precisao == null ? '' : '  (±${ind.precisao!.toStringAsFixed(0)} m)'}'
                        : 'sem GPS',
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _editar,
                        icon: const Icon(Icons.edit),
                        label: const Text('Editar'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _atualizarGps,
                        icon: const Icon(Icons.my_location),
                        label: const Text('Atualizar GPS'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 64,
            child: FilledButton.icon(
              onPressed: _fotografar,
              icon: const Icon(Icons.photo_camera, size: 28),
              label: const Text('Continuar fotografando'),
            ),
          ),
          const SizedBox(height: 8),
          if (ind.fotos.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nenhuma foto ainda.', textAlign: TextAlign.center),
            ),
          // Uma seção por órgão, com miniaturas. Toque para ver/apagar.
          for (final orgao in Orgao.values)
            if (ind.contar(orgao) > 0) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Row(
                  children: [
                    Icon(orgao.icone),
                    const SizedBox(width: 8),
                    Text('${orgao.rotulo} (${ind.contar(orgao)})', style: tema.titleMedium),
                  ],
                ),
              ),
              GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final foto in ind.fotos.where((f) => f.orgao == orgao))
                    GestureDetector(
                      onTap: () => _verFoto(foto),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(_repo.caminhoFoto(ind, foto)),
                          fit: BoxFit.cover,
                          cacheWidth: 300, // miniatura leve na memória
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Colors.black12,
                            child: Center(child: Icon(Icons.broken_image)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha(this.rotulo, this.valor, {this.italico = false});

  final String rotulo;
  final String valor;
  final bool italico;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 100, child: Text(rotulo, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child: Text(valor, style: TextStyle(fontStyle: italico ? FontStyle.italic : FontStyle.normal)),
          ),
        ],
      ),
    );
  }
}
