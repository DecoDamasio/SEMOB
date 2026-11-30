import 'package:flutter/material.dart';

import '../theme/tema.dart';
import 'kpi_card.dart';

/// Cartão branco com título e subtítulo, usado por gráficos e tabelas.
class Painel extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final Widget? acao;
  final Widget child;

  /// Remove o espaçamento lateral do conteúdo (tabelas encostam na borda).
  final bool conteudoSemMargem;

  const Painel({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.acao,
    required this.child,
    this.conteudoSemMargem = false,
  });

  @override
  Widget build(BuildContext context) {
    // Respiro interno: 20 no computador, 16 no celular.
    final interno = MediaQuery.sizeOf(context).width < 600 ? Espaco.lg : 20.0;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: decoracaoCartao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(interno, 18, interno, Espaco.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: Estilos.tituloPainel),
                      if (subtitulo != null) ...[
                        const SizedBox(height: Espaco.xs),
                        Text(subtitulo!, style: Estilos.subtituloPainel),
                      ],
                    ],
                  ),
                ),
                if (acao != null) ...[
                  const SizedBox(width: Espaco.md),
                  acao!,
                ],
              ],
            ),
          ),
          Padding(
            padding: conteudoSemMargem
                ? EdgeInsets.zero
                : EdgeInsets.fromLTRB(interno, 0, interno, interno),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Painel principal (2/3) ao lado de um painel lateral (1/3); empilha em telas estreitas.
class LinhaPaineis extends StatelessWidget {
  final Widget principal;
  final Widget lateral;

  const LinhaPaineis({
    super.key,
    required this.principal,
    required this.lateral,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              principal,
              const SizedBox(height: Espaco.lg),
              lateral,
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: principal),
              const SizedBox(width: Espaco.lg),
              Expanded(child: lateral),
            ],
          ),
        );
      },
    );
  }
}

/// Mensagem para quando não há o que mostrar.
class EstadoVazio extends StatelessWidget {
  final IconData icone;
  final String texto;

  const EstadoVazio({
    super.key,
    required this.icone,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: Espaco.xxl,
        horizontal: Espaco.lg,
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Cores.fundo,
              shape: BoxShape.circle,
            ),
            child: Icon(icone, color: Cores.textoMudo, size: 22),
          ),
          const SizedBox(height: Espaco.md),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Cores.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}
