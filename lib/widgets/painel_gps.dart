// Cartão que liga o GPS, mostra a precisão em tempo real e guarda a MELHOR
// leitura (menor erro) enquanto estiver aberto. Usado ao criar um indivíduo
// e ao atualizar a localização de um indivíduo existente.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class PainelGps extends StatefulWidget {
  const PainelGps({super.key, required this.aoMudar});

  /// Chamado sempre que aparece uma leitura melhor que a anterior.
  final ValueChanged<Position> aoMudar;

  @override
  State<PainelGps> createState() => _PainelGpsState();
}

class _PainelGpsState extends State<PainelGps> {
  StreamSubscription<Position>? _assinatura;
  Position? _melhor;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _assinatura?.cancel();
    super.dispose();
  }

  Future<void> _iniciar() async {
    await _assinatura?.cancel();
    _assinatura = null;
    if (!mounted) return;
    setState(() => _erro = null);

    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) setState(() => _erro = 'A localização do celular está desligada.');
      return;
    }
    var permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }
    if (permissao == LocationPermission.denied || permissao == LocationPermission.deniedForever) {
      if (mounted) setState(() => _erro = 'Sem permissão de localização.');
      return;
    }
    if (!mounted) return;

    _assinatura = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
      ),
    ).listen(
      (pos) {
        if (!mounted) return;
        final atual = _melhor;
        if (atual == null || pos.accuracy < atual.accuracy) {
          setState(() => _melhor = pos);
          widget.aoMudar(pos);
        }
      },
      onError: (Object e) {
        if (mounted) setState(() => _erro = 'Falha no GPS: $e');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pos = _melhor;

    late final IconData icone;
    late final Color cor;
    late final String titulo;
    String? detalhe;

    if (pos != null) {
      final m = pos.accuracy;
      icone = Icons.gps_fixed;
      cor = m <= 10 ? Colors.green : (m <= 30 ? Colors.orange : Colors.red);
      titulo = 'Precisão: ±${m.toStringAsFixed(0)} m'
          '${m <= 10 ? ' (boa)' : (m <= 30 ? ' (razoável)' : ' (fraca)')}';
      detalhe = '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}'
          '${_erro == null ? '\nContinua melhorando enquanto esta tela estiver aberta.' : ''}';
    } else if (_erro != null) {
      icone = Icons.gps_off;
      cor = Colors.red;
      titulo = _erro!;
      detalhe = 'Você pode salvar mesmo assim (localização em branco).';
    } else {
      icone = Icons.gps_not_fixed;
      cor = Colors.blueGrey;
      titulo = 'Buscando sinal de GPS…';
      detalhe = 'Fique em céu aberto, longe de copas densas.';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (pos == null && _erro == null)
                  const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3))
                else
                  Icon(icone, color: cor, size: 28),
                const SizedBox(width: 12),
                Expanded(child: Text(titulo, style: tema.textTheme.titleMedium?.copyWith(color: cor))),
              ],
            ),
            if (detalhe != null) ...[
              const SizedBox(height: 6),
              Text(detalhe, style: tema.textTheme.bodyMedium),
            ],
            if (_erro != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _iniciar,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar de novo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: Geolocator.openLocationSettings,
                    icon: const Icon(Icons.settings),
                    label: const Text('Ligar localização'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
