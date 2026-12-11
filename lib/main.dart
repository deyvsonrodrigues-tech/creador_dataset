// Coletor de Plantas — ponto de entrada.
//
// Fluxo: Permissões → Lista de indivíduos → (Novo indivíduo | Detalhes) → Câmera

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'servicos/permissoes.dart';
import 'servicos/repositorio.dart';
import 'telas/tela_lista.dart';
import 'telas/tela_permissoes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Interface sempre em retrato (as fotos em paisagem continuam saindo certas).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  var pronto = false;
  try {
    if (await Permissoes.essenciaisOk()) {
      await Repositorio.instancia.iniciar();
      pronto = true;
    }
  } catch (_) {
    pronto = false; // cai na tela de permissões, que tenta de novo
  }
  runApp(ColetorApp(pronto: pronto));
}

class ColetorApp extends StatelessWidget {
  const ColetorApp({super.key, required this.pronto});

  /// true se as permissões essenciais já foram dadas e a pasta foi aberta.
  final bool pronto;

  @override
  Widget build(BuildContext context) {
    final esquema = ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32));
    return MaterialApp(
      title: 'Coletor de Plantas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: esquema,
        useMaterial3: true,
        // Botões grandes, fáceis de acertar com o polegar no campo.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            // Só a altura mínima; botões que devem ocupar a largura toda são
            // embrulhados em SizedBox(width: double.infinity).
            minimumSize: const Size(64, 56),
            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      home: pronto ? const TelaLista() : const TelaPermissoes(),
    );
  }
}
