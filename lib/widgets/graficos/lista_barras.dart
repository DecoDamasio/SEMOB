import 'package:flutter/material.dart';

import '../../theme/tema.dart';

class ItemBarra {
  final String rotulo;

  /// Comprimento da barra, de 0 a 1.
  final double proporcao;
  final String valor;

  const ItemBarra({
    required this.rotulo,
    required this.proporcao,
    required this.valor,
  });
}

/// Lista de barras horizontais com rótulo e valor (participações, rankings).
class ListaBarras extends StatelessWidget {
  final List<ItemBarra> itens;
  final Color cor;

  /// Rótulo, barra e valor na mesma linha: mais compacto, para rankings
  /// com muitos itens e rótulos curtos (ex.: viagens por linha).
  final bool rotuloAoLado;

  const ListaBarras({
    super.key,
    required this.itens,
    this.cor = Cores.serie1,
    this.rotuloAoLado = false,
  });

  static const _estiloRotulo = TextStyle(
    fontSize: 12.5,
    color: Cores.textoSecundario,
  );

  static const _estiloValor = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: Cores.texto,
    fontFeatures: algarismosTabulares,
  );

  @override
  Widget build(BuildContext context) {
    final espaco = rotuloAoLado ? Espaco.md : Espaco.lg;

    return Column(
      children: [
        for (var i = 0; i < itens.length; i++)
          Padding(
            // O espaço fica só entre os itens, sem sobra embaixo do último.
            padding: EdgeInsets.only(bottom: i == itens.length - 1 ? 0 : espaco),
            child: rotuloAoLado ? _aoLado(itens[i]) : _empilhado(itens[i]),
          ),
      ],
    );
  }

  Widget _empilhado(ItemBarra item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.rotulo,
                overflow: TextOverflow.ellipsis,
                style: _estiloRotulo,
              ),
            ),
            Text(item.valor, style: _estiloValor),
          ],
        ),
        const SizedBox(height: 6),
        BarraProgresso(proporcao: item.proporcao, cor: cor, altura: 6),
      ],
    );
  }

  Widget _aoLado(ItemBarra item) {
    return Row(
      children: [
        Expanded(
          flex: 11,
          child: Text(
            item.rotulo,
            overflow: TextOverflow.ellipsis,
            style: _estiloRotulo,
          ),
        ),
        const SizedBox(width: Espaco.md),
        Expanded(
          flex: 9,
          child: BarraProgresso(proporcao: item.proporcao, cor: cor, altura: 6),
        ),
        const SizedBox(width: Espaco.md),
        SizedBox(
          width: 44,
          child: Text(
            item.valor,
            textAlign: TextAlign.right,
            style: _estiloValor,
          ),
        ),
      ],
    );
  }
}

class BarraProgresso extends StatelessWidget {
  final double proporcao;
  final Color cor;
  final double altura;

  const BarraProgresso({
    super.key,
    required this.proporcao,
    this.cor = Cores.serie1,
    this.altura = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: altura,
      decoration: BoxDecoration(
        color: Cores.grade,
        borderRadius: BorderRadius.circular(altura),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: proporcao.clamp(0, 1),
        child: Container(
          decoration: BoxDecoration(
            color: cor,
            borderRadius: BorderRadius.circular(altura),
          ),
        ),
      ),
    );
  }
}
