import 'package:http/http.dart' as http;

import '../models/importacao.dart';
import 'api.dart';

/// Envio dos relatórios do Smart Report e atualização do painel.
class ImportacaoService {
  final http.Client _client;

  /// Token da sessão; todas as rotas de importação exigem login.
  final String? token;

  ImportacaoService({http.Client? client, this.token})
      : _client = client ?? http.Client();

  /// Relatórios já guardados no servidor, do mês mais recente para o mais antigo.
  Future<List<PastaRelatorios>> listarCarregados() async {
    final json = await requisitarApi(
      _client,
      'GET',
      '/api/importacao/arquivos',
      token: token,
    ) as Map<String, dynamic>;

    return (json['pastas'] as List)
        .map((item) => PastaRelatorios.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Confere os nomes antes do envio e diz para qual pasta cada arquivo vai.
  /// [mes] ("2026-08") vale para os relatórios sem data no nome.
  Future<List<VerificacaoArquivo>> verificar(List<String> nomes, String mes) async {
    final json = await requisitarApi(
      _client,
      'POST',
      '/api/importacao/verificar',
      token: token,
      corpo: {'arquivos': nomes, 'mes': mes},
    );

    return (json as List)
        .map((item) => VerificacaoArquivo.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Envia um arquivo. Um arquivo com o mesmo nome no mesmo mês é substituído.
  Future<void> enviar(String nome, List<int> conteudo, String mes) async {
    await requisitarApi(
      _client,
      'PUT',
      '/api/importacao/arquivos',
      token: token,
      query: {'nome': nome, 'mes': mes},
      bytes: conteudo,
    );
  }


  Future<ResumoImportacao> atualizarPainel() async {
    final json = await requisitarApi(
      _client,
      'POST',
      '/api/importacao/atualizar',
      token: token,
    );
    return ResumoImportacao.fromJson(json as Map<String, dynamic>);
  }

  /// Exclui um relatório do servidor. Depois chame [atualizarPainel] para o painel
  /// deixar de contar com ele.
  Future<void> excluir(String pasta, String tipo, String nome) async {
    await requisitarApi(
      _client,
      'DELETE',
      '/api/importacao/arquivos',
      token: token,
      query: {'pasta': pasta, 'tipo': tipo, 'nome': nome},
    );
  }
}
