import 'package:flutter/material.dart';

/// Paleta do app: um azul institucional como única cor de destaque,
/// cinzas azulados para texto e bordas, e cores de status só para estado.
class Cores {
  static const primaria = Color(0xFF0B4A8B);
  static const primariaEscura = Color(0xFF083E77);
  static const fundo = Color(0xFFF1F4F9);
  static const superficie = Colors.white;
  static const borda = Color(0xFFE3E8EF);
  static const grade = Color(0xFFE8EDF3);
  static const eixo = Color(0xFFCBD3DE);
  static const cabecalhoTabela = Color(0xFFF7F9FC);

  // Texto: contraste de pelo menos 4,5:1 sobre o branco dos cartões.
  static const texto = Color(0xFF0F1F33);
  static const textoSecundario = Color(0xFF5B6B82);
  static const textoMudo = Color(0xFF66758A);

  // Texto e detalhes sobre o azul do cabeçalho.
  static const textoSobrePrimaria = Color(0xFFC9D8EC);

  // Séries dos gráficos (validadas para contraste e daltonismo).
  static const serie1 = Color(0xFF1D64B8);
  static const serie2 = Color(0xFF0E9F5A);

  // Cores de status: só para estado, sempre com texto ou ícone junto.
  static const sucesso = Color(0xFF078A50);
  static const sucessoFundo = Color(0xFFE7F7EF);
  static const alerta = Color(0xFFC96F00);
  static const alertaClaro = Color(0xFFF29A1F);
  static const alertaFundo = Color(0xFFFFF4E0);
  static const alertaTexto = Color(0xFF8A4B00);
  static const alertaBorda = Color(0xFFF3D9A4);
  static const alertaSelo = Color(0xFFFCE8BF);
  static const alertaFaixa = Color(0xFFFFF9EB);
  static const critico = Color(0xFFD92D20);
  static const criticoFundo = Color(0xFFFDECEA);
  static const criticoBorda = Color(0xFFF5C2C2);
  static const info = Color(0xFF1D64B8);
  static const infoFundo = Color(0xFFEAF1FB);
}

/// Escala de espaçamento (múltiplos de 4). Use estes valores em vez de números soltos.
class Espaco {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Margem lateral da página: menor no celular para sobrar espaço ao conteúdo.
  static double margemPagina(double larguraTela) => larguraTela < 600 ? lg : xl;
}

/// Raios de borda: cartões e painéis; botões, campos e selos retangulares.
class Raio {
  static const cartao = 12.0;
  static const controle = 8.0;
}

/// Largura máxima do conteúdo em telas grandes.
const larguraMaximaConteudo = 1240.0;

/// Fonte da interface: Public Sans, feita para sites de governo. É sóbria, lê bem
/// em tamanho pequeno e tem algarismos de largura fixa para tabelas e KPIs.
/// Os arquivos ficam em assets/fonts (o app funciona sem internet).
const fonteApp = 'PublicSans';

/// Algarismos de mesma largura: números alinham em colunas e não "pulam".
const algarismosTabulares = [FontFeature.tabularFigures()];

/// Escala de texto: título da página (24) > valor do KPI (26, só números) >
/// título do painel (15) > corpo e células (13) > rótulos e eixos (11-12).
class Estilos {
  static const tituloPagina = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: Cores.texto,
  );

  static const subtituloPagina = TextStyle(
    fontSize: 13,
    height: 1.4,
    color: Cores.textoSecundario,
  );

  static const tituloPainel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Cores.texto,
  );

  static const subtituloPainel = TextStyle(
    fontSize: 12,
    color: Cores.textoMudo,
  );

  static const rotuloKpi = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: Cores.textoSecundario,
  );

  static const valorKpi = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    color: Cores.texto,
    fontFeatures: algarismosTabulares,
  );

  static const rodapeKpi = TextStyle(fontSize: 12, color: Cores.textoMudo);

  static const eixo = TextStyle(
    fontSize: 11,
    color: Cores.textoMudo,
    fontFeatures: algarismosTabulares,
  );

  static const legenda = TextStyle(fontSize: 12, color: Cores.textoSecundario);

  static const cabecalhoTabela = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: Cores.textoSecundario,
  );

  static const celula = TextStyle(
    fontSize: 13,
    color: Cores.textoSecundario,
    fontFeatures: algarismosTabulares,
  );

  static const celulaDestaque = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Cores.texto,
    fontFeatures: algarismosTabulares,
  );
}

/// Tema do MaterialApp: botões, diálogos, calendário e avisos no mesmo estilo dos cartões.
ThemeData temaApp() {
  final controle = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Raio.controle),
  );
  const paddingBotao = EdgeInsets.symmetric(
    horizontal: Espaco.lg,
    vertical: Espaco.md,
  );

  return ThemeData(
    fontFamily: fonteApp,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Cores.primaria,
      // Mantém o azul institucional exato (o fromSeed sozinho o altera).
      primary: Cores.primaria,
      error: Cores.critico,
      surface: Cores.superficie,
    ),
    scaffoldBackgroundColor: Cores.fundo,
    dividerTheme: const DividerThemeData(
      color: Cores.borda,
      space: 1,
      thickness: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: controle, padding: paddingBotao),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(shape: controle, padding: paddingBotao),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: controle,
        padding: paddingBotao,
        side: const BorderSide(color: Cores.borda),
        foregroundColor: Cores.primaria,
        backgroundColor: Cores.superficie,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: controle),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Cores.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Raio.cartao),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Cores.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Raio.cartao),
      ),
      rangePickerBackgroundColor: Cores.superficie,
      rangePickerSurfaceTintColor: Colors.transparent,
      rangeSelectionBackgroundColor: Cores.infoFundo,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Cores.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Raio.cartao),
        side: const BorderSide(color: Cores.borda),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: Cores.texto,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(fontSize: 12, color: Colors.white),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Raio.controle),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Cores.primaria,
      linearTrackColor: Cores.grade,
    ),
  );
}
