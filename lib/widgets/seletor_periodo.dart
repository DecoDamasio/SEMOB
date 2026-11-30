import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../theme/tema.dart';
import '../utils/formatacao.dart';

class SeletorPeriodo extends StatelessWidget {
  final FiltroPeriodo selecionado;
  final ValueChanged<Periodo> onSelecionar;

  /// Abre o calendário para escolher um intervalo de datas.
  final VoidCallback onPersonalizar;

  const SeletorPeriodo({
    super.key,
    required this.selecionado,
    required this.onSelecionar,
    required this.onPersonalizar,
  });

  @override
  Widget build(BuildContext context) {
    // Celular: em vez de encolher o texto, os quatro períodos dividem a largura
    // e o "Personalizado" ganha uma linha própria.
    if (MediaQuery.sizeOf(context).width < 600) {
      return SizedBox(
        width: double.infinity,
        child: _moldura(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (final periodo in Periodo.prontos)
                    Expanded(child: _botaoPeriodo(periodo, compacto: true)),
                ],
              ),
              const SizedBox(height: Espaco.xs),
              _botaoPersonalizado(compacto: true),
            ],
          ),
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: _moldura(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final periodo in Periodo.prontos) _botaoPeriodo(periodo),
            _botaoPersonalizado(),
          ],
        ),
      ),
    );
  }

  Widget _moldura(Widget child) {
    return Container(
      padding: const EdgeInsets.all(Espaco.xs),
      decoration: BoxDecoration(
        color: Cores.superficie,
        borderRadius: BorderRadius.circular(Raio.controle + 2),
        border: Border.all(color: Cores.borda),
      ),
      child: child,
    );
  }

  Widget _botaoPeriodo(Periodo periodo, {bool compacto = false}) {
    return _botao(
      rotulo: periodo.rotulo,
      ativo: periodo == selecionado.periodo,
      onTap: () => onSelecionar(periodo),
      compacto: compacto,
    );
  }

  Widget _botaoPersonalizado({bool compacto = false}) {
    final inicio = selecionado.inicio;
    final fim = selecionado.fim;
    final rotuloPersonalizado = inicio == null || fim == null
        ? Periodo.personalizado.rotulo
        : inicio == fim
            ? formatarDiaMes(fim)
            : '${formatarDiaMes(inicio)} – ${formatarDiaMes(fim)}';

    return _botao(
      rotulo: rotuloPersonalizado,
      icone: Icons.calendar_today_outlined,
      ativo: selecionado.personalizado,
      onTap: onPersonalizar,
      dica: 'Escolher datas',
      compacto: compacto,
    );
  }

  Widget _botao({
    required String rotulo,
    required bool ativo,
    required VoidCallback onTap,
    IconData? icone,
    String? dica,
    bool compacto = false,
  }) {
    final cor = ativo ? Colors.white : Cores.textoSecundario;
    final texto = Text(
      rotulo,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        fontWeight: ativo ? FontWeight.w600 : FontWeight.w500,
        color: cor,
      ),
    );

    final botao = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(
          horizontal: compacto ? Espaco.xs : 14,
          vertical: Espaco.sm,
        ),
        decoration: BoxDecoration(
          color: ativo ? Cores.primaria : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icone != null) ...[
              Icon(icone, size: 14, color: cor),
              const SizedBox(width: 6),
            ],
            // Flexible só no celular, onde a largura é limitada.
            compacto ? Flexible(child: texto) : texto,
          ],
        ),
      ),
    );

    return dica == null ? botao : Tooltip(message: dica, child: botao);
  }
}
