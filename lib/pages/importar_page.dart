import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/importacao.dart';
import '../services/api.dart';
import '../services/importacao_service.dart';
import '../theme/tema.dart';
import '../widgets/painel.dart';
import '../widgets/selos.dart';
import '../widgets/tabela.dart';

final _data = DateFormat('dd/MM/yyyy');
final _dataHora = DateFormat('dd/MM/yyyy HH:mm');

enum _Situacao { aguardando, enviando, enviado, falhou }

class _Escolhido {
  final PlatformFile arquivo;
  VerificacaoArquivo? verificacao;
  _Situacao situacao = _Situacao.aguardando;
  String? erroEnvio;

  _Escolhido(this.arquivo);

  String get nome => arquivo.name;
  bool get podeEnviar => verificacao?.valido ?? false;
}

/// Aba "Atualizar dados": envia os relatórios do Smart Report e atualiza o painel,
/// sem precisar abrir a pasta dados/ no servidor.
class ImportarPage extends StatefulWidget {
  final ImportacaoService service;

  /// Chamado depois de uma importação bem-sucedida, para o painel buscar os dados novos.
  final VoidCallback? onImportado;

  const ImportarPage({super.key, required this.service, this.onImportado});

  @override
  State<ImportarPage> createState() => _ImportarPageState();
}

class _ImportarPageState extends State<ImportarPage> {
  var _escolhidos = <_Escolhido>[];

  /// Relatório sendo excluído ("pasta/tipo/nome"). Um por vez: cada exclusão recalcula o painel.
  String? _excluindo;

  String _mes = chaveMes(DateTime(DateTime.now().year, DateTime.now().month - 1));

  bool _verificando = false;
  bool _enviando = false;
  String? _etapa;
  double? _progresso;

  ResumoImportacao? _resultado;
  int _enviadosNoUltimoEnvio = 0;
  String? _erroGeral;

  List<PastaRelatorios>? _carregados;
  Object? _erroCarregados;

  @override
  void initState() {
    super.initState();
    _carregarLista();
  }

  Future<void> _carregarLista() async {
    try {
      final pastas = await widget.service.listarCarregados();
      if (!mounted) return;
      setState(() {
        _carregados = pastas;
        _erroCarregados = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erroCarregados = e);
    }
  }

  Future<void> _selecionarArquivos() async {
    final List<PlatformFile> arquivos;
    try {
      arquivos = await FilePicker.pickFiles(
        dialogTitle: 'Escolha os relatórios do Smart Report',
        type: FileType.custom,
        allowedExtensions: const ['html'],
      );
    } catch (e) {
      _avisarErro('Não foi possível abrir a seleção de arquivos: $e');
      return;
    }
    if (arquivos.isEmpty) return;

    // Mesmo nome escolhido duas vezes: fica o último.
    final porNome = {for (final arquivo in arquivos) arquivo.name: _Escolhido(arquivo)};
    setState(() {
      _escolhidos = porNome.values.toList();
      _resultado = null;
      _erroGeral = null;
    });
    await _verificar();
  }

  /// Pergunta ao servidor se cada arquivo é reconhecido e para qual mês vai.
  Future<void> _verificar() async {
    if (_escolhidos.isEmpty) return;
    setState(() => _verificando = true);

    try {
      final resultado = await widget.service.verificar(
        [for (final escolhido in _escolhidos) escolhido.nome],
        _mes,
      );
      if (!mounted) return;
      // Pelo nome: a lista pode ter mudado enquanto o servidor respondia.
      final porNome = {for (final verificacao in resultado) verificacao.nome: verificacao};
      setState(() {
        for (final escolhido in _escolhidos) {
          escolhido
            ..verificacao = porNome[escolhido.nome]
            ..situacao = _Situacao.aguardando
            ..erroEnvio = null;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _erroGeral = _mensagem(e));
    } finally {
      if (mounted) setState(() => _verificando = false);
    }
  }

  Future<void> _enviar() async {
    final paraEnviar = _escolhidos.where((e) => e.podeEnviar).toList();
    if (paraEnviar.isEmpty) return;

    setState(() {
      _enviando = true;
      _resultado = null;
      _erroGeral = null;
      _progresso = 0;
    });

    var enviados = 0;
    for (final (i, escolhido) in paraEnviar.indexed) {
      setState(() {
        escolhido.situacao = _Situacao.enviando;
        _etapa = 'Enviando ${i + 1} de ${paraEnviar.length}: ${escolhido.nome}';
      });
      try {
        final conteudo = await escolhido.arquivo.readAsBytes();
        await widget.service.enviar(escolhido.nome, conteudo, _mes);
        escolhido.situacao = _Situacao.enviado;
        enviados++;
      } catch (e) {
        escolhido
          ..situacao = _Situacao.falhou
          ..erroEnvio = _mensagem(e);
      }
      if (!mounted) return;
      setState(() => _progresso = (i + 1) / (paraEnviar.length + 1));
    }

    if (enviados > 0) {
      setState(() {
        _etapa = 'Atualizando o painel com os relatórios novos...';
      });
      try {
        final resumo = await widget.service.atualizarPainel();
        if (!mounted) return;
        setState(() {
          _resultado = resumo;
          _enviadosNoUltimoEnvio = enviados;
        });
        widget.onImportado?.call();
      } catch (e) {
        if (mounted) {
          setState(() {
            _erroGeral = 'Os arquivos foram enviados, mas o painel não foi atualizado: ${_mensagem(e)}';
          });
        }
      }
    } else {
      _erroGeral = 'Nenhum arquivo foi enviado. Veja o motivo ao lado de cada arquivo.';
    }

    if (!mounted) return;
    setState(() {
      _enviando = false;
      _etapa = null;
      _progresso = null;
    });
    _carregarLista();
  }

  /// Pede confirmação, exclui o relatório no servidor e recalcula o painel sem ele.
  Future<void> _excluir(PastaRelatorios pasta, String nomeArquivo) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir relatório?'),
        content: Text(
          '"$nomeArquivo" será removido de ${pasta.titulo} e o painel '
          'será recalculado sem ele. Essa ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Cores.critico),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;

    setState(() => _excluindo = _chave(pasta, nomeArquivo));
    try {
      await widget.service.excluir(pasta.pasta, pasta.tipo, nomeArquivo);
      try {
        await widget.service.atualizarPainel();
        widget.onImportado?.call();
        _avisar('Relatório excluído e painel atualizado.');
      } catch (e) {
        _avisarErro('O relatório foi excluído, mas o painel não foi atualizado: ${_mensagem(e)}');
      }
    } catch (e) {
      _avisarErro('Não foi possível excluir: ${_mensagem(e)}');
    }

    // Recarrega antes de tirar o indicador, para a linha excluída não voltar a piscar.
    await _carregarLista();
    if (mounted) setState(() => _excluindo = null);
  }

  String _chave(PastaRelatorios pasta, String nomeArquivo) =>
      '${pasta.pasta}/${pasta.tipo}/$nomeArquivo';

  String _mensagem(Object erro) => erro is ApiException ? erro.mensagem : 'Erro: $erro';

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  void _avisarErro(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: Cores.critico, content: Text(texto)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _painelEnvio(),
        const SizedBox(height: 16),
        _painelCarregados(),
      ],
    );
  }

  // ---------------------------------------------------------------- envio

  Widget _painelEnvio() {
    final validos = _escolhidos.where((e) => e.podeEnviar).length;
    final comProblema = _escolhidos.length - validos;
    final ocupado = _enviando || _verificando;

    return Painel(
      titulo: 'Enviar relatórios',
      subtitulo: 'Relatórios do Smart Report salvos como página (.html)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '1. Clique em "Selecionar arquivos" e escolha um ou mais relatórios.\n'
            '2. Confira o mês. Ele só é usado nos relatórios sem data no nome '
            '(Passageiros e Saldos); os demais já trazem o mês no nome.\n'
            '3. Clique em "Enviar e atualizar painel". Um relatório com o mesmo nome '
            'no mesmo mês substitui o anterior.',
            style: TextStyle(fontSize: 12.5, height: 1.5, color: Cores.textoSecundario),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: ocupado ? null : _selecionarArquivos,
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('Selecionar arquivos'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
              _seletorMes(enabled: !ocupado),
            ],
          ),
          const SizedBox(height: 16),
          _listaEscolhidos(),
          if (_escolhidos.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: ocupado || validos == 0 ? null : _enviar,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: const Text('Enviar e atualizar painel'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Cores.primaria,
                    minimumSize: const Size(0, 44),
                  ),
                ),
                if (comProblema > 0 && !_enviando)
                  Text(
                    comProblema == 1
                        ? '1 arquivo com problema não será enviado.'
                        : '$comProblema arquivos com problema não serão enviados.',
                    style: const TextStyle(fontSize: 12.5, color: Cores.alerta),
                  ),
              ],
            ),
          ],
          if (_enviando) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progresso, color: Cores.primaria),
            const SizedBox(height: 6),
            Text(_etapa ?? '', style: Estilos.celula),
          ],
          if (_resultado != null) ...[
            const SizedBox(height: 16),
            _mensagemResultado(_resultado!),
          ],
          if (_erroGeral != null) ...[
            const SizedBox(height: 16),
            _caixa(
              cor: Cores.critico,
              fundo: Cores.criticoFundo,
              icone: Icons.error_outline,
              titulo: 'Não foi possível concluir',
              linhas: [_erroGeral!],
            ),
          ],
        ],
      ),
    );
  }

  Widget _seletorMes({required bool enabled}) {
    final partes = _mes.split('-');
    final ano = int.parse(partes[0]);
    final mes = int.parse(partes[1]);
    final anoAtual = DateTime.now().year;
    final anos = {for (var a = anoAtual - 3; a <= anoAtual; a++) a, ano}.toList()..sort();

    void escolher(int novoAno, int novoMes) {
      setState(() => _mes = '$novoAno-${novoMes.toString().padLeft(2, '0')}');
      _verificar();
    }

    Widget caixa<T>(T valor, List<DropdownMenuItem<T>> itens, ValueChanged<T> aoMudar) {
      return Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Cores.borda),
          borderRadius: BorderRadius.circular(8),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: valor,
            borderRadius: BorderRadius.circular(8),
            style: const TextStyle(fontSize: 13, color: Cores.texto),
            items: itens,
            onChanged: enabled ? (novo) => aoMudar(novo as T) : null,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('Mês dos relatórios:', style: Estilos.celulaDestaque),
        caixa<int>(
          mes,
          [
            for (final (i, nome) in nomesMeses.indexed)
              DropdownMenuItem(value: i + 1, child: Text(nome)),
          ],
          (novo) => escolher(ano, novo),
        ),
        caixa<int>(
          ano,
          [for (final a in anos) DropdownMenuItem(value: a, child: Text('$a'))],
          (novo) => escolher(novo, mes),
        ),
      ],
    );
  }

  Widget _listaEscolhidos() {
    if (_escolhidos.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: Cores.grade),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const EstadoVazio(
          icone: Icons.upload_file_outlined,
          texto: 'Nenhum arquivo selecionado',
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Cores.grade),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          for (final (i, escolhido) in _escolhidos.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : const Border(top: BorderSide(color: Cores.grade)),
              ),
              child: _linhaEscolhido(escolhido),
            ),
        ],
      ),
    );
  }

  Widget _linhaEscolhido(_Escolhido escolhido) {
    final verificacao = escolhido.verificacao;

    final (IconData icone, Color cor, String detalhe) = switch (escolhido.situacao) {
      _Situacao.enviando => (Icons.cloud_upload_outlined, Cores.info, 'Enviando...'),
      _Situacao.enviado => (Icons.check_circle, Cores.sucesso, 'Enviado'),
      _Situacao.falhou => (Icons.error, Cores.critico, escolhido.erroEnvio ?? 'Falhou'),
      _Situacao.aguardando when verificacao == null => (
          Icons.hourglass_empty,
          Cores.textoMudo,
          'Conferindo o arquivo...',
        ),
      _Situacao.aguardando when !verificacao!.valido => (
          Icons.error_outline,
          Cores.critico,
          verificacao.erro!,
        ),
      _Situacao.aguardando => (
          verificacao!.substitui ? Icons.published_with_changes : Icons.check_circle_outline,
          verificacao.substitui ? Cores.alerta : Cores.sucesso,
          [
            verificacao.relatorio,
            'vai para ${mesPorExtenso(verificacao.mes!)} · ${verificacao.tipo}',
            if (!verificacao.mesDoNome) 'mês escolhido na tela',
            if (verificacao.substitui) 'substitui o arquivo já carregado',
          ].join(' · '),
        ),
    };

    return Row(
      children: [
        Icon(icone, size: 20, color: cor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(escolhido.nome, style: Estilos.celulaDestaque),
              const SizedBox(height: 2),
              Text(
                detalhe,
                style: TextStyle(
                  fontSize: 12,
                  color: cor == Cores.critico ? Cores.critico : Cores.textoSecundario,
                ),
              ),
            ],
          ),
        ),
        if (!_enviando)
          IconButton(
            tooltip: 'Tirar da lista',
            icon: const Icon(Icons.close, size: 18, color: Cores.textoMudo),
            onPressed: () => setState(() => _escolhidos.remove(escolhido)),
          ),
      ],
    );
  }

  Widget _mensagemResultado(ResumoImportacao resumo) {
    final inicio = resumo.inicio;
    final fim = resumo.fim;

    return _caixa(
      cor: Cores.sucesso,
      fundo: Cores.sucessoFundo,
      icone: Icons.check_circle_outline,
      titulo: 'Painel atualizado',
      linhas: [
        _enviadosNoUltimoEnvio == 1
            ? '1 arquivo enviado.'
            : '$_enviadosNoUltimoEnvio arquivos enviados.',
        inicio == null || fim == null
            ? 'Nenhum dia com dados foi encontrado nos relatórios.'
            : '${resumo.dias} dias importados, de ${_data.format(inicio)} a ${_data.format(fim)}.',
        if (resumo.diasSemPassageiros > 0)
          'Atenção: ${resumo.diasSemPassageiros} dia(s) ainda sem dados de passageiros.',
        if (resumo.conflitos > 0)
          'Atenção: ${resumo.conflitos} valor(es) diferentes entre relatórios do mesmo dia '
              '(valeu o relatório lido por último).',
        if (resumo.desconhecidos.isNotEmpty)
          'Arquivos não reconhecidos, deixados de fora: ${resumo.desconhecidos.join(', ')}.',
      ],
    );
  }

  Widget _caixa({
    required Color cor,
    required Color fundo,
    required IconData icone,
    required String titulo,
    required List<String> linhas,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: cor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: TextStyle(fontWeight: FontWeight.w700, color: cor)),
                const SizedBox(height: 4),
                for (final linha in linhas)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(linha, style: const TextStyle(fontSize: 12.5, color: Cores.texto)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- já carregados

  Widget _painelCarregados() {
    final pastas = _carregados;
    final total = pastas?.fold<int>(0, (soma, pasta) => soma + pasta.arquivos.length) ?? 0;

    final Widget conteudo;
    if (pastas == null && _erroCarregados != null) {
      conteudo = Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _mensagem(_erroCarregados!),
              style: const TextStyle(fontSize: 12.5, color: Cores.critico),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() => _erroCarregados = null);
                _carregarLista();
              },
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    } else if (pastas == null) {
      conteudo = const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (pastas.isEmpty) {
      conteudo = const EstadoVazio(
        icone: Icons.folder_off_outlined,
        texto: 'Nenhum relatório carregado ainda',
      );
    } else {
      conteudo = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final pasta in pastas) _grupo(pasta)],
      );
    }

    return Painel(
      titulo: 'Relatórios já carregados',
      subtitulo: 'Arquivos que alimentam o painel, por mês',
      conteudoSemMargem: true,
      acao: total == 0
          ? null
          : SeloContador(
              texto: total == 1 ? '1 arquivo' : '$total arquivos',
              cor: Cores.primaria,
              fundo: Cores.infoFundo,
            ),
      child: conteudo,
    );
  }

  Widget _grupo(PastaRelatorios pasta) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Cores.grade)),
          ),
          child: Text(pasta.titulo, style: Estilos.tituloPainel),
        ),
        Tabela(
          larguraMinima: 640,
          colunas: const [
            ColunaTabela('Arquivo', flex: 4),
            ColunaTabela('Conteúdo', flex: 4),
            ColunaTabela('Atualizado em', flex: 2, alinharDireita: true),
            ColunaTabela('', flex: 1, alinharDireita: true),
          ],
          linhas: [
            for (final arquivo in pasta.arquivos)
              [
                Text(arquivo.nome, overflow: TextOverflow.ellipsis, style: Estilos.celulaDestaque),
                Text(arquivo.relatorio, overflow: TextOverflow.ellipsis, style: Estilos.celula),
                Text(_dataHora.format(arquivo.modificadoEm), style: Estilos.celula),
                Align(
                  alignment: Alignment.centerRight,
                  child: _excluindo == _chave(pasta, arquivo.nome)
                      ? const Padding(
                          padding: EdgeInsets.only(right: 15),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Excluir relatório',
                          color: Cores.critico,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: _enviando || _excluindo != null
                              ? null
                              : () => _excluir(pasta, arquivo.nome),
                        ),
                ),
              ],
          ],
        ),
      ],
    );
  }
}
