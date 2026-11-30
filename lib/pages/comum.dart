import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../utils/formatacao.dart';
import '../widgets/painel.dart';

List<String> rotulosEixo(List<PontoSerie> serie) {
  return serie
      .map(
        (ponto) => serie.length <= 7
            ? formatarDiaSemana(ponto.data)
            : formatarDiaMes(ponto.data),
      )
      .toList();
}

List<String> rotulosDica(List<PontoSerie> serie) {
  return serie
      .map((ponto) =>
          '${formatarDiaSemana(ponto.data)}, ${formatarDiaMes(ponto.data)}')
      .toList();
}


String subtituloSerie(DadosPainel dados, String texto) {
  return dados.serieAmpliada ? '$texto · últimos 7 dias' : texto;
}


const semDadosDePassageiros = EstadoVazio(
  icone: Icons.info_outline,
  texto: 'Sem dados de passageiros para este período nos relatórios.',
);
