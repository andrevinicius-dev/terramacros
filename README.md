# 🌿 TerraMacros — Calculadora de Macronutrientes Brasileira

Aplicativo web responsivo instalável no celular (**PWA**) com tema **Terra / Fazenda** (marrom, verde e linho), catálogo com **674 alimentos brasileiros** embutido direto no app (**0 MB no Supabase**) e sincronização em nuvem usando um **projeto gratuito dedicado** no Supabase.

## O que está incluso
- **Catálogo brasileiro instantâneo (`data/foods-br.json`, ~416 KB):** Tabela TACO (4ª ed. NEPA/UNICAMP) + 77 alimentos populares/regionais (açaí, cupuaçu, pitaya, camu-camu, tapioca, cuscuz, pão de queijo, whey, chia, linhaça, etc.).
- **Destaques "Rico em...":** Além de calorias, carboidratos, proteínas, gorduras e fibras, cada alimento mostra seus principais micronutrientes (ex.: **Castanha-do-pará → altíssimo em Selênio**, Vitamina E e Gorduras Boas).
- **Diário & Calculadora de Macros:** Anel de calorias diárias, barras de progresso de macros, resumo automático de nutrientes em destaque no dia e 4 refeições (Café da Manhã, Almoço, Jantar e Lanches).
- **Meus Alimentos:** Favoritos rápidos e cadastro de receitas/alimentos próprios.
- **Metas & Conta na Nuvem (Supabase):** Projeto dedicado `TerraMacros` (isolado do app de flashcards), com Row Level Security (RLS) em todas as tabelas e calculadora inteligente de metas (Mifflin-St Jeor).

## Como rodar no computador agora
Clique com o botão direito em `start-local.ps1` → **Executar com o PowerShell**, ou rode:
```powershell
powershell -ExecutionPolicy Bypass -File ".\start-local.ps1"
```
Depois abra **http://localhost:8080** no navegador.

## Como instalar no celular (100% grátis)
Publique esta pasta em um serviço estático gratuito com HTTPS (para ativar a instalação PWA):
- **Netlify Drop:** arraste a pasta `terra-macros` em https://app.netlify.com/drop
- **Cloudflare Pages / Vercel / GitHub Pages:** envie os arquivos para um repositório e publique.

Depois abra o link no celular:
- **Android (Chrome):** menu `⋮` → **Instalar aplicativo**
- **iPhone (Safari):** ícone de compartilhar → **Adicionar à Tela de Início**

> **Dica de plano grátis Supabase:** projetos gratuitos que ficam 7 dias seguidos sem nenhum acesso entram em pausa automática (mas seus dados não são apagados — basta clicar em *Restore* no painel do Supabase).
