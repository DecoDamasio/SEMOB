import 'package:http/http.dart' as http;

import '../models/operacao.dart';
import 'api.dart';

class OperacaoService {
  static const String baseUrl = apiUrl;

  final http.Client _client;

  /// Token da sessão; as rotas de dados exigem login.
  final String? token;

  OperacaoService({http.Client? client, this.token})
      : _client = client ?? http.Client();

  Future<DadosPainel> buscarPainel(FiltroPeriodo filtro) async {
    final filtroSerie = _filtroSerie(filtro);

    final (resumo, linhas, anomalias, falhas, serie, anomaliasDaSerie) = await (
      buscarResumo(filtro),
      buscarLinhas(filtro),
      buscarAnomalias(filtro),
      buscarFalhas(filtro),
      buscarSerie(filtroSerie),
      buscarAnomalias(filtroSerie),
    ).wait;

    return DadosPainel(
      periodo: filtro.periodo,
      resumo: resumo,
      linhas: linhas,
      anomalias: anomalias,
      falhas: falhas,
      serie: serie,
      anomaliasDaSerie: anomaliasDaSerie,
    );
  }

  /// Em períodos de um dia, a série usa os 7 dias até ele, para dar contexto.
  FiltroPeriodo _filtroSerie(FiltroPeriodo filtro) {
    if (filtro.periodo == Periodo.diario) return const FiltroPeriodo(Periodo.semanal);

    final fim = filtro.fim;
    if (filtro.personalizado && fim != null && filtro.inicio == fim) {
      return FiltroPeriodo.intervalo(DateTime(fim.year, fim.month, fim.day - 6), fim);
    }
    return filtro;
  }

  /// Primeiro e último dia com dados, para limitar o calendário.
  Future<LimitesDatas> buscarLimitesDatas() async {
    final json = await requisitarApi(_client, 'GET', '/api/datas', token: token);
    return LimitesDatas.fromJson(json as Map<String, dynamic>);
  }

  Future<ResumoOperacao> buscarResumo(FiltroPeriodo filtro) async {
    final json = await _get('/api/resumo', filtro);
    return ResumoOperacao.fromJson(json as Map<String, dynamic>);
  }

  Future<List<PontoSerie>> buscarSerie(FiltroPeriodo filtro) async {
    final json = await _get('/api/serie', filtro);
    return _lista(json, PontoSerie.fromJson);
  }

  Future<List<LinhaOperacao>> buscarLinhas(FiltroPeriodo filtro) async {
    final json = await _get('/api/linhas', filtro);
    return _lista(json, LinhaOperacao.fromJson);
  }

  Future<List<Anomalia>> buscarAnomalias(FiltroPeriodo filtro) async {
    final json = await _get('/api/anomalias', filtro);
    return _lista(json, Anomalia.fromJson);
  }

  Future<List<FalhaViagem>> buscarFalhas(FiltroPeriodo filtro) async {
    final json = await _get('/api/falhas', filtro);
    return _lista(json, FalhaViagem.fromJson);
  }

  List<T> _lista<T>(dynamic json, T Function(Map<String, dynamic>) converter) {
    return (json as List)
        .map((item) => converter(item as Map<String, dynamic>))
        .toList();
  }

  Future<dynamic> _get(String caminho, FiltroPeriodo filtro) {
    return requisitarApi(
      _client,
      'GET',
      caminho,
      token: token,
      query: filtro.query,
    );
  }
}
