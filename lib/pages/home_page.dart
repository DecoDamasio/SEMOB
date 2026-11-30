import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../models/usuario.dart';
import '../services/api.dart';
import '../services/auth_service.dart';
import '../services/importacao_service.dart';
import '../services/operacao_service.dart';
import '../theme/tema.dart';
import '../utils/formatacao.dart';
import '../widgets/app_header.dart';
import '../widgets/seletor_periodo.dart';
import 'anomalias_page.dart';
import 'financas_page.dart';
import 'importar_page.dart';
import 'operacoes_page.dart';
import 'passagens_page.dart';
import 'usuarios_page.dart';
import 'visao_geral_page.dart';

class _Aba {
  final String rotulo;
  final IconData icone;
  final String subtitulo;

  /// Perfis que veem a aba.
  final Set<Perfil> perfis;

  /// Conteúdo a partir dos dados do período. Null nas abas Usuários e
  /// Atualizar dados, que não dependem do período.
  final Widget Function(DadosPainel dados)? construir;

  const _Aba(this.rotulo, this.icone, this.subtitulo, this.perfis, this.construir);
}

const _todos = {Perfil.gestor, Perfil.operacoes, Perfil.financeiro};
const _operacoes = {Perfil.gestor, Perfil.operacoes};
const _financeiro = {Perfil.gestor, Perfil.financeiro};

final _abas = [
  _Aba(
    'Visão geral',
    Icons.grid_view_outlined,
    'Resumo consolidado da operação municipal',
    _todos,
    (dados) => VisaoGeralPage(dados: dados),
  ),
  _Aba(
    'Passagens',
    Icons.person_outline,
    'Fluxo, perfil e demanda de passageiros',
    _financeiro,
    (dados) => PassagensPage(dados: dados),
  ),
  _Aba(
    'Operações',
    Icons.directions_bus_outlined,
    'Quilometragem, viagens e desempenho das linhas',
    _operacoes,
    (dados) => OperacoesPage(dados: dados),
  ),
  _Aba(
    'Anomalias',
    Icons.warning_amber_outlined,
    'Desvios detectados automaticamente nos dados da operação',
    _operacoes,
    (dados) => AnomaliasPage(dados: dados),
  ),
  _Aba(
    'Finanças',
    Icons.payments_outlined,
    'Receita tarifária e desempenho financeiro',
    _financeiro,
    (dados) => FinancasPage(dados: dados),
  ),
  const _Aba(
    'Usuários',
    Icons.manage_accounts_outlined,
    'Solicitações de acesso e contas da plataforma',
    {Perfil.gestor},
    null,
  ),
  const _Aba(
    _atualizarDados,
    Icons.upload_file_outlined,
    'Envie os relatórios do Smart Report para atualizar o painel',
    _todos,
    null,
  ),
];

const _atualizarDados = 'Atualizar dados';

class HomePage extends StatefulWidget {
  final Sessao sessao;
  final VoidCallback onSair;
  final OperacaoService? service;
  final AuthService? auth;
  final ImportacaoService? importacao;

  const HomePage({
    super.key,
    required this.sessao,
    required this.onSair,
    this.service,
    this.auth,
    this.importacao,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final OperacaoService _service =
      widget.service ?? OperacaoService(token: widget.sessao.token);
  late final AuthService _auth = widget.auth ?? AuthService();
  late final ImportacaoService _importacao =
      widget.importacao ?? ImportacaoService(token: widget.sessao.token);

  late final List<_Aba> _abasDoPerfil = _abas
      .where((aba) => aba.perfis.contains(widget.sessao.usuario.perfil))
      .toList();

  int _abaSelecionada = 0;
  FiltroPeriodo _filtro = const FiltroPeriodo(Periodo.semanal);
  late Future<DadosPainel> _dados;

  /// Primeiro e último dia com dados; buscado ao abrir o calendário pela primeira vez.
  LimitesDatas? _limitesDatas;

  /// Solicitações de acesso aguardando o gestor.
  int _pendentes = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
    if (widget.sessao.usuario.perfil == Perfil.gestor) _contarPendentes();
  }

  void _carregar() {
    _dados = _service.buscarPainel(_filtro);
  }

  void _filtrar(FiltroPeriodo filtro) {
    setState(() {
      _filtro = filtro;
      _carregar();
    });
  }

  /// Abre o calendário limitado aos dias com dados e aplica o intervalo escolhido.
  Future<void> _escolherDatas(DadosPainel? dados) async {
    try {
      _limitesDatas ??= await _service.buscarLimitesDatas();
    } on ApiException catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erro.mensagem)));
      return;
    }
    if (!mounted) return;
    final limites = _limitesDatas!;

    // Começa no intervalo que está na tela, ajustado aos limites do banco.
    DateTime ajustar(DateTime data) => data.isBefore(limites.inicio)
        ? limites.inicio
        : data.isAfter(limites.fim)
            ? limites.fim
            : data;
    final inicioAtual = _filtro.inicio ?? dados?.resumo.inicio ?? limites.fim;
    final fimAtual = _filtro.fim ?? dados?.resumo.fim ?? limites.fim;

    final escolhido = await showDateRangePicker(
      context: context,
      firstDate: limites.inicio,
      lastDate: limites.fim,
      initialDateRange: DateTimeRange(start: ajustar(inicioAtual), end: ajustar(fimAtual)),
      // Abre no calendário; o lápis permite digitar as datas (dd/mm/aaaa, app em pt_BR).
      initialEntryMode: DatePickerEntryMode.calendar,
      helpText: 'Escolha o período',
      saveText: 'Aplicar',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar',
      builder: (context, calendario) => _JanelaCalendario(limites: limites, calendario: calendario!),
    );
    if (escolhido == null) return;

    _filtrar(FiltroPeriodo.intervalo(escolhido.start, escolhido.end));
  }

  /// Relatórios novos foram importados: busca o painel de novo e esquece os limites do calendário.
  void _dadosAtualizados() {
    setState(() {
      _limitesDatas = null;
      _carregar();
    });
  }

  Future<void> _contarPendentes() async {
    try {
      final usuarios = await _auth.listarUsuarios(widget.sessao.token);
      if (!mounted) return;
      setState(() {
        _pendentes = usuarios.where((u) => u.status == StatusUsuario.pendente).length;
      });
    } catch (_) {
      // Sem contador: a aba Usuários mostra o erro quando aberta.
    }
  }

  @override
  Widget build(BuildContext context) {
    final aba = _abasDoPerfil[_abaSelecionada];
    final margem = Espaco.margemPagina(MediaQuery.sizeOf(context).width);

    return Scaffold(
      backgroundColor: Cores.fundo,
      body: FutureBuilder(
        future: _dados,
        builder: (context, snapshot) {
          return Column(
            children: [
              AppHeader(
                abas: [
                  for (final a in _abasDoPerfil)
                    AbaMenu(
                      a.rotulo,
                      a.icone,
                      contador: a.rotulo == 'Usuários' ? _pendentes : 0,
                    ),
                ],
                abaSelecionada: _abaSelecionada,
                onSelecionarAba: (index) {
                  setState(() => _abaSelecionada = index);
                },
                usuario: widget.sessao.usuario,
                onSair: widget.onSair,
                erro: snapshot.hasError,
                situacaoDados: snapshot.hasData
                    ? 'Dados até ${formatarDiaMes(snapshot.data!.resumo.fim)}'
                    : null,
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: larguraMaximaConteudo),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(margem, Espaco.xl, margem, Espaco.xxl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _cabecalho(aba, snapshot.data),
                            const SizedBox(height: Espaco.xl),
                            _conteudo(aba, snapshot),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cabecalho(_Aba aba, DadosPainel? dados) {
    final usaPeriodo = aba.construir != null;
    final resumo = dados?.resumo;
    final intervalo = resumo == null || !usaPeriodo
        ? ''
        : resumo.inicio == resumo.fim
            ? ' · ${formatarDiaMes(resumo.fim)}'
            : ' · ${formatarDiaMes(resumo.inicio)} a ${formatarDiaMes(resumo.fim)}';

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: Espaco.lg,
      spacing: Espaco.xl,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(aba.rotulo, style: Estilos.tituloPagina),
            const SizedBox(height: 4),
            Text('${aba.subtitulo}$intervalo', style: Estilos.subtituloPagina),
          ],
        ),
        if (usaPeriodo)
          SeletorPeriodo(
            selecionado: _filtro,
            onSelecionar: (periodo) => _filtrar(FiltroPeriodo(periodo)),
            onPersonalizar: () => _escolherDatas(dados),
          ),
      ],
    );
  }

  Widget _conteudo(_Aba aba, AsyncSnapshot<DadosPainel> snapshot) {
    final construir = aba.construir;
    if (aba.rotulo == _atualizarDados) {
      return ImportarPage(service: _importacao, onImportado: _dadosAtualizados);
    }
    if (construir == null) {
      return UsuariosPage(
        auth: _auth,
        sessao: widget.sessao,
        onPendentes: (total) => setState(() => _pendentes = total),
      );
    }

    if (snapshot.hasError) {
      return _erro(snapshot.error!);
    }

    // Enquanto recarrega outro período, mantém os dados anteriores na tela.
    if (!snapshot.hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(
          child: Column(
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(height: Espaco.md),
              Text('Carregando dados...', style: Estilos.subtituloPagina),
            ],
          ),
        ),
      );
    }

    return construir(snapshot.data!);
  }

  Widget _erro(Object erro) {
    final sessaoExpirada = erro is ApiException && erro.sessaoExpirada;

    return Container(
      padding: const EdgeInsets.all(Espaco.xl),
      decoration: BoxDecoration(
        color: Cores.criticoFundo,
        borderRadius: BorderRadius.circular(Raio.cartao),
        border: Border.all(color: Cores.criticoBorda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sessaoExpirada ? 'Sessão encerrada' : 'Não foi possível carregar os dados da API',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Cores.critico,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            erro is ApiException
                ? erro.mensagem
                : 'Verifique se a API está rodando em ${OperacaoService.baseUrl} '
                    '(pasta server: npm start).\n$erro',
            style: const TextStyle(fontSize: 12.5, color: Cores.textoSecundario),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: sessaoExpirada ? widget.onSair : () => setState(_carregar),
            child: Text(sessaoExpirada ? 'Entrar novamente' : 'Tentar novamente'),
          ),
        ],
      ),
    );
  }
}

/// Calendário do intervalo personalizado com os limites dos dados no topo.
/// No computador vira uma janela no centro; no celular ocupa a tela toda.
class _JanelaCalendario extends StatelessWidget {
  final LimitesDatas limites;
  final Widget calendario;

  const _JanelaCalendario({required this.limites, required this.calendario});

  @override
  Widget build(BuildContext context) {
    final conteudo = Material(
      color: Cores.superficie,
      child: Column(
        children: [
          _FaixaDadosDisponiveis(limites: limites),
          Expanded(child: calendario),
        ],
      ),
    );

    if (MediaQuery.sizeOf(context).width < 600) return conteudo;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 660),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Raio.cartao),
          child: conteudo,
        ),
      ),
    );
  }
}

class _FaixaDadosDisponiveis extends StatelessWidget {
  final LimitesDatas limites;

  const _FaixaDadosDisponiveis({required this.limites});

  @override
  Widget build(BuildContext context) {
    final dias = limites.fim.difference(limites.inicio).inDays + 1;

    return Container(
      color: Cores.infoFundo,
      padding: const EdgeInsets.fromLTRB(Espaco.lg, Espaco.md, Espaco.sm, Espaco.md),
      child: Row(
        children: [
          const Icon(Icons.event_available_outlined, size: 20, color: Cores.info),
          const SizedBox(width: Espaco.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dados disponíveis',
                  style: TextStyle(fontSize: 12, color: Cores.textoSecundario),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatarData(limites.inicio)} a ${formatarData(limites.fim)} · $dias dias',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Cores.texto,
                  ),
                ),
              ],
            ),
          ),
          // Fecha o calendário já com o intervalo inteiro, sem precisar clicar em Aplicar.
          TextButton(
            onPressed: () => Navigator.pop(
              context,
              DateTimeRange(start: limites.inicio, end: limites.fim),
            ),
            child: const Text('Usar tudo'),
          ),
        ],
      ),
    );
  }
}
