import {
  CATEGORIES,
  RICH_FILTERS,
  MICRO_META,
  loadCatalog,
  getCategoryMeta,
  calcNutrition,
  filterFoods,
  normalizeText
} from './catalog.js';
import * as api from './supabase.js';

const LOCAL_KEYS = {
  goals: 'tm_local_goals_v1',
  entries: 'tm_local_entries_v1',
  favs: 'tm_local_favs_v1',
  custom: 'tm_local_custom_v1'
};

const DEFAULT_GOALS = { kcal: 2000, carbs: 220, protein: 140, fat: 65, fiber: 28 };

const MEALS = [
  { id: 'cafe', label: 'Café da Manhã', icon: '☕' },
  { id: 'almoco', label: 'Almoço', icon: '🍽️' },
  { id: 'jantar', label: 'Jantar', icon: '🌙' },
  { id: 'lanche', label: 'Lanches', icon: '🥜' }
];

function todayStr() {
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function addDays(dateStr, delta) {
  const [y, m, d] = dateStr.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  dt.setDate(dt.getDate() + delta);
  return `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
}

function humanDate(dateStr) {
  const t = todayStr();
  if (dateStr === t) return 'Hoje';
  if (dateStr === addDays(t, -1)) return 'Ontem';
  if (dateStr === addDays(t, 1)) return 'Amanhã';
  const [y, m, d] = dateStr.split('-').map(Number);
  return new Date(y, m - 1, d).toLocaleDateString('pt-BR', {
    weekday: 'short',
    day: '2-digit',
    month: 'short'
  });
}

function readLocal(key, fallback) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function writeLocal(key, val) {
  try {
    localStorage.setItem(key, JSON.stringify(val));
  } catch {
    // ignore storage quota
  }
}

function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function mapCustomRow(row) {
  const rich = (row.rich_in || []).map((n) => ({
    n,
    lvl: 'alto',
    info: 'Destaque nutricional informado por você.'
  }));
  const measures = [{ l: '100 g', g: 100 }];
  if (row.portion_grams && Number(row.portion_grams) > 0) {
    measures.unshift({ l: row.portion_label || '1 porção', g: Number(row.portion_grams) });
  }
  return {
    id: String(row.id),
    source: 'custom',
    name: row.name,
    cat: 'paes_pratos',
    kcal: Number(row.kcal),
    c: Number(row.carbs_g),
    p: Number(row.protein_g),
    f: Number(row.fat_g),
    fib: Number(row.fiber_g || 0),
    rich,
    micros: {},
    measures,
    _search: normalizeText(`${row.name} meus alimentos ${(row.rich_in || []).join(' ')}`)
  };
}

// App State
const state = {
  view: 'catalog',
  user: null,
  authMode: 'login',
  catalogFoods: [],
  foodIndex: new Map(),
  customFoods: [],
  favSet: new Set(),
  goals: { ...DEFAULT_GOALS },
  selectedDate: todayStr(),
  entries: [],
  query: '',
  category: 'all',
  richFilter: '',
  onlyFavs: false,
  pageLimit: 48,
  targetMeal: null,
  modalFood: null,
  modalGrams: 100,
  modalMeasureLabel: '100 g',
  deferredInstallPrompt: null
};

// DOM shortcut
const $ = (id) => document.getElementById(id);

let toastTimer = null;
function showToast(msg) {
  const el = $('toast');
  el.textContent = msg;
  el.classList.remove('hidden');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.add('hidden'), 2600);
}

function getAllFoods() {
  return [...state.customFoods, ...state.catalogFoods];
}

function findFood(source, id) {
  if (source === 'custom') {
    return state.customFoods.find((f) => String(f.id) === String(id)) || null;
  }
  return state.foodIndex.get(String(id)) || null;
}

// Navigation
function setView(viewName) {
  state.view = viewName;
  document.querySelectorAll('.view').forEach((v) => v.classList.toggle('active', v.id === `view-${viewName}`));
  document.querySelectorAll('.nav-tab, .bnav-item').forEach((b) => {
    b.classList.toggle('active', b.dataset.view === viewName);
  });
  window.scrollTo({ top: 0, behavior: 'smooth' });
  if (viewName === 'diary') renderDiary();
  if (viewName === 'mine') renderMine();
  if (viewName === 'account') renderAccount();
}

function updateMealTargetBanner() {
  const banner = $('mealTargetBanner');
  if (state.targetMeal && state.view === 'catalog') {
    const meal = MEALS.find((m) => m.id === state.targetMeal);
    $('mealTargetLabel').textContent = meal ? `${meal.icon} ${meal.label}` : state.targetMeal;
    $('mealTargetDateLabel').textContent = ` • ${humanDate(state.selectedDate)}`;
    banner.classList.remove('hidden');
  } else {
    banner.classList.add('hidden');
  }
}

// Filter chips
function renderFilterChips() {
  const catWrap = $('categoryChips');
  catWrap.innerHTML = CATEGORIES.map(
    (c) =>
      `<button type="button" class="chip ${state.category === c.id ? 'active' : ''}" data-cat="${c.id}">${c.icon} ${escapeHtml(c.label)}</button>`
  ).join('');
  catWrap.querySelectorAll('.chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.category = btn.dataset.cat;
      state.pageLimit = 48;
      renderFilterChips();
      renderCatalog();
    });
  });

  const richWrap = $('richChips');
  richWrap.innerHTML = RICH_FILTERS.map(
    (r) =>
      `<button type="button" class="chip ${state.richFilter === r ? 'active' : ''}" data-rich="${escapeHtml(r)}">${escapeHtml(r)}</button>`
  ).join('');
  richWrap.querySelectorAll('.chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      const val = btn.dataset.rich;
      state.richFilter = state.richFilter === val ? '' : val;
      state.pageLimit = 48;
      renderFilterChips();
      renderCatalog();
    });
  });

  const hasFilters = state.category !== 'all' || !!state.richFilter || !!state.query || state.onlyFavs;
  $('resetFiltersBtn').classList.toggle('hidden', !hasFilters);
}

// Catalog render
function renderCatalog() {
  const all = getAllFoods();
  const list = filterFoods(all, {
    query: state.query,
    category: state.category,
    rich: state.richFilter,
    onlyFavs: state.onlyFavs,
    favSet: state.favSet
  });

  $('resultsCount').textContent =
    list.length === 1 ? '1 alimento encontrado' : `${list.length} alimentos encontrados`;

  const grid = $('catalogGrid');
  if (list.length === 0) {
    grid.innerHTML = `<div class="card empty-state" style="grid-column:1/-1">Nenhum alimento encontrado para essa busca.<br><button type="button" class="text-btn mt-8" id="emptyClearBtn">Limpar filtros</button></div>`;
    const ec = $('emptyClearBtn');
    if (ec) ec.addEventListener('click', resetFilters);
    $('loadMoreWrap').classList.add('hidden');
    return;
  }

  const slice = list.slice(0, state.pageLimit);
  grid.innerHTML = slice
    .map((food) => {
      const cat = food.source === 'custom' ? { icon: '🌾', label: 'Meu alimento' } : getCategoryMeta(food.cat);
      const totalCal = Math.max(1, food.c * 4 + food.p * 4 + food.f * 9);
      const cp = Math.round(((food.c * 4) / totalCal) * 100);
      const pp = Math.round(((food.p * 4) / totalCal) * 100);
      const fp = Math.max(0, 100 - cp - pp);
      const isFav = state.favSet.has(`${food.source}:${food.id}`);
      const topRich = (food.rich || []).slice(0, 2);

      return `
        <button type="button" class="food-card" data-source="${food.source}" data-id="${escapeHtml(food.id)}">
          <div class="fc-top">
            <div>
              <h3 class="fc-name">${escapeHtml(food.name)}</h3>
              <div class="fc-sub">${cat.icon} ${escapeHtml(cat.label)}${isFav ? ' • ★ Favorito' : ''}</div>
            </div>
            <div class="fc-kcal">
              <strong>${food.kcal}</strong>
              <span>kcal / 100g</span>
            </div>
          </div>
          <div class="fc-macros">
            <span class="m-chip carbs">C ${food.c}g</span>
            <span class="m-chip protein">P ${food.p}g</span>
            <span class="m-chip fat">G ${food.f}g</span>
          </div>
          <div class="fc-bar">
            <div class="c" style="width:${cp}%"></div>
            <div class="p" style="width:${pp}%"></div>
            <div class="f" style="width:${fp}%"></div>
          </div>
          ${
            topRich.length
              ? `<div class="fc-rich">${topRich
                  .map(
                    (r) =>
                      `<span class="rich-tag ${r.lvl === 'altissimo' ? 'altissimo' : ''}">${r.lvl === 'altissimo' ? '★ ' : ''}Rico em ${escapeHtml(r.n)}</span>`
                  )
                  .join('')}</div>`
              : ''
          }
        </button>
      `;
    })
    .join('');

  grid.querySelectorAll('.food-card').forEach((card) => {
    card.addEventListener('click', () => {
      const food = findFood(card.dataset.source, card.dataset.id);
      if (food) openFoodModal(food);
    });
  });

  $('loadMoreWrap').classList.toggle('hidden', list.length <= state.pageLimit);
}

function resetFilters() {
  state.query = '';
  state.category = 'all';
  state.richFilter = '';
  state.onlyFavs = false;
  state.pageLimit = 48;
  $('catalogSearch').value = '';
  $('clearSearchBtn').classList.add('hidden');
  $('onlyFavsToggle').checked = false;
  renderFilterChips();
  renderCatalog();
}

// Food Detail Modal
function openFoodModal(food) {
  state.modalFood = food;
  const defMeasure = (food.measures && food.measures[0]) || { l: '100 g', g: 100 };
  state.modalGrams = defMeasure.g;
  state.modalMeasureLabel = defMeasure.l;

  const cat = food.source === 'custom' ? { icon: '🌾', label: 'Meu alimento' } : getCategoryMeta(food.cat);
  $('foodModalCat').textContent = `${cat.icon} ${cat.label}`;
  $('foodModalTitle').textContent = food.name;

  // Favorite icon state
  updateModalFavBtn();

  // Default meal select
  $('mMealSelect').value = state.targetMeal || guessCurrentMeal();

  // Measure chips
  const mWrap = $('measureChips');
  const measures = food.measures && food.measures.length ? food.measures : [{ l: '100 g', g: 100 }];
  mWrap.innerHTML = measures
    .map(
      (m, idx) =>
        `<button type="button" class="measure-chip ${idx === 0 ? 'active' : ''}" data-g="${m.g}" data-l="${escapeHtml(m.l)}">${escapeHtml(m.l)} (${m.g}g)</button>`
    )
    .join('');

  mWrap.querySelectorAll('.measure-chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.modalGrams = Number(btn.dataset.g);
      state.modalMeasureLabel = btn.dataset.l;
      $('gramsInput').value = state.modalGrams;
      $('gramsSlider').value = Math.min(400, state.modalGrams);
      mWrap.querySelectorAll('.measure-chip').forEach((b) => b.classList.toggle('active', b === btn));
      updateFoodModalNutrition();
    });
  });

  $('gramsInput').value = state.modalGrams;
  $('gramsSlider').value = Math.min(400, state.modalGrams);
  updateFoodModalNutrition();

  // Rich in block
  const rWrap = $('mRichList');
  if (food.rich && food.rich.length) {
    rWrap.innerHTML = food.rich
      .map((r) => {
        const lvlLabel = r.lvl === 'altissimo' ? 'Altíssimo' : r.lvl === 'alto' ? 'Alto' : 'Fonte';
        return `
          <div class="rich-detail-item">
            <span class="rich-level-badge ${escapeHtml(r.lvl || 'fonte')}">${lvlLabel}</span>
            <div>
              <strong>${escapeHtml(r.n)}</strong>
              <p>${escapeHtml(r.info || 'Nutriente benéfico presente neste alimento.')}</p>
            </div>
          </div>
        `;
      })
      .join('');
  } else {
    rWrap.innerHTML = `<p class="small-text muted" style="margin:0">Este alimento destaca-se principalmente pelo fornecimento de energia e macronutrientes.</p>`;
  }

  $('microsDetails').open = false;
  $('foodModal').classList.remove('hidden');
}

function updateModalFavBtn() {
  if (!state.modalFood) return;
  const isFav = state.favSet.has(`${state.modalFood.source}:${state.modalFood.id}`);
  const btn = $('foodFavBtn');
  btn.textContent = isFav ? '★' : '☆';
  btn.classList.toggle('fav-active', isFav);
}

function updateFoodModalNutrition() {
  if (!state.modalFood) return;
  const n = calcNutrition(state.modalFood, state.modalGrams);
  $('mKcal').textContent = n.kcal;
  $('mPortionNote').textContent =
    state.modalMeasureLabel && state.modalMeasureLabel !== `${state.modalGrams} g`
      ? `${state.modalMeasureLabel} (${state.modalGrams} g)`
      : `em ${state.modalGrams} g`;
  $('mCarbs').textContent = `${n.c}g`;
  $('mProtein').textContent = `${n.p}g`;
  $('mFat').textContent = `${n.f}g`;
  $('mFiber').textContent = `${n.fib}g`;

  const cK = n.c * 4;
  const pK = n.p * 4;
  const fK = n.f * 9;
  const tot = Math.max(1, cK + pK + fK);
  const cp = Math.round((cK / tot) * 100);
  const pp = Math.round((pK / tot) * 100);
  const fp = Math.max(0, 100 - cp - pp);

  $('mrCarbs').style.width = `${cp}%`;
  $('mrProtein').style.width = `${pp}%`;
  $('mrFat').style.width = `${fp}%`;
  $('macroRatioLegend').innerHTML = `<span>Carbo ${cp}%</span><span>Proteína ${pp}%</span><span>Gordura ${fp}%</span>`;

  // Micros table
  const mGrid = $('mMicrosGrid');
  const entries = Object.entries(n.micros || {}).filter(([k, v]) => MICRO_META[k] && v > 0);
  if (entries.length) {
    mGrid.innerHTML = entries
      .map(
        ([k, v]) =>
          `<div class="micro-cell"><span>${MICRO_META[k].label}</span><strong>${v} ${MICRO_META[k].unit}</strong></div>`
      )
      .join('');
    $('microsDetails').classList.remove('hidden');
  } else {
    $('microsDetails').classList.add('hidden');
  }
}

function closeFoodModal() {
  $('foodModal').classList.add('hidden');
  state.modalFood = null;
}

function guessCurrentMeal() {
  const h = new Date().getHours();
  if (h < 10) return 'cafe';
  if (h < 15) return 'almoco';
  if (h < 19) return 'lanche';
  return 'jantar';
}

// Diary rendering
function computeDailyTotals() {
  let kcal = 0;
  let c = 0;
  let p = 0;
  let f = 0;
  let fib = 0;
  const richCounter = new Map();

  for (const e of state.entries) {
    const food = findFood(e.food_source || 'catalog', e.food_id);
    if (!food) continue;
    const n = calcNutrition(food, e.grams);
    kcal += n.kcal;
    c += n.c;
    p += n.p;
    f += n.f;
    fib += n.fib;
    for (const r of food.rich || []) {
      richCounter.set(r.n, (richCounter.get(r.n) || 0) + 1);
    }
  }
  return {
    kcal: Math.round(kcal),
    c: Math.round(c * 10) / 10,
    p: Math.round(p * 10) / 10,
    f: Math.round(f * 10) / 10,
    fib: Math.round(fib * 10) / 10,
    topRich: [...richCounter.entries()].sort((a, b) => b[1] - a[1]).slice(0, 8)
  };
}

function updateHeaderKcal() {
  const t = computeDailyTotals();
  $('headerKcalBadge').textContent = `${t.kcal} kcal`;
}

function renderDiary() {
  $('diaryDateHuman').textContent = humanDate(state.selectedDate);
  $('diaryDateInput').value = state.selectedDate;

  const totals = computeDailyTotals();
  const g = state.goals;

  $('summaryKcal').textContent = totals.kcal;
  $('summaryKcalGoal').textContent = `de ${g.kcal} kcal`;

  const circumference = 2 * Math.PI * 50;
  const ratio = Math.min(1, totals.kcal / Math.max(1, g.kcal));
  const ring = $('kcalRingProgress');
  ring.style.strokeDashoffset = String(circumference * (1 - ratio));
  ring.classList.toggle('over', totals.kcal > g.kcal);

  const setBar = (textId, barId, val, goal) => {
    $(textId).textContent = `${val} / ${goal}g`;
    const pct = Math.min(100, Math.round((val / Math.max(1, goal)) * 100));
    $(barId).style.width = `${pct}%`;
  };
  setBar('summaryCarbsText', 'summaryCarbsBar', totals.c, g.carbs);
  setBar('summaryProteinText', 'summaryProteinBar', totals.p, g.protein);
  setBar('summaryFatText', 'summaryFatBar', totals.f, g.fat);
  setBar('summaryFiberText', 'summaryFiberBar', totals.fib, g.fiber);

  const diff = g.kcal - totals.kcal;
  $('kcalRemainingText').textContent =
    diff >= 0
      ? `Restam ${diff} kcal para a meta diária`
      : `Passou ${Math.abs(diff)} kcal da meta diária`;

  const mTot = Math.max(1, totals.c * 4 + totals.p * 4 + totals.f * 9);
  const cp = totals.kcal ? Math.round(((totals.c * 4) / mTot) * 100) : 0;
  const pp = totals.kcal ? Math.round(((totals.p * 4) / mTot) * 100) : 0;
  const fp = totals.kcal ? Math.max(0, 100 - cp - pp) : 0;
  $('macroSplitText').textContent = `C ${cp}% • P ${pp}% • G ${fp}%`;

  const drWrap = $('dailyRichList');
  if (totals.topRich.length) {
    drWrap.innerHTML = totals.topRich
      .map(([name, count]) => `<span class="rich-tag altissimo">✓ ${escapeHtml(name)}${count > 1 ? ` (${count}x)` : ''}</span>`)
      .join('');
  } else {
    drWrap.innerHTML = `<span class="muted small-text">Adicione alimentos para ver selênio, vitaminas, fibras e minerais somados no seu dia.</span>`;
  }

  // Render 4 meal cards
  const stack = $('mealsStack');
  stack.innerHTML = MEALS.map((meal) => {
    const items = state.entries.filter((e) => e.meal_type === meal.id);
    let mKcal = 0, mC = 0, mP = 0, mF = 0;
    const rowsHtml = items
      .map((e) => {
        const food = findFood(e.food_source || 'catalog', e.food_id);
        const n = food ? calcNutrition(food, e.grams) : { kcal: 0, c: 0, p: 0, f: 0 };
        mKcal += n.kcal;
        mC += n.c;
        mP += n.p;
        mF += n.f;
        return `
          <div class="meal-entry">
            <div class="me-info">
              <p class="me-name">${escapeHtml(e.food_name)}</p>
              <div class="me-detail">${e.grams}g • C ${n.c}g · P ${n.p}g · G ${n.f}g</div>
            </div>
            <div class="me-right">
              <span class="me-kcal">${n.kcal} kcal</span>
              <button type="button" class="mini-icon-btn" data-edit="${e.id}" title="Editar gramas" aria-label="Editar gramas">✎</button>
              <button type="button" class="mini-icon-btn danger" data-del="${e.id}" title="Remover" aria-label="Remover alimento">×</button>
            </div>
          </div>
        `;
      })
      .join('');

    return `
      <div class="meal-card">
        <div class="meal-head">
          <div>
            <div class="meal-title">${meal.icon} ${meal.label}</div>
            <div class="meal-sub">${Math.round(mKcal)} kcal • C ${Math.round(mC)}g · P ${Math.round(mP)}g · G ${Math.round(mF)}g</div>
          </div>
          <button type="button" class="btn secondary small" data-add-meal="${meal.id}">+ Adicionar</button>
        </div>
        <div class="meal-items">
          ${items.length ? rowsHtml : `<div class="meal-empty">Nenhum alimento registrado nesta refeição.</div>`}
        </div>
      </div>
    `;
  }).join('');

  stack.querySelectorAll('[data-add-meal]').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.targetMeal = btn.dataset.addMeal;
      setView('catalog');
      updateMealTargetBanner();
      $('catalogSearch').focus();
    });
  });

  stack.querySelectorAll('[data-edit]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const entry = state.entries.find((e) => String(e.id) === String(btn.dataset.edit));
      if (!entry) return;
      const val = window.prompt(`Nova quantidade em gramas para "${entry.food_name}":`, String(entry.grams));
      if (val === null) return;
      const grams = Math.round(Number(String(val).replace(',', '.')));
      if (!grams || grams <= 0 || grams > 10000) {
        showToast('Informe um valor válido em gramas.');
        return;
      }
      await handleUpdateEntryGrams(entry.id, grams);
    });
  });

  stack.querySelectorAll('[data-del]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      await handleDeleteEntry(btn.dataset.del);
    });
  });

  updateHeaderKcal();
}

// My Foods render
function renderMine() {
  const favFoods = [...state.favSet]
    .map((key) => {
      const [src, id] = key.split(':');
      return findFood(src, id);
    })
    .filter(Boolean);

  $('favsCountPill').textContent = favFoods.length;
  const fList = $('favoritesList');
  fList.innerHTML = favFoods.length
    ? favFoods
        .map(
          (f) => `
        <div class="compact-row">
          <div class="compact-row-main" data-open-src="${f.source}" data-open-id="${escapeHtml(f.id)}">
            <strong>${escapeHtml(f.name)}</strong>
            <span>${f.kcal} kcal/100g • C ${f.c}g · P ${f.p}g · G ${f.f}g</span>
          </div>
          <button type="button" class="btn secondary small" data-open-src="${f.source}" data-open-id="${escapeHtml(f.id)}">Abrir</button>
        </div>`
        )
        .join('')
    : `<div class="empty-state">Toque na estrela (☆) dentro de qualquer alimento para salvá-lo aqui.</div>`;

  fList.querySelectorAll('[data-open-id]').forEach((el) => {
    el.addEventListener('click', () => {
      const food = findFood(el.dataset.openSrc, el.dataset.openId);
      if (food) openFoodModal(food);
    });
  });

  $('customCountPill').textContent = state.customFoods.length;
  const cList = $('customFoodsList');
  cList.innerHTML = state.customFoods.length
    ? state.customFoods
        .map(
          (f) => `
        <div class="compact-row">
          <div class="compact-row-main" data-open-src="custom" data-open-id="${escapeHtml(f.id)}">
            <strong>${escapeHtml(f.name)}</strong>
            <span>${f.kcal} kcal/100g • C ${f.c}g · P ${f.p}g · G ${f.f}g</span>
          </div>
          <button type="button" class="mini-icon-btn danger" data-del-custom="${escapeHtml(f.id)}" title="Excluir">×</button>
        </div>`
        )
        .join('')
    : `<div class="empty-state">Cadastre suas receitas ou alimentos de marca clicando em <strong>+ Novo alimento</strong>.</div>`;

  cList.querySelectorAll('[data-open-id]').forEach((el) => {
    el.addEventListener('click', () => {
      const food = findFood('custom', el.dataset.openId);
      if (food) openFoodModal(food);
    });
  });

  cList.querySelectorAll('[data-del-custom]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      if (!confirm('Excluir este alimento personalizado?')) return;
      await handleDeleteCustomFood(btn.dataset.delCustom);
    });
  });
}

// Account & Goals render
function renderAccount() {
  const signedIn = !!state.user;
  $('authSignedOut').classList.toggle('hidden', signedIn);
  $('authSignedIn').classList.toggle('hidden', !signedIn);

  const pill = $('syncStatusBtn');
  pill.classList.toggle('online', signedIn);
  $('syncStatusLabel').textContent = signedIn ? 'Nuvem' : 'Local';

  if (signedIn) {
    $('userEmailDisplay').textContent = state.user.email || '';
    $('statCloudMeals').textContent = state.entries.length;
    $('statCloudFavs').textContent = state.favSet.size;
    $('statCloudCustom').textContent = state.customFoods.length;

    const hasLocal =
      readLocal(LOCAL_KEYS.entries, []).length > 0 ||
      readLocal(LOCAL_KEYS.favs, []).length > 0 ||
      readLocal(LOCAL_KEYS.custom, []).length > 0;
    $('migrateLocalBtn').classList.toggle('hidden', !hasLocal);
  }

  $('goalKcal').value = state.goals.kcal;
  $('goalCarbs').value = state.goals.carbs;
  $('goalProtein').value = state.goals.protein;
  $('goalFat').value = state.goals.fat;
  $('goalFiber').value = state.goals.fiber;
}

// Data Loading (Cloud vs Local)
async function refreshUserData() {
  if (state.user) {
    try {
      const [goalsRow, entries, favs, customRows] = await Promise.all([
        api.fetchGoals(state.user.id),
        api.fetchMealEntries(state.user.id, state.selectedDate),
        api.fetchFavorites(state.user.id),
        api.fetchCustomFoods(state.user.id)
      ]);
      state.goals = goalsRow
        ? {
            kcal: goalsRow.kcal_goal,
            carbs: Number(goalsRow.carbs_goal_g),
            protein: Number(goalsRow.protein_goal_g),
            fat: Number(goalsRow.fat_goal_g),
            fiber: Number(goalsRow.fiber_goal_g)
          }
        : { ...DEFAULT_GOALS };
      state.entries = entries;
      state.favSet = new Set(favs.map((f) => `${f.food_source}:${f.food_id}`));
      state.customFoods = customRows.map(mapCustomRow);
    } catch (err) {
      console.error('Erro ao sincronizar Supabase:', err);
      showToast('Erro ao sincronizar com a nuvem. Tente novamente.');
    }
  } else {
    state.goals = readLocal(LOCAL_KEYS.goals, { ...DEFAULT_GOALS });
    const allEntries = readLocal(LOCAL_KEYS.entries, []);
    state.entries = allEntries.filter((e) => e.entry_date === state.selectedDate);
    state.favSet = new Set(readLocal(LOCAL_KEYS.favs, []));
    state.customFoods = readLocal(LOCAL_KEYS.custom, []).map(mapCustomRow);
  }

  updateHeaderKcal();
  renderCatalog();
  if (state.view === 'diary') renderDiary();
  if (state.view === 'mine') renderMine();
  if (state.view === 'account') renderAccount();
}

// Actions
async function handleAddFoodToDiary() {
  const food = state.modalFood;
  if (!food) return;
  const grams = Math.max(1, Number($('gramsInput').value) || state.modalGrams || 100);
  const mealType = $('mMealSelect').value;

  const entry = {
    entry_date: state.selectedDate,
    meal_type: mealType,
    food_source: food.source,
    food_id: String(food.id),
    food_name: food.name,
    grams,
    measure_label: state.modalMeasureLabel || `${grams} g`
  };

  try {
    if (state.user) {
      const saved = await api.addMealEntry(state.user.id, entry);
      state.entries.push(saved);
    } else {
      const all = readLocal(LOCAL_KEYS.entries, []);
      const localEntry = { ...entry, id: `loc-${Date.now()}-${Math.random().toString(36).slice(2, 6)}` };
      all.push(localEntry);
      writeLocal(LOCAL_KEYS.entries, all);
      state.entries.push(localEntry);
    }
    const mealName = MEALS.find((m) => m.id === mealType)?.label || mealType;
    closeFoodModal();
    updateHeaderKcal();
    if (state.view === 'diary') renderDiary();
    showToast(`Adicionado em ${mealName}!`);
  } catch (err) {
    console.error(err);
    showToast('Não foi possível adicionar o alimento.');
  }
}

async function handleUpdateEntryGrams(id, grams) {
  try {
    if (state.user) {
      const updated = await api.updateMealEntryGrams(state.user.id, id, grams);
      state.entries = state.entries.map((e) => (String(e.id) === String(id) ? updated : e));
    } else {
      const all = readLocal(LOCAL_KEYS.entries, []).map((e) =>
        String(e.id) === String(id) ? { ...e, grams, measure_label: `${grams} g` } : e
      );
      writeLocal(LOCAL_KEYS.entries, all);
      state.entries = all.filter((e) => e.entry_date === state.selectedDate);
    }
    renderDiary();
    showToast('Quantidade atualizada!');
  } catch (err) {
    console.error(err);
    showToast('Erro ao atualizar quantidade.');
  }
}

async function handleDeleteEntry(id) {
  try {
    if (state.user) {
      await api.deleteMealEntry(state.user.id, id);
      state.entries = state.entries.filter((e) => String(e.id) !== String(id));
    } else {
      const all = readLocal(LOCAL_KEYS.entries, []).filter((e) => String(e.id) !== String(id));
      writeLocal(LOCAL_KEYS.entries, all);
      state.entries = all.filter((e) => e.entry_date === state.selectedDate);
    }
    renderDiary();
    showToast('Item removido.');
  } catch (err) {
    console.error(err);
    showToast('Erro ao remover item.');
  }
}

async function handleToggleFavorite() {
  const food = state.modalFood;
  if (!food) return;
  const key = `${food.source}:${food.id}`;
  const willBeFav = !state.favSet.has(key);
  try {
    if (state.user) {
      await api.setFavorite(state.user.id, food.source, food.id, willBeFav);
    }
    if (willBeFav) state.favSet.add(key);
    else state.favSet.delete(key);
    if (!state.user) writeLocal(LOCAL_KEYS.favs, [...state.favSet]);
    updateModalFavBtn();
    renderCatalog();
    if (state.view === 'mine') renderMine();
    showToast(willBeFav ? 'Salvo nos favoritos ★' : 'Removido dos favoritos');
  } catch (err) {
    console.error(err);
    showToast('Erro ao atualizar favorito.');
  }
}

async function handleSaveCustomFood(e) {
  e.preventDefault();
  const payload = {
    name: $('cfName').value.trim(),
    kcal: Number($('cfKcal').value),
    carbs: Number($('cfCarbs').value),
    protein: Number($('cfProtein').value),
    fat: Number($('cfFat').value),
    fiber: Number($('cfFiber').value || 0),
    portionLabel: $('cfPortionLabel').value.trim() || null,
    portionGrams: $('cfPortionGrams').value ? Number($('cfPortionGrams').value) : null,
    richIn: $('cfRich').value
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean)
      .slice(0, 6)
  };
  if (!payload.name) return;

  try {
    if (state.user) {
      const saved = await api.createCustomFood(state.user.id, payload);
      state.customFoods.unshift(mapCustomRow(saved));
    } else {
      const localList = readLocal(LOCAL_KEYS.custom, []);
      const row = {
        id: `cf-${Date.now()}`,
        name: payload.name,
        kcal: payload.kcal,
        carbs_g: payload.carbs,
        protein_g: payload.protein,
        fat_g: payload.fat,
        fiber_g: payload.fiber,
        rich_in: payload.richIn,
        portion_label: payload.portionLabel,
        portion_grams: payload.portionGrams
      };
      localList.unshift(row);
      writeLocal(LOCAL_KEYS.custom, localList);
      state.customFoods.unshift(mapCustomRow(row));
    }
    $('customFoodForm').reset();
    $('customFoodModal').classList.add('hidden');
    renderMine();
    renderCatalog();
    showToast('Alimento cadastrado com sucesso!');
  } catch (err) {
    console.error(err);
    showToast('Erro ao salvar alimento.');
  }
}

async function handleDeleteCustomFood(id) {
  try {
    if (state.user) {
      await api.deleteCustomFood(state.user.id, id);
    } else {
      const localList = readLocal(LOCAL_KEYS.custom, []).filter((f) => String(f.id) !== String(id));
      writeLocal(LOCAL_KEYS.custom, localList);
    }
    state.customFoods = state.customFoods.filter((f) => String(f.id) !== String(id));
    renderMine();
    renderCatalog();
    showToast('Alimento excluído.');
  } catch (err) {
    console.error(err);
    showToast('Erro ao excluir alimento.');
  }
}

async function handleSaveGoals(e) {
  e.preventDefault();
  const next = {
    kcal: Math.round(Number($('goalKcal').value)),
    carbs: Number($('goalCarbs').value),
    protein: Number($('goalProtein').value),
    fat: Number($('goalFat').value),
    fiber: Number($('goalFiber').value)
  };
  try {
    if (state.user) {
      await api.upsertGoals(state.user.id, next);
    } else {
      writeLocal(LOCAL_KEYS.goals, next);
    }
    state.goals = next;
    renderDiary();
    showToast(state.user ? 'Metas salvas na nuvem!' : 'Metas salvas neste aparelho!');
  } catch (err) {
    console.error(err);
    showToast('Erro ao salvar metas.');
  }
}

function applySuggestedGoals() {
  const sex = $('calcSex').value;
  const age = Number($('calcAge').value) || 30;
  const weight = Number($('calcWeight').value) || 75;
  const height = Number($('calcHeight').value) || 173;
  const act = Number($('calcActivity').value) || 1.55;
  const obj = $('calcObjective').value;

  const bmr = sex === 'M'
    ? 10 * weight + 6.25 * height - 5 * age + 5
    : 10 * weight + 6.25 * height - 5 * age - 161;
  let tdee = bmr * act;
  if (obj === 'cut') tdee *= 0.82;
  if (obj === 'bulk') tdee *= 1.12;

  const kcal = Math.round(tdee / 10) * 10;
  const protein = Math.round(weight * (obj === 'cut' ? 2.0 : obj === 'bulk' ? 1.8 : 1.6));
  const fat = Math.round((kcal * 0.27) / 9);
  const carbs = Math.max(40, Math.round((kcal - protein * 4 - fat * 9) / 4));
  const fiber = Math.max(25, Math.round((kcal / 1000) * 14));

  $('goalKcal').value = kcal;
  $('goalCarbs').value = carbs;
  $('goalProtein').value = protein;
  $('goalFat').value = fat;
  $('goalFiber').value = fiber;
  showToast('Sugestão calculada! Clique em "Salvar metas".');
}

async function handleAuthSubmit(e) {
  e.preventDefault();
  const email = $('authEmail').value.trim();
  const password = $('authPassword').value;
  const msgEl = $('authMessage');
  const btn = $('authSubmitBtn');
  msgEl.classList.add('hidden');
  btn.disabled = true;

  try {
    if (state.authMode === 'signup') {
      const res = await api.signUp(email, password);
      if (!res.session) {
        msgEl.textContent = 'Conta criada! Verifique seu e-mail para confirmar o cadastro e depois faça login.';
        msgEl.className = 'form-msg ok';
        msgEl.classList.remove('hidden');
      } else {
        showToast('Conta criada e conectada!');
      }
    } else {
      await api.signIn(email, password);
      showToast('Bem-vindo de volta!');
    }
  } catch (err) {
    let text = err.message || 'Erro de autenticação.';
    if (text.includes('Invalid login credentials')) text = 'E-mail ou senha incorretos.';
    if (text.includes('User already registered')) text = 'Este e-mail já está cadastrado. Use a aba "Entrar".';
    if (text.includes('Email not confirmed')) text = 'Confirme seu e-mail antes de entrar (veja a caixa de entrada ou spam).';
    msgEl.textContent = text;
    msgEl.className = 'form-msg error';
    msgEl.classList.remove('hidden');
  } finally {
    btn.disabled = false;
  }
}

async function handleMigrateLocalToCloud() {
  if (!state.user) return;
  const locEntries = readLocal(LOCAL_KEYS.entries, []);
  const locFavs = readLocal(LOCAL_KEYS.favs, []);
  const locCustom = readLocal(LOCAL_KEYS.custom, []);
  try {
    for (const c of locCustom) {
      await api.createCustomFood(state.user.id, {
        name: c.name,
        kcal: c.kcal,
        carbs: c.carbs_g,
        protein: c.protein_g,
        fat: c.fat_g,
        fiber: c.fiber_g,
        portionLabel: c.portion_label,
        portionGrams: c.portion_grams,
        richIn: c.rich_in || []
      });
    }
    for (const key of locFavs) {
      const [src, id] = key.split(':');
      if (src === 'catalog') await api.setFavorite(state.user.id, src, id, true);
    }
    for (const e of locEntries) {
      if (e.food_source === 'catalog') {
        await api.addMealEntry(state.user.id, e);
      }
    }
    localStorage.removeItem(LOCAL_KEYS.entries);
    localStorage.removeItem(LOCAL_KEYS.favs);
    localStorage.removeItem(LOCAL_KEYS.custom);
    await refreshUserData();
    showToast('Dados locais enviados para a nuvem!');
  } catch (err) {
    console.error(err);
    showToast('Erro ao migrar parte dos dados locais.');
  }
}

// Event bindings
function bindEvents() {
  document.querySelectorAll('.nav-tab, .bnav-item').forEach((btn) => {
    btn.addEventListener('click', () => {
      setView(btn.dataset.view);
      updateMealTargetBanner();
    });
  });

  $('syncStatusBtn').addEventListener('click', () => setView('account'));
  $('quickAddMealBtn').addEventListener('click', () => setView('diary'));
  $('clearMealTargetBtn').addEventListener('click', () => {
    state.targetMeal = null;
    updateMealTargetBanner();
    setView('diary');
  });

  $('catalogSearch').addEventListener('input', (e) => {
    state.query = e.target.value;
    state.pageLimit = 48;
    $('clearSearchBtn').classList.toggle('hidden', !state.query);
    renderCatalog();
    $('resetFiltersBtn').classList.toggle(
      'hidden',
      !(state.category !== 'all' || !!state.richFilter || !!state.query || state.onlyFavs)
    );
  });

  $('clearSearchBtn').addEventListener('click', () => {
    state.query = '';
    $('catalogSearch').value = '';
    $('clearSearchBtn').classList.add('hidden');
    renderCatalog();
  });

  $('onlyFavsToggle').addEventListener('change', (e) => {
    state.onlyFavs = e.target.checked;
    state.pageLimit = 48;
    renderFilterChips();
    renderCatalog();
  });

  $('resetFiltersBtn').addEventListener('click', resetFilters);
  $('loadMoreBtn').addEventListener('click', () => {
    state.pageLimit += 48;
    renderCatalog();
  });

  // Diary dates
  $('prevDayBtn').addEventListener('click', async () => {
    state.selectedDate = addDays(state.selectedDate, -1);
    await refreshUserData();
  });
  $('nextDayBtn').addEventListener('click', async () => {
    state.selectedDate = addDays(state.selectedDate, 1);
    await refreshUserData();
  });
  $('diaryDateInput').addEventListener('change', async (e) => {
    if (e.target.value) {
      state.selectedDate = e.target.value;
      await refreshUserData();
    }
  });

  // Food modal
  $('closeFoodModalBtn').addEventListener('click', closeFoodModal);
  $('foodModal').addEventListener('click', (e) => {
    if (e.target === $('foodModal')) closeFoodModal();
  });
  $('foodFavBtn').addEventListener('click', handleToggleFavorite);
  $('gramsSlider').addEventListener('input', (e) => {
    state.modalGrams = Number(e.target.value);
    state.modalMeasureLabel = `${state.modalGrams} g`;
    $('gramsInput').value = state.modalGrams;
    document.querySelectorAll('.measure-chip').forEach((b) => b.classList.remove('active'));
    updateFoodModalNutrition();
  });
  $('gramsInput').addEventListener('input', (e) => {
    const v = Math.max(1, Number(e.target.value) || 1);
    state.modalGrams = v;
    state.modalMeasureLabel = `${v} g`;
    $('gramsSlider').value = Math.min(400, v);
    document.querySelectorAll('.measure-chip').forEach((b) => b.classList.remove('active'));
    updateFoodModalNutrition();
  });
  $('addFoodToDiaryBtn').addEventListener('click', handleAddFoodToDiary);

  // Custom food modal
  $('openCustomFoodBtn').addEventListener('click', () => $('customFoodModal').classList.remove('hidden'));
  $('closeCustomFoodModalBtn').addEventListener('click', () => $('customFoodModal').classList.add('hidden'));
  $('customFoodModal').addEventListener('click', (e) => {
    if (e.target === $('customFoodModal')) $('customFoodModal').classList.add('hidden');
  });
  $('customFoodForm').addEventListener('submit', handleSaveCustomFood);

  // Auth
  document.querySelectorAll('.auth-tab').forEach((tab) => {
    tab.addEventListener('click', () => {
      state.authMode = tab.dataset.authMode;
      document.querySelectorAll('.auth-tab').forEach((t) => t.classList.toggle('active', t === tab));
      $('authSubmitBtn').textContent = state.authMode === 'signup' ? 'Criar conta gratuita' : 'Entrar na minha conta';
      $('authPassword').autocomplete = state.authMode === 'signup' ? 'new-password' : 'current-password';
      $('authMessage').classList.add('hidden');
    });
  });
  $('authForm').addEventListener('submit', handleAuthSubmit);
  $('signOutBtn').addEventListener('click', async () => {
    await api.signOut();
    showToast('Você saiu da sua conta.');
  });
  $('migrateLocalBtn').addEventListener('click', handleMigrateLocalToCloud);

  // Goals
  $('toggleGoalCalcBtn').addEventListener('click', () => {
    $('goalCalcBox').classList.toggle('hidden');
  });
  $('applyCalcGoalsBtn').addEventListener('click', applySuggestedGoals);
  $('goalsForm').addEventListener('submit', handleSaveGoals);

  // PWA install prompt
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    state.deferredInstallPrompt = e;
    $('installPwaBtn').classList.remove('hidden');
  });
  $('installPwaBtn').addEventListener('click', async () => {
    if (!state.deferredInstallPrompt) return;
    state.deferredInstallPrompt.prompt();
    await state.deferredInstallPrompt.userChoice;
    state.deferredInstallPrompt = null;
    $('installPwaBtn').classList.add('hidden');
  });

  // Escape closes modals
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      closeFoodModal();
      $('customFoodModal').classList.add('hidden');
    }
  });
}

// Init
async function init() {
  bindEvents();
  renderFilterChips();

  try {
    const cat = await loadCatalog();
    state.catalogFoods = cat.foods;
    state.foodIndex = new Map(cat.foods.map((f) => [String(f.id), f]));
    $('catalogCountLabel').textContent = cat.count;
  } catch (err) {
    console.error(err);
    $('resultsCount').textContent = 'Erro ao carregar catálogo de alimentos.';
  }

  try {
    const session = await api.getSession();
    state.user = session?.user || null;
  } catch {
    state.user = null;
  }

  await refreshUserData();

  api.onAuthStateChange(async (session) => {
    const nextUser = session?.user || null;
    const changed = (nextUser?.id || null) !== (state.user?.id || null);
    state.user = nextUser;
    if (changed) {
      await refreshUserData();
    } else {
      renderAccount();
    }
  });

  if ('serviceWorker' in navigator && location.protocol.startsWith('http')) {
    navigator.serviceWorker.register('./sw.js').catch(() => {});
  }
}

init();
