import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:semob/pages/importar_page.dart';
import 'package:semob/services/importacao_service.dart';

/// Arquivo "escolhido" no computador, com conteúdo em memória.
final class _ArquivoFalso extends PlatformFile {
  @override
  final String name;
  final Uint8List conteudo;

  _ArquivoFalso(this.name, String html) : conteudo = Uint8List.fromList(utf8.encode(html));

  @override
  Uri get uri => Uri.parse('memoria:$name');

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => conteudo.length;

  @override
  Future<int?> length() async => conteudo.length;

  @override
  Future<Uint8List> readAsBytes() async => conteudo;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(conteudo);
}

/// Seletor de arquivos que devolve sempre os mesmos arquivos, sem abrir janela.
class _SeletorFalso extends FilePickerPlatform {
  final List<PlatformFile> arquivos;

  _SeletorFalso(this.arquivos);

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async =>
      arquivos;
}

http.Response _json(Object corpo) => http.Response.bytes(
      utf8.encode(jsonEncode(corpo)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<http.Response> _arquivosCarregados() async => http.Response.bytes(
      await File('test/fixtures/arquivos.json').readAsBytes(),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Resposta de POST /atualizar.
const _resumo = {
  'arquivos': {'Resumo por linha': 4},
  'dias': 76,
  'inicio': '2026-07-01',
  'fim': '2026-09-14',
  'diasSemPassageiros': 14,
  'desconhecidos': [],
  'conflitos': 0,
};

Future<void> _abrir(WidgetTester tester, http.Client cliente, VoidCallback onImportado) async {
  tester.view.physicalSize = const Size(1440, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ImportarPage(
            service: ImportacaoService(client: cliente, token: 'teste'),
            onImportado: onImportado,
          ),
        ),
      ),
    ),
  );
  await _esperar(tester);
}

/// Espera as respostas da API falsa (fora do relógio falso do teste).
Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('envia só os arquivos reconhecidos e atualiza o painel', (tester) async {
    FilePickerPlatform.instance = _SeletorFalso([
      _ArquivoFalso('Mensal_Linhas_202608.html', '<table></table>'),
      _ArquivoFalso('Relatorio.html', '<table></table>'),
    ]);

    final enviados = <Uri>[];
    var atualizacoes = 0;
    var painelRecarregado = 0;

    final cliente = MockClient((requisicao) async {
      final rota = requisicao.url.pathSegments.last;
      switch ((requisicao.method, rota)) {
        case ('GET', 'arquivos'):
          return _arquivosCarregados();
        case ('POST', 'verificar'):
          return _json([
            {
              'nome': 'Mensal_Linhas_202608.html',
              'relatorio': 'Resumo por linha',
              'mes': '2026-08',
              'mesDoNome': true,
              'pasta': 'Agosto_2026',
              'tipo': 'Mensal',
              'substitui': true,
            },
            {'nome': 'Relatorio.html', 'erro': 'Nome de arquivo não reconhecido.'},
          ]);
        case ('PUT', 'arquivos'):
          enviados.add(requisicao.url);
          return _json({'substituido': true});
        case ('POST', 'atualizar'):
          atualizacoes++;
          return _json(_resumo);
      }
      return http.Response('{"erro":"rota inesperada"}', 404);
    });

    await _abrir(tester, cliente, () => painelRecarregado++);

    // Lista do que já está no servidor, agrupada por mês.
    expect(find.text('Setembro/2026 · Quinzenal'), findsOneWidget);
    expect(find.text('Agosto/2026 · Mensal'), findsOneWidget);
    expect(find.text('Nenhum arquivo selecionado'), findsOneWidget);

    await tester.tap(find.text('Selecionar arquivos'));
    await _esperar(tester);

    expect(find.textContaining('substitui o arquivo já carregado'), findsOneWidget);
    expect(find.text('Nome de arquivo não reconhecido.'), findsOneWidget);
    expect(find.text('1 arquivo com problema não será enviado.'), findsOneWidget);

    await tester.tap(find.text('Enviar e atualizar painel'));
    await _esperar(tester);

    expect(enviados, hasLength(1));
    expect(enviados.single.queryParameters['nome'], 'Mensal_Linhas_202608.html');
    expect(atualizacoes, 1);
    expect(painelRecarregado, 1);
    expect(find.text('Painel atualizado'), findsOneWidget);
    expect(find.text('76 dias importados, de 01/07/2026 a 14/09/2026.'), findsOneWidget);
    expect(find.text('Enviado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exclui um relatório só depois de confirmar e atualiza o painel', (tester) async {
    final excluidos = <Map<String, String>>[];
    var atualizacoes = 0;
    var painelRecarregado = 0;

    final cliente = MockClient((requisicao) async {
      final rota = requisicao.url.pathSegments.last;
      switch ((requisicao.method, rota)) {
        case ('GET', 'arquivos'):
          return _arquivosCarregados();
        case ('DELETE', 'arquivos'):
          excluidos.add(requisicao.url.queryParameters);
          return _json(requisicao.url.queryParameters);
        case ('POST', 'atualizar'):
          atualizacoes++;
          return _json(_resumo);
      }
      return http.Response('{"erro":"rota inesperada"}', 404);
    });

    await _abrir(tester, cliente, () => painelRecarregado++);

    // Primeira linha da lista: Passageiros_Quinzenal.html, em Setembro/2026 · Quinzenal.
    final lixeira = find.byTooltip('Excluir relatório').first;

    await tester.tap(lixeira);
    await tester.pumpAndSettle();
    expect(find.text('Excluir relatório?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(excluidos, isEmpty);

    await tester.tap(lixeira);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await _esperar(tester);

    expect(excluidos, [
      {'pasta': 'Setembro_2026', 'tipo': 'Quinzenal', 'nome': 'Passageiros_Quinzenal.html'},
    ]);
    expect(atualizacoes, 1);
    expect(painelRecarregado, 1);
    expect(find.text('Relatório excluído e painel atualizado.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
