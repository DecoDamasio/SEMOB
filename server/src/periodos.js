const UM_DIA = 24 * 60 * 60 * 1000;

// Janelas móveis terminando na data de referência.
export const DIAS_POR_PERIODO = {
  diario: 1,
  semanal: 7,
  quinzenal: 15,
  mensal: 30,
};

// Intervalo escolhido no calendário (?inicio=&fim=). Tem um limite para não pesar as consultas.
export const PERSONALIZADO = 'personalizado';
export const MAXIMO_DIAS_PERSONALIZADO = 366;

export function parseData(texto) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(texto)) return null;
  const data = new Date(`${texto}T00:00:00Z`);
  // Recusa datas que o Date "corrige" sozinho, como 2026-02-31.
  if (Number.isNaN(data.getTime()) || formatarData(data) !== texto) return null;
  return data;
}

export function formatarData(data) {
  return data.toISOString().slice(0, 10);
}

/** Quantidade de dias de um intervalo, contando o primeiro e o último. */
export function contarDias({ inicio, fim }) {
  return Math.round((fim.getTime() - inicio.getTime()) / UM_DIA) + 1;
}

export function janela(periodo, fim) {
  const dias = DIAS_POR_PERIODO[periodo];
  return {
    inicio: new Date(fim.getTime() - (dias - 1) * UM_DIA),
    fim,
  };
}

/** Janela de comparação: o mesmo número de dias, logo antes do intervalo. */
export function janelaAnterior(intervalo) {
  const dias = contarDias(intervalo);
  return {
    inicio: new Date(intervalo.inicio.getTime() - dias * UM_DIA),
    fim: new Date(intervalo.inicio.getTime() - UM_DIA),
  };
}
