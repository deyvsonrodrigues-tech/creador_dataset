// Câmera do indivíduo: preview grande e uma fileira de botões por órgão.
// Cada botão tira a foto na hora e salva com o nome IND_001_<orgao>_NNN.jpg.

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../modelos.dart';
import '../servicos/repositorio.dart';

class TelaCamera extends StatefulWidget {
  const TelaCamera({super.key, required this.individuo});

  final Individuo individuo;

  @override
  State<TelaCamera> createState() => _TelaCameraState();
}

class _TelaCameraState extends State<TelaCamera> with WidgetsBindingObserver {
  CameraController? _controle;
  bool _iniciando = false;
  String? _erro;

  bool _ocupado = false; // true enquanto tira/salva uma foto
  FlashMode _flash = FlashMode.off;

  String? _aviso; // mensagem rápida "salvo"
  Timer? _timerAviso;
  Offset? _pontoFoco; // onde o usuário tocou para focar
  Timer? _timerFoco;

  Individuo get _ind => widget.individuo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _iniciarCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerAviso?.cancel();
    _timerFoco?.cancel();
    _controle?.dispose();
    super.dispose();
  }

  // Libera a câmera quando o app vai para segundo plano e reabre ao voltar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      final c = _controle;
      if (c != null) {
        setState(() => _controle = null);
        c.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_controle == null) _iniciarCamera();
    }
  }

  Future<void> _iniciarCamera() async {
    if (_iniciando) return;
    _iniciando = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _erro = 'Nenhuma câmera encontrada.');
        return;
      }
      final traseira = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controle = CameraController(
        traseira,
        Config.resolucaoCamera,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controle.initialize();
      try {
        await controle.setFlashMode(_flash);
      } catch (_) {}
      if (!mounted) {
        await controle.dispose();
        return;
      }
      setState(() {
        _controle = controle;
        _erro = null;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.code == 'CameraAccessDenied'
          ? 'Permissão da câmera negada. Libere nas configurações do Android.'
          : 'Erro na câmera: ${e.description ?? e.code}');
    } finally {
      _iniciando = false;
    }
  }

  Future<void> _fotografar(Orgao orgao) async {
    final c = _controle;
    if (_ocupado || c == null || !c.value.isInitialized || c.value.isTakingPicture) return;
    setState(() => _ocupado = true);
    try {
      final bruta = await c.takePicture();
      final foto = await Repositorio.instancia.salvarFoto(_ind, orgao, bruta.path);
      HapticFeedback.mediumImpact();
      _mostrarAviso('✓ ${orgao.rotulo}: ${_ind.contar(orgao)} · ${foto.arquivo}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível salvar a foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _mostrarAviso(String texto) {
    _timerAviso?.cancel();
    setState(() => _aviso = texto);
    _timerAviso = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _aviso = null);
    });
  }

  Future<void> _trocarFlash() async {
    final c = _controle;
    if (c == null) return;
    const ordem = [FlashMode.off, FlashMode.auto, FlashMode.always];
    final proximo = ordem[(ordem.indexOf(_flash) + 1) % ordem.length];
    try {
      await c.setFlashMode(proximo);
      setState(() => _flash = proximo);
    } catch (_) {}
  }

  Future<void> _focar(Offset local, BoxConstraints area) async {
    final c = _controle;
    if (c == null) return;
    final ponto = Offset(
      (local.dx / area.maxWidth).clamp(0.0, 1.0).toDouble(),
      (local.dy / area.maxHeight).clamp(0.0, 1.0).toDouble(),
    );
    setState(() => _pontoFoco = local);
    _timerFoco?.cancel();
    _timerFoco = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _pontoFoco = null);
    });
    try {
      await c.setExposurePoint(ponto);
      await c.setFocusPoint(ponto);
    } catch (_) {
      // Algumas câmeras não suportam foco por toque.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Preview: ocupa a largura toda, sem cortes — o que aparece é
          // exatamente o enquadramento da foto.
          Positioned.fill(child: SafeArea(child: Align(alignment: Alignment.topCenter, child: _preview()))),
          Positioned(top: 0, left: 0, right: 0, child: _barraSuperior()),
          if (_aviso != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 170,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade700,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    _aviso!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          if (_ocupado)
            const Positioned.fill(
              child: IgnorePointer(
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
          Positioned(left: 0, right: 0, bottom: 0, child: _botoesOrgaos()),
        ],
      ),
    );
  }

  Widget _preview() {
    if (_erro != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 120),
            Text(_erro!, style: const TextStyle(color: Colors.white, fontSize: 18), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _iniciarCamera, child: const Text('Tentar de novo')),
          ],
        ),
      );
    }
    final c = _controle;
    if (c == null || !c.value.isInitialized) {
      return const Padding(
        padding: EdgeInsets.only(top: 200),
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return CameraPreview(
      c,
      child: LayoutBuilder(
        builder: (context, area) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _focar(d.localPosition, area),
          child: Stack(
            children: [
              if (_pontoFoco != null)
                Positioned(
                  left: _pontoFoco!.dx - 32,
                  top: _pontoFoco!.dy - 32,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.yellowAccent, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barraSuperior() {
    final ind = _ind;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          child: Row(
            children: [
              IconButton(
                iconSize: 30,
                color: Colors.white,
                tooltip: 'Voltar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ind.codigo,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    if (ind.apelido.isNotEmpty)
                      Text(ind.apelido,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 15)),
                  ],
                ),
              ),
              Text('${ind.fotos.length} fotos',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
              IconButton(
                iconSize: 30,
                color: Colors.white,
                tooltip: 'Flash',
                onPressed: _trocarFlash,
                icon: Icon(switch (_flash) {
                  FlashMode.auto => Icons.flash_auto,
                  FlashMode.always => Icons.flash_on,
                  _ => Icons.flash_off,
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botoesOrgaos() {
    final pronto = !_ocupado && _controle != null;
    return Container(
      color: Colors.black,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              for (final o in Orgao.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _BotaoOrgao(
                      orgao: o,
                      quantidade: _ind.contar(o),
                      habilitado: pronto,
                      aoTocar: () => _fotografar(o),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botão grande de um órgão: ícone, nome e contador de fotos.
class _BotaoOrgao extends StatelessWidget {
  const _BotaoOrgao({
    required this.orgao,
    required this.quantidade,
    required this.habilitado,
    required this.aoTocar,
  });

  final Orgao orgao;
  final int quantidade;
  final bool habilitado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: habilitado ? 1 : 0.5,
      child: Material(
        color: const Color(0xFF2E7D32),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: habilitado ? aoTocar : null,
          child: SizedBox(
            height: 112,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(orgao.icone, color: Colors.white, size: 30),
                const SizedBox(height: 4),
                Text(
                  orgao.rotulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.1),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '$quantidade',
                    style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
