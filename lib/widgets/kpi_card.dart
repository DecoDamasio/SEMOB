import 'package:flutter/material.dart';

import '../theme/tema.dart';
import '../utils/formatacao.dart';

class KpiCard extends StatelessWidget {
  final String titulo;
  final String valor;
  final IconData icone;
  final Color corIcone;

  /// Variação relativa ao período anterior (0.032 = +3,2%).
  final double? variacao;

  /// Texto exibido no lugar da variação.
  final String? descricao;

  /// Mostra a variação em pontos percentuais em vez de %.
  final bool variacaoEmPontos;

  const KpiCard({
    super.key,
    required this.titulo,
    required this.valor,
    required this.icone,
    this.corIcone = Cores.serie1,
    this.variacao,
    this.descricao,
    this.variacaoEmPontos = false,
  });

  @override
  Widget build(BuildContext context) {
    // Celular (duas colunas de cartões): sem ícone, para o rótulo caber.
    final estreito = MediaQuery.sizeOf(context).width < 480;

    return Container(
      padding: EdgeInsets.all(estreito ? Espaco.lg : 20),
      decoration: decoracaoCartao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(titulo, style: Estilos.rotuloKpi)),
              if (!estreito) ...[
                const SizedBox(width: Espaco.sm),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: corIcone.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(Raio.controle),
                  ),
                  child: Icon(icone, size: 18, color: corIcone),
                ),
              ],
            ],
          ),
          const SizedBox(height: Espaco.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // maxLines: 1 também no cálculo da altura (senão "63.081 km" conta como duas linhas).
            child: Text(valor, maxLines: 1, softWrap: false, style: Estilos.valorKpi),
          ),
          const SizedBox(height: Espaco.sm),
          _rodape(),
        ],
      ),
    );
  }

  Widget _rodape() {
    if (variacao == null) {
      return Text(
        descricao ?? 'sem dados do período anterior',
        style: Estilos.rodapeKpi,
      );
    }

    final texto = variacaoEmPontos
        ? '${formatarDecimal((variacao! * 100).abs())} p.p.'
        : formatarPercentual(variacao!.abs());

    // Variação que arredonda para zero ("0,0%") aparece neutra, sem seta de queda.
    final estavel = (variacao! * 100).abs() < 0.05;
    final subiu = variacao! >= 0;
    final cor = estavel
        ? Cores.textoSecundario
        : subiu
            ? Cores.sucesso
            : Cores.critico;
    final icone = estavel
        ? Icons.east
        : subiu
            ? Icons.north_east
            : Icons.south_east;

    // Wrap: em cartões estreitos o "vs. período anterior" desce para a linha de baixo.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Espaco.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 14, color: cor),
            const SizedBox(width: 2),
            Text(
              texto,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: cor,
                fontFeatures: algarismosTabulares,
              ),
            ),
          ],
        ),
        const Text('vs. período anterior', style: Estilos.rodapeKpi),
      ],
    );
  }
}

/// Distribui os cards em colunas iguais conforme a largura disponível.
/// Cards da mesma linha ficam com a mesma altura.
class GradeKpis extends StatelessWidget {
  final List<Widget> cards;

  const GradeKpis({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    const espaco = Espaco.lg;

    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth;
        final colunas = largura >= 1000
            ? cards.length
            : largura >= 640
            ? (cards.length / 2).ceil()
            : largura >= 340
            ? 2
            : 1;
        final espacoLinha = largura < 640 ? Espaco.md : espaco;

        final linhas = <Widget>[];
        for (var i = 0; i < cards.length; i += colunas) {
          final daLinha = cards.sublist(
            i,
            (i + colunas).clamp(0, cards.length),
          );
          linhas.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // A última linha, se incompleta, divide a largura entre os cards que sobram.
                  for (var j = 0; j < daLinha.length; j++) ...[
                    if (j > 0) SizedBox(width: espacoLinha),
                    Expanded(child: daLinha[j]),
                  ],
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < linhas.length; i++) ...[
              if (i > 0) SizedBox(height: espacoLinha),
              linhas[i],
            ],
          ],
        );
      },
    );
  }
}

/// Cartão branco padrão: borda fina e uma sombra quase imperceptível.
final decoracaoCartao = BoxDecoration(
  color: Cores.superficie,
  borderRadius: BorderRadius.circular(Raio.cartao),
  border: Border.all(color: Cores.borda),
  boxShadow: const [
    BoxShadow(color: Color(0x080F1F33), blurRadius: 6, offset: Offset(0, 1)),
  ],
);
