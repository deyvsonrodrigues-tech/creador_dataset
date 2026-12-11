// Criação de um indivíduo: código automático, apelido e espécie opcionais,
// data/hora e GPS registrados na hora de criar.

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../servicos/repositorio.dart';
import '../widgets/painel_gps.dart';
import 'tela_camera.dart';

class TelaNovoIndividuo extends StatefulWidget {
  const TelaNovoIndividuo({super.key});

  @override
  State<TelaNovoIndividuo> createState() => _TelaNovoIndividuoState();
}

class _TelaNovoIndividuoState extends State<TelaNovoIndividuo> {
  final _repo = Repositorio.instancia;
  final _apelido = TextEditingController();
  final _especie = TextEditingController();
  String? _codigo;
  Position? _posicao;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _repo.proximoCodigo().then((c) {
      if (mounted) setState(() => _codigo = c);
    });
  }

  @override
  void dispose() {
    _apelido.dispose();
    _especie.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    if (_posicao == null) {
      final continuar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sem localização'),
          content: const Text(
            'O GPS ainda não respondeu. Criar mesmo assim? '
            'A localização fica em branco e você pode atualizar depois na tela do indivíduo.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Esperar GPS')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar sem GPS')),
          ],
        ),
      );
      if (continuar != true) return;
    }

    setState(() => _salvando = true);
    try {
      final pos = _posicao;
      final ind = await _repo.criarIndividuo(
        apelido: _apelido.text,
        especie: _especie.text,
        latitude: pos?.latitude,
        longitude: pos?.longitude,
        precisao: pos?.accuracy,
      );
      if (!mounted) return;
      // Vai direto para a câmera; ao voltar, cai na lista.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => TelaCamera(individuo: ind)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao criar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Novo indivíduo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _codigo ?? '…',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const Text('código gerado automaticamente', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          TextField(
            controller: _apelido,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              labelText: 'Apelido (opcional)',
              hintText: 'ex.: pequi perto do lago',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _especie,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              labelText: 'Espécie (opcional)',
              hintText: 'ex.: Caryocar brasiliense',
            ),
          ),
          const SizedBox(height: 16),
          PainelGps(aoMudar: (p) => setState(() => _posicao = p)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 72,
            child: FilledButton.icon(
              onPressed: _salvando || _codigo == null ? null : _criar,
              icon: const Icon(Icons.photo_camera, size: 30),
              label: Text(_salvando ? 'Criando…' : 'Criar e fotografar', style: const TextStyle(fontSize: 22)),
            ),
          ),
        ),
      ),
    );
  }
}
