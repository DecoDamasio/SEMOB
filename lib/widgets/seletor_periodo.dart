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
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: _botoes(),
    );
  }

  Widget _botoes() {
    final inicio = selecionado.inicio;
    final fim = selecionado.fim;
    final rotuloPersonalizado = inicio == null || fim == null
        ? Periodo.personalizado.rotulo
        : inicio == fim
            ? formatarDiaMes(fim)
            : '${formatarDiaMes(inicio)} – ${formatarDiaMes(fim)}';

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Cores.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final periodo in Periodo.prontos)
            _botao(
              rotulo: periodo.rotulo,
              ativo: periodo == selecionado.periodo,
              onTap: () => onSelecionar(periodo),
            ),
          _botao(
            rotulo: rotuloPersonalizado,
            icone: Icons.calendar_today_outlined,
            ativo: selecionado.personalizado,
            onTap: onPersonalizar,
            dica: 'Escolher datas',
          ),
        ],
      ),
    );
  }

  Widget _botao({
    required String rotulo,
    required bool ativo,
    required VoidCallback onTap,
    IconData? icone,
    String? dica,
  }) {
    final cor = ativo ? Colors.white : Cores.textoSecundario;

    final botao = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: ativo ? Cores.primaria : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icone != null) ...[
              Icon(icone, size: 14, color: cor),
              const SizedBox(width: 6),
            ],
            Text(
              rotulo,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                color: cor,
              ),
            ),
          ],
        ),
      ),
    );

    return dica == null ? botao : Tooltip(message: dica, child: botao);
  }
}
