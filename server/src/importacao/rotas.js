// Rotas da aba "Atualizar dados": recebe os relatórios HTML do Smart Report pelo app,
// salva em dados/<Mês>_<Ano>/<Mensal|Quinzenal>/ e roda o importador.
//
// Cada arquivo vai numa requisição própria, com o conteúdo cru no corpo
// (application/octet-stream). Assim não precisamos de biblioteca de upload
// (multer) e o app consegue mostrar o progresso arquivo por arquivo.
import { randomUUID } from 'node:crypto';
import { existsSync, readdirSync, statSync } from 'node:fs';
import { mkdir, rename, rm, rmdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

import express, { Router } from 'express';

import { exigirLogin } from '../auth.js';
import { tabelaCom } from './html.js';
import { ignorados, importadores, importarPasta, PASTA_DADOS } from './importar.js';

const MESES = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];
const TIPOS = ['Mensal', 'Quinzenal'];
// Pasta de um mês, como o envio cria: "Agosto_2026".
const PADRAO_PASTA = new RegExp(`^(${MESES.join('|')})_\\d{4}$`);

// O maior relatório hoje (detalhe por viagem do mês) tem uns 14 MB.
const LIMITE_MB = 30;

// Relatórios sem data no nome: a coluna usada para conferir o mês escolhido.
const COLUNA_DO_MES = { Passageiros: 'Catraca', 'Créditos (venda x utilização)': 'Total Vendas' };

const mesPorExtenso = (mes) => {
  const [ano, numero] = mes.split('-');
  return `${MESES[numero - 1].toLowerCase()}/${ano}`;
};

/** Tipo de relatório pelo nome do arquivo; null se não for um relatório conhecido. */
function relatorioDoArquivo(nome) {
  const importador = importadores.find((i) => i.padrao.test(nome));
  if (importador) return importador.nome;
  if (ignorados.some((p) => p.test(nome))) return 'Detalhe por viagem (guardado, ainda não usado no painel)';
  return null;
}

/**
 * Decide a pasta de destino do arquivo, ou devolve { erro } com a mensagem para o usuário.
 * O mês vem do nome (AAAAMM) quando existe; senão, do mês escolhido na tela (?mes=AAAA-MM).
 * Mensal/Quinzenal vem do nome; sem essa informação, usa ?tipo= ou Mensal.
 */
function destinoDoArquivo(nome, mesEscolhido, tipoEscolhido) {
  nome = String(nome ?? '');
  if (!/\.html$/i.test(nome)) {
    return { erro: 'Só são aceitos arquivos .html salvos do Smart Report.' };
  }
  // Só letras, números, "_" e "-": nada de pastas no nome (ex.: "../").
  if (!/^[\w-]+\.html$/.test(nome)) {
    return { erro: 'Nome de arquivo inválido. Use o nome original do relatório, sem espaços nem acentos.' };
  }

  const relatorio = relatorioDoArquivo(nome);
  if (!relatorio) {
    return {
      erro: 'Nome de arquivo não reconhecido. Confira se é um relatório do Smart Report e se o nome não foi alterado.',
    };
  }

  let mes;
  let mesDoNome = false;
  const data = nome.match(/_(\d{4})(\d{2})\.html$/);
  if (data && +data[2] >= 1 && +data[2] <= 12) {
    mes = `${data[1]}-${data[2]}`;
    mesDoNome = true;
  } else if (/^\d{4}-(0[1-9]|1[0-2])$/.test(mesEscolhido ?? '')) {
    mes = mesEscolhido;
  } else {
    return { erro: 'Escolha o mês e o ano deste relatório: o nome do arquivo não traz a data.' };
  }

  const tipoDoNome = nome.match(/^(Mensal|Quinzenal)_/) ?? nome.match(/_(Mensal|Quinzenal)\.html$/);
  const tipo = tipoDoNome?.[1] ?? (TIPOS.includes(tipoEscolhido) ? tipoEscolhido : 'Mensal');

  const [ano, numero] = mes.split('-');
  const pasta = `${MESES[numero - 1]}_${ano}`;
  return {
    nome,
    relatorio,
    mes,
    mesDoNome,
    pasta,
    tipo,
    substitui: existsSync(join(PASTA_DADOS, pasta, tipo, nome)),
  };
}

/** Meses ("AAAA-MM") que aparecem na coluna Mês de um relatório de passageiros ou créditos. */
function mesesDoRelatorio(arquivo, relatorio) {
  const coluna = COLUNA_DO_MES[relatorio];
  if (!coluna) return [];
  return [...new Set(tabelaCom(arquivo, coluna).map((r) => r['Mês']).filter(Boolean))];
}

// Uma importação por vez. Quem pede durante uma importação espera a próxima,
// que já inclui os arquivos recebidos nesse meio-tempo (pedidos simultâneos dividem a mesma).
let emAndamento = null;
let proxima = null;

function agendarImportacao() {
  if (!emAndamento) {
    emAndamento = importarPasta(PASTA_DADOS).finally(() => {
      emAndamento = null;
    });
    return emAndamento;
  }
  proxima ??= emAndamento
    .catch(() => {})
    .then(() => {
      proxima = null;
      return agendarImportacao();
    });
  return proxima;
}

export const rotasImportacao = Router();
rotasImportacao.use(exigirLogin);

// Relatórios já carregados, agrupados por pasta de mês e tipo (mais recentes primeiro).
rotasImportacao.get('/arquivos', (req, res) => {
  const pastas = [];
  for (const pasta of existsSync(PASTA_DADOS) ? readdirSync(PASTA_DADOS) : []) {
    const caminhoMes = join(PASTA_DADOS, pasta);
    if (!statSync(caminhoMes).isDirectory()) continue;

    const [nomeMes, ano] = pasta.split('_');
    const numero = MESES.indexOf(nomeMes) + 1;
    const mes = numero && /^\d{4}$/.test(ano) ? `${ano}-${String(numero).padStart(2, '0')}` : null;

    for (const tipo of readdirSync(caminhoMes)) {
      const caminhoTipo = join(caminhoMes, tipo);
      if (!statSync(caminhoTipo).isDirectory()) continue;

      const arquivos = readdirSync(caminhoTipo)
        .filter((nome) => nome.endsWith('.html'))
        .sort()
        .map((nome) => {
          const info = statSync(join(caminhoTipo, nome));
          return {
            nome,
            relatorio: relatorioDoArquivo(nome) ?? 'Não reconhecido (ignorado)',
            tamanho: info.size,
            modificadoEm: info.mtime.toISOString(),
          };
        });
      pastas.push({ pasta, mes, tipo, arquivos });
    }
  }

  pastas.sort((a, b) => (b.mes ?? '').localeCompare(a.mes ?? '') || a.tipo.localeCompare(b.tipo));
  res.json({ importando: emAndamento !== null, pastas });
});

// Confere os nomes antes do envio: { arquivos: [nomes], mes?: "AAAA-MM", tipo? }.
rotasImportacao.post('/verificar', (req, res) => {
  const { arquivos, mes, tipo } = req.body ?? {};
  if (!Array.isArray(arquivos)) {
    return res.status(400).json({ erro: 'Envie a lista de nomes em "arquivos".' });
  }
  res.json(arquivos.map((nome) => ({ nome: String(nome), ...destinoDoArquivo(nome, mes, tipo) })));
});

// Recebe um arquivo: PUT /arquivos?nome=Mensal_202608.html&mes=2026-08 com o HTML no corpo.
// Um arquivo com o mesmo nome na mesma pasta é substituído (é assim que chegam correções).
rotasImportacao.put(
  '/arquivos',
  express.raw({ type: () => true, limit: `${LIMITE_MB}mb` }),
  async (req, res) => {
    const destino = destinoDoArquivo(req.query.nome, req.query.mes, req.query.tipo);
    if (destino.erro) return res.status(400).json({ erro: destino.erro });

    const conteudo = Buffer.isBuffer(req.body) ? req.body : Buffer.alloc(0);
    if (!conteudo.length) return res.status(400).json({ erro: 'O arquivo está vazio.' });
    if (!/<table/i.test(conteudo.toString('latin1'))) {
      return res.status(400).json({
        erro: 'Este arquivo não parece um relatório do Smart Report (não tem nenhuma tabela).',
      });
    }

    // Grava num arquivo temporário e renomeia no fim: o importador nunca lê um arquivo pela metade.
    const pasta = join(PASTA_DADOS, destino.pasta, destino.tipo);
    const final = join(pasta, destino.nome);
    const temporario = join(pasta, `.${destino.nome}.${randomUUID()}.tmp`);
    await mkdir(pasta, { recursive: true });
    await writeFile(temporario, conteudo);

    try {
      if (!destino.mesDoNome) {
        const meses = mesesDoRelatorio(temporario, destino.relatorio);
        if (meses.length && !meses.includes(destino.mes)) {
          return res.status(400).json({
            erro: `Este relatório traz dados de ${meses.map(mesPorExtenso).join(', ')}, ` +
              `mas o mês escolhido foi ${mesPorExtenso(destino.mes)}. Confira o mês e envie de novo.`,
          });
        }
      }
      await rename(temporario, final);
    } finally {
      await rm(temporario, { force: true });
    }

    console.log(`Relatório recebido de ${req.usuario.email}: ${destino.pasta}/${destino.tipo}/${destino.nome}`);
    res.status(destino.substitui ? 200 : 201).json({
      nome: destino.nome,
      relatorio: destino.relatorio,
      pasta: destino.pasta,
      tipo: destino.tipo,
      substituido: destino.substitui,
    });
  },
);

// Exclui um relatório: DELETE /arquivos?pasta=Agosto_2026&tipo=Mensal&nome=Mensal_202608.html.
// Só aceita nomes no padrão do envio, então não dá para apagar nada fora de dados/.
// O app chama /atualizar logo depois, para o painel deixar de contar com o arquivo.
rotasImportacao.delete('/arquivos', async (req, res) => {
  const { pasta, tipo, nome } = req.query;
  if (!PADRAO_PASTA.test(pasta) || !TIPOS.includes(tipo) || !/^[\w-]+\.html$/.test(nome)) {
    return res.status(400).json({
      erro: 'Este arquivo não pode ser excluído pelo app. Avise o responsável pelo sistema.',
    });
  }
  // A importação lê os arquivos da pasta: apagar no meio dela faria a leitura falhar.
  if (emAndamento) {
    return res.status(409).json({
      erro: 'O painel está sendo atualizado agora. Espere terminar e tente de novo.',
    });
  }

  const pastaTipo = join(PASTA_DADOS, pasta, tipo);
  const arquivo = join(pastaTipo, nome);
  if (!existsSync(arquivo)) {
    return res.status(404).json({ erro: 'Este relatório já não está no servidor. Atualize a lista.' });
  }
  await rm(arquivo);
  // Apaga as pastas que ficaram vazias, para a lista não mostrar um mês sem arquivos.
  await rmdir(pastaTipo).catch(() => {});
  await rmdir(join(PASTA_DADOS, pasta)).catch(() => {});

  console.log(`Relatório excluído por ${req.usuario.email}: ${pasta}/${tipo}/${nome}`);
  res.json({ nome, pasta, tipo });
});

// Relê a pasta dados/ e recria as coleções do painel. Devolve o resumo da importação.
rotasImportacao.post('/atualizar', async (req, res) => {
  const inicio = Date.now();
  const resumo = await agendarImportacao();
  console.log(`Importação pedida por ${req.usuario.email}: ${resumo.dias} dias (${resumo.inicio} a ${resumo.fim}) em ${Date.now() - inicio} ms`);

  // O caminho completo da pasta no servidor não interessa ao app.
  const { pasta: _pasta, ...semPasta } = resumo;
  res.json(semPasta);
});

// Erros desta área com mensagens em português (o resto cai no tratador geral do index.js).
rotasImportacao.use((erro, req, res, next) => {
  if (erro.type === 'entity.too.large') {
    return res.status(413).json({ erro: `O arquivo passa do limite de ${LIMITE_MB} MB.` });
  }
  console.error('Erro ao receber ou importar relatórios:', erro);
  res.status(500).json({
    erro: 'Não foi possível atualizar os dados. Tente de novo; se continuar, avise o responsável pelo sistema.',
  });
});
