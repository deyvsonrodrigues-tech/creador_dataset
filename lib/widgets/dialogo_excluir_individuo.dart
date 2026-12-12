// Confirmação e exclusão de um indivíduo inteiro (usada pela lista e pela
// tela do indivíduo).

import 'package:flutter/material.dart';

import '../modelos.dart';
import '../servicos/repositorio.dart';
import '../util.dart';

/// Pergunta se pode excluir [ind] e, se o usuário confirmar, apaga as fotos,
/// os metadados e a pasta. Mostra o aviso de sucesso ou de erro.
/// Devolve true se o indivíduo foi excluído.
Future<bool> excluirIndividuoComConfirmacao(BuildContext context, Individuo ind) async {
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Excluir indivíduo?'),
      content: Text(textoExcluirIndividuo(ind.codigo, ind.apelido, ind.fotos.length)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Excluir'),
        ),
      ],
    ),
  );
  if (confirmado != true || !context.mounted) return false;

  final mensageiro = ScaffoldMessenger.of(context);
  try {
    await Repositorio.instancia.excluirIndividuo(ind);
    mensageiro.showSnackBar(const SnackBar(content: Text('Indivíduo excluído')));
    return true;
  } catch (e) {
    mensageiro.showSnackBar(SnackBar(content: Text('Erro ao excluir: $e')));
    return false;
  }
}
