// Tela que explica e pede as permissões antes de usar o app.

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config.dart';
import '../servicos/permissoes.dart';
import '../servicos/repositorio.dart';
import 'tela_lista.dart';

class TelaPermissoes extends StatefulWidget {
  const TelaPermissoes({super.key});

  @override
  State<TelaPermissoes> createState() => _TelaPermissoesState();
}

class _TelaPermissoesState extends State<TelaPermissoes> with WidgetsBindingObserver {
  bool _camera = false;
  bool _localizacao = false;
  bool _armazenamento = false;
  bool _abrindo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _verificar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Ao voltar das configurações do Android, confere de novo.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _verificar();
  }

  Future<void> _verificar() async {
    final c = await Permissoes.cameraOk();
    final l = await Permissoes.localizacaoOk();
    final a = await Permissoes.armazenamentoOk();
    if (!mounted) return;
    setState(() {
      _camera = c;
      _localizacao = l;
      _armazenamento = a;
    });
  }

  Future<void> _pedir(Future<PermissionStatus> Function() pedido) async {
    final status = await pedido();
    if (status.isPermanentlyDenied) {
      if (!mounted) return;
      final abrir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Permissão bloqueada'),
          content: const Text(
              'O Android não deixa mais pedir esta permissão por aqui. '
              'Abra as configurações do app e libere manualmente.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Agora não')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Abrir configurações')),
          ],
        ),
      );
      if (abrir == true) await openAppSettings();
    }
    await _verificar();
  }

  Future<void> _continuar() async {
    setState(() => _abrindo = true);
    try {
      await Repositorio.instancia.iniciar();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const TelaLista()));
    } catch (e) {
      if (!mounted) return;
      setState(() => _abrindo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não consegui criar a pasta ${Config.pastaRaiz}: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final podeContinuar = _camera && _armazenamento && !_abrindo;
    return Scaffold(
      appBar: AppBar(title: const Text('Permissões')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Para coletar as fotos em campo, o app precisa de três permissões. '
            'Nada é enviado para a internet: tudo fica no celular.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          _ItemPermissao(
            icone: Icons.photo_camera,
            titulo: 'Câmera',
            texto: 'Para tirar as fotos das plantas.',
            obrigatoria: true,
            concedida: _camera,
            aoPedir: () => _pedir(Permissoes.pedirCamera),
          ),
          _ItemPermissao(
            icone: Icons.folder,
            titulo: 'Arquivos (armazenamento)',
            texto: 'Para salvar as fotos na pasta "${Config.caminhoRaiz}", que você acessa '
                'ao ligar o celular no PC. No Android 11 ou mais novo, vai abrir a tela '
                '"Acesso a todos os arquivos": ative a chave e volte.',
            obrigatoria: true,
            concedida: _armazenamento,
            aoPedir: () => _pedir(Permissoes.pedirArmazenamento),
          ),
          _ItemPermissao(
            icone: Icons.location_on,
            titulo: 'Localização',
            texto: 'Para registrar a latitude, longitude e precisão de cada indivíduo. '
                'Opcional: sem ela, a localização fica em branco.',
            obrigatoria: false,
            concedida: _localizacao,
            aoPedir: () => _pedir(Permissoes.pedirLocalizacao),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 64,
            child: FilledButton(
              onPressed: podeContinuar ? _continuar : null,
              child: Text(_abrindo ? 'Abrindo…' : 'Continuar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemPermissao extends StatelessWidget {
  const _ItemPermissao({
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.obrigatoria,
    required this.concedida,
    required this.aoPedir,
  });

  final IconData icone;
  final String titulo;
  final String texto;
  final bool obrigatoria;
  final bool concedida;
  final VoidCallback aoPedir;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icone, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '$titulo${obrigatoria ? '' : ' (opcional)'}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (concedida) const Icon(Icons.check_circle, color: Colors.green, size: 32),
              ],
            ),
            const SizedBox(height: 6),
            Text(texto),
            if (!concedida) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
                  onPressed: aoPedir,
                  child: const Text('Permitir'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
