import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.49.4/+esm';
import { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } from './config.js';

export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true
  }
});

// Auth helpers
export async function getSession() {
  const { data, error } = await supabase.auth.getSession();
  if (error) throw error;
  return data.session;
}

export function onAuthStateChange(callback) {
  return supabase.auth.onAuthStateChange((_event, session) => callback(session));
}

export async function signUp(email, password) {
  const { data, error } = await supabase.auth.signUp({
    email,
    password,
    options: {
      emailRedirectTo: window.location.origin + window.location.pathname
    }
  });
  if (error) throw error;
  return data;
}

export async function signIn(email, password) {
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) throw error;
  return data;
}

export async function signOut() {
  const { error } = await supabase.auth.signOut();
  if (error) throw error;
}

// Goals
export async function fetchGoals(userId) {
  const { data, error } = await supabase
    .from('user_goals')
    .select('kcal_goal, carbs_goal_g, protein_goal_g, fat_goal_g, fiber_goal_g')
    .eq('user_id', userId)
    .maybeSingle();
  if (error) throw error;
  return data;
}

export async function upsertGoals(userId, goals) {
  const payload = {
    user_id: userId,
    kcal_goal: Math.round(Number(goals.kcal)),
    carbs_goal_g: Number(goals.carbs),
    protein_goal_g: Number(goals.protein),
    fat_goal_g: Number(goals.fat),
    fiber_goal_g: Number(goals.fiber),
    updated_at: new Date().toISOString()
  };
  const { data, error } = await supabase
    .from('user_goals')
    .upsert(payload, { onConflict: 'user_id' })
    .select()
    .single();
  if (error) throw error;
  return data;
}

// Meal entries
export async function fetchMealEntries(userId, dateStr) {
  const { data, error } = await supabase
    .from('meal_entries')
    .select('id, entry_date, meal_type, food_source, food_id, food_name, grams, measure_label, created_at')
    .eq('user_id', userId)
    .eq('entry_date', dateStr)
    .order('created_at', { ascending: true });
  if (error) throw error;
  return data || [];
}

export async function addMealEntry(userId, entry) {
  const { data, error } = await supabase
    .from('meal_entries')
    .insert({
      user_id: userId,
      entry_date: entry.entry_date,
      meal_type: entry.meal_type,
      food_source: entry.food_source || 'catalog',
      food_id: String(entry.food_id),
      food_name: entry.food_name,
      grams: Number(entry.grams),
      measure_label: entry.measure_label || null
    })
    .select()
    .single();
  if (error) throw error;
  return data;
}

export async function updateMealEntryGrams(userId, id, grams) {
  const { data, error } = await supabase
    .from('meal_entries')
    .update({ grams: Number(grams), measure_label: `${grams} g` })
    .eq('id', id)
    .eq('user_id', userId)
    .select()
    .single();
  if (error) throw error;
  return data;
}

export async function deleteMealEntry(userId, id) {
  const { error } = await supabase
    .from('meal_entries')
    .delete()
    .eq('id', id)
    .eq('user_id', userId);
  if (error) throw error;
}

// Favorites
export async function fetchFavorites(userId) {
  const { data, error } = await supabase
    .from('favorite_foods')
    .select('food_source, food_id')
    .eq('user_id', userId);
  if (error) throw error;
  return data || [];
}

export async function setFavorite(userId, foodSource, foodId, isFav) {
  if (isFav) {
    const { error } = await supabase
      .from('favorite_foods')
      .upsert(
        { user_id: userId, food_source: foodSource, food_id: String(foodId) },
        { onConflict: 'user_id,food_source,food_id' }
      );
    if (error) throw error;
  } else {
    const { error } = await supabase
      .from('favorite_foods')
      .delete()
      .eq('user_id', userId)
      .eq('food_source', foodSource)
      .eq('food_id', String(foodId));
    if (error) throw error;
  }
}

// Custom foods
export async function fetchCustomFoods(userId) {
  const { data, error } = await supabase
    .from('custom_foods')
    .select('*')
    .eq('user_id', userId)
    .order('created_at', { ascending: false });
  if (error) throw error;
  return data || [];
}

export async function createCustomFood(userId, food) {
  const { data, error } = await supabase
    .from('custom_foods')
    .insert({
      user_id: userId,
      name: food.name,
      category: 'Meus alimentos',
      kcal: Number(food.kcal),
      carbs_g: Number(food.carbs),
      protein_g: Number(food.protein),
      fat_g: Number(food.fat),
      fiber_g: Number(food.fiber || 0),
      rich_in: food.richIn || [],
      portion_label: food.portionLabel || null,
      portion_grams: food.portionGrams ? Number(food.portionGrams) : null
    })
    .select()
    .single();
  if (error) throw error;
  return data;
}

export async function deleteCustomFood(userId, id) {
  const { error } = await supabase
    .from('custom_foods')
    .delete()
    .eq('id', id)
    .eq('user_id', userId);
  if (error) throw error;
}
