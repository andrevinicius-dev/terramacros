export const CATEGORIES = [
  { id: 'all', label: 'Todos', icon: '🌿' },
  { id: 'frutas', label: 'Frutas', icon: '🥭' },
  { id: 'oleaginosas', label: 'Castanhas & Sementes', icon: '🥜' },
  { id: 'verduras', label: 'Verduras', icon: '🥬' },
  { id: 'raizes', label: 'Raízes', icon: '🍠' },
  { id: 'graos', label: 'Grãos & Cereais', icon: '🌾' },
  { id: 'leguminosas', label: 'Feijões & Legum.', icon: '🫘' },
  { id: 'carnes', label: 'Carnes', icon: '🥩' },
  { id: 'peixes', label: 'Peixes', icon: '🐟' },
  { id: 'ovos_laticinios', label: 'Ovos & Laticínios', icon: '🥚' },
  { id: 'paes_pratos', label: 'Pães & Pratos BR', icon: '🍽️' },
  { id: 'gorduras', label: 'Azeites & Gorduras', icon: '🫒' },
  { id: 'bebidas_extras', label: 'Bebidas & Extras', icon: '☕' }
];

export const RICH_FILTERS = [
  'Selênio',
  'Vitamina C',
  'Ferro',
  'Proteína',
  'Fibras',
  'Ômega-3',
  'Potássio',
  'Cálcio',
  'Magnésio',
  'Vitamina A',
  'Vitamina B12',
  'Vitamina E',
  'Folato',
  'Antocianinas',
  'Polifenóis'
];

export const MICRO_META = {
  ca:   { label: 'Cálcio', unit: 'mg' },
  mg:   { label: 'Magnésio', unit: 'mg' },
  fe:   { label: 'Ferro', unit: 'mg' },
  k:    { label: 'Potássio', unit: 'mg' },
  na:   { label: 'Sódio', unit: 'mg' },
  zn:   { label: 'Zinco', unit: 'mg' },
  phos: { label: 'Fósforo', unit: 'mg' },
  mn:   { label: 'Manganês', unit: 'mg' },
  cu:   { label: 'Cobre', unit: 'mg' },
  vitc: { label: 'Vitamina C', unit: 'mg' },
  vita: { label: 'Vitamina A', unit: 'mcg' },
  b1:   { label: 'Vitamina B1', unit: 'mg' },
  b2:   { label: 'Vitamina B2', unit: 'mg' },
  b3:   { label: 'Vitamina B3', unit: 'mg' },
  b6:   { label: 'Vitamina B6', unit: 'mg' },
  b12:  { label: 'Vitamina B12', unit: 'mcg' }
};

export function normalizeText(str) {
  return String(str || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

export function getCategoryMeta(catId) {
  return CATEGORIES.find((c) => c.id === catId) || { id: catId, label: catId, icon: '🥗' };
}

export async function loadCatalog() {
  const res = await fetch('./data/foods-br.json');
  if (!res.ok) throw new Error('Falha ao carregar catálogo brasileiro.');
  const data = await res.json();
  const foods = (data.foods || []).map((f) => ({
    ...f,
    source: 'catalog',
    _search: normalizeText(
      `${f.name} ${f.cat} ${(f.rich || []).map((r) => r.n).join(' ')}`
    )
  }));
  return { count: foods.length, source: data.source, foods };
}

export function calcNutrition(food, grams) {
  const factor = Math.max(0, Number(grams) || 0) / 100;
  const r1 = (v) => Math.round((Number(v) || 0) * factor * 10) / 10;
  const micros = {};
  if (food.micros) {
    for (const [k, v] of Object.entries(food.micros)) {
      const scaled = (Number(v) || 0) * factor;
      micros[k] = scaled < 1 ? Math.round(scaled * 100) / 100 : Math.round(scaled * 10) / 10;
    }
  }
  return {
    kcal: Math.round((Number(food.kcal) || 0) * factor),
    c: r1(food.c),
    p: r1(food.p),
    f: r1(food.f),
    fib: r1(food.fib),
    micros
  };
}

export function filterFoods(foods, { query, category, rich, onlyFavs, favSet }) {
  const qNorm = normalizeText(query);
  const terms = qNorm ? qNorm.split(/\s+/).filter(Boolean) : [];
  const richNorm = rich ? normalizeText(rich) : '';

  const filtered = foods.filter((food) => {
    if (onlyFavs && !favSet.has(`${food.source}:${food.id}`)) return false;
    if (category && category !== 'all' && food.cat !== category) return false;
    if (richNorm) {
      const hasRich = (food.rich || []).some((r) => normalizeText(r.n).includes(richNorm));
      if (!hasRich) return false;
    }
    if (terms.length > 0) {
      const hay = food._search || normalizeText(food.name);
      for (const t of terms) {
        if (!hay.includes(t)) return false;
      }
    }
    return true;
  });

  if (terms.length > 0) {
    filtered.sort((a, b) => {
      const an = normalizeText(a.name);
      const bn = normalizeText(b.name);
      const aStarts = an.startsWith(qNorm) ? 0 : 1;
      const bStarts = bn.startsWith(qNorm) ? 0 : 1;
      if (aStarts !== bStarts) return aStarts - bStarts;
      return an.localeCompare(bn, 'pt-BR');
    });
  } else if (richNorm) {
    const rank = { altissimo: 0, alto: 1, fonte: 2 };
    filtered.sort((a, b) => {
      const ra = (a.rich || []).find((r) => normalizeText(r.n).includes(richNorm));
      const rb = (b.rich || []).find((r) => normalizeText(r.n).includes(richNorm));
      return (rank[ra?.lvl] ?? 3) - (rank[rb?.lvl] ?? 3);
    });
  }
  return filtered;
}
