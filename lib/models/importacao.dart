/// Meses por extenso, iguais aos nomes das pastas em dados/ (ex.: Agosto_2026).
const nomesMeses = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

/// "2026-08" -> "Agosto/2026".
String mesPorExtenso(String mes) {
  final partes = mes.split('-');
  return '${nomesMeses[int.parse(partes[1]) - 1]}/${partes[0]}';
}

/// "2026-08" a partir de uma data.
String chaveMes(DateTime data) => '${data.year}-${data.month.toString().padLeft(2, '0')}';

/// Resposta de POST /api/importacao/verificar para um arquivo escolhido.
class VerificacaoArquivo {
  final String nome;

  /// Mensagem quando o arquivo não pode ser enviado.
  final String? erro;

  /// Tipo de relatório reconhecido pelo nome, ex.: "Resumo por linha".
  final String? relatorio;

  /// Mês de destino ("2026-08") e pasta Mensal/Quinzenal.
  final String? mes;
  final String? tipo;

  /// O mês veio do nome do arquivo (senão, do mês escolhido na tela).
  final bool mesDoNome;

  /// Já existe um arquivo com o mesmo nome nessa pasta.
  final bool substitui;

  const VerificacaoArquivo({
    required this.nome,
    this.erro,
    this.relatorio,
    this.mes,
    this.tipo,
    this.mesDoNome = false,
    this.substitui = false,
  });

  bool get valido => erro == null;

  factory VerificacaoArquivo.fromJson(Map<String, dynamic> json) {
    return VerificacaoArquivo(
      nome: json['nome'] as String,
      erro: json['erro'] as String?,
      relatorio: json['relatorio'] as String?,
      mes: json['mes'] as String?,
      tipo: json['tipo'] as String?,
      mesDoNome: json['mesDoNome'] as bool? ?? false,
      substitui: json['substitui'] as bool? ?? false,
    );
  }
}

/// Resumo devolvido por POST /api/importacao/atualizar.
class ResumoImportacao {
  /// Quantidade de arquivos lidos por tipo de relatório.
  final Map<String, int> arquivos;
  final int dias;
  final DateTime? inicio;
  final DateTime? fim;
  final int diasSemPassageiros;

  /// Arquivos com nome desconhecido, deixados de fora.
  final List<String> desconhecidos;

  /// Valores diferentes entre relatórios para o mesmo dia (vale o último lido).
  final int conflitos;

  const ResumoImportacao({
    required this.arquivos,
    required this.dias,
    this.inicio,
    this.fim,
    this.diasSemPassageiros = 0,
    this.desconhecidos = const [],
    this.conflitos = 0,
  });

  factory ResumoImportacao.fromJson(Map<String, dynamic> json) {
    DateTime? data(Object? texto) => texto == null ? null : DateTime.parse(texto as String);

    return ResumoImportacao(
      arquivos: (json['arquivos'] as Map<String, dynamic>)
          .map((nome, total) => MapEntry(nome, (total as num).toInt())),
      dias: (json['dias'] as num).toInt(),
      inicio: data(json['inicio']),
      fim: data(json['fim']),
      diasSemPassageiros: (json['diasSemPassageiros'] as num?)?.toInt() ?? 0,
      desconhecidos: (json['desconhecidos'] as List? ?? []).cast<String>(),
      conflitos: (json['conflitos'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Um relatório já guardado no servidor.
class ArquivoCarregado {
  final String nome;
  final String relatorio;
  final int tamanho;
  final DateTime modificadoEm;

  const ArquivoCarregado({
    required this.nome,
    required this.relatorio,
    required this.tamanho,
    required this.modificadoEm,
  });

  factory ArquivoCarregado.fromJson(Map<String, dynamic> json) {
    return ArquivoCarregado(
      nome: json['nome'] as String,
      relatorio: json['relatorio'] as String,
      tamanho: (json['tamanho'] as num).toInt(),
      modificadoEm: DateTime.parse(json['modificadoEm'] as String).toLocal(),
    );
  }
}

/// Uma pasta de dados/, ex.: Agosto_2026/Mensal.
class PastaRelatorios {
  final String pasta;

  /// "2026-08"; null se o nome da pasta fugir do padrão Mês_Ano.
  final String? mes;
  final String tipo;
  final List<ArquivoCarregado> arquivos;

  const PastaRelatorios({
    required this.pasta,
    required this.mes,
    required this.tipo,
    required this.arquivos,
  });

  String get titulo => '${mes == null ? pasta : mesPorExtenso(mes!)} · $tipo';

  factory PastaRelatorios.fromJson(Map<String, dynamic> json) {
    return PastaRelatorios(
      pasta: json['pasta'] as String,
      mes: json['mes'] as String?,
      tipo: json['tipo'] as String,
      arquivos: (json['arquivos'] as List)
          .map((item) => ArquivoCarregado.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
