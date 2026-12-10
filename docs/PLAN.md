# Implementation plan — Kitchen App

Status: awaiting direction on the open questions at the bottom.
Spec: `docs/spec/Kitchen_App_Spec.md` (Tranzi, 2026-11-07).

## 1. Relationship to the original template

The repo was bootstrapped from an MIT-licensed Flutter cooking template, which supplied the
Flutter/Android toolchain, `scripts/build-apk.sh`, the signing setup and CI. That template's
application code and artwork have since been removed; Karoto's `lib/` and assets are its own.

The product this repo now implements is fully offline:

| | Template | Karoto (current) |
| --- | --- | --- |
| Backend | Supabase + edge functions | none, fully offline |
| AI | Gemini/Groq vision, substitutions | none |
| Language | English | Russian primary |
| Theme | dark glassmorphism | light, white + deep sea blue |
| Scope | scan/plan/shop/cook-along | fridge, inventory, recipes, search |

What was kept is the part that actually cost time: the Flutter/Android toolchain,
`scripts/build-apk.sh`, signing setup, CI.

## 2. Architecture

- **State**: Riverpod (already familiar from the template, no backend needed).
- **Storage**: SQLite via `drift` (typed queries, migrations, testable) — not `sqflite` raw.
- **Seed data**: bundled JSON assets (`assets/seed/ingredients.json`, `recipes.json`,
  `tools.json`, `dish_types.json`) imported into SQLite on first launch.
- **Localization**: `flutter_localizations` + ARB. Russian is the source locale; English
  added as a second locale so the repo stays readable for a portfolio.
- **Notifications**: `flutter_local_notifications`, scheduled locally at expiry thresholds.
  No server, no push.
- **Theme**: light default, white background, deep sea blue (`#1B4F72`-family) headers and
  primary buttons, black body text, white on headers/buttons. Open Sans (OFL, Cyrillic subset).
- **Navigation**: `Scaffold` + `endDrawer`-style left drawer at 75% width, triggered by a
  bottom-left «Меню» button; barrier tap and repeat tap close it.

## 3. Data model (draft)

```
ingredient   id, name_ru, name_en, default_unit, affordability (1..10), is_custom
tool         id, name_ru, is_custom
dish_type    id, name_ru, is_custom
recipe       id, name, is_custom, servings, cook_time_sec (nullable), steps (text)
recipe_ing   recipe_id, ingredient_id, qty, unit
recipe_tool  recipe_id, tool_id
recipe_type  recipe_id, dish_type_id
fridge_item  id, ingredient_id, qty, unit, expires_on (nullable)
owned_tool   tool_id
setting      key, value
```

## 4. Matching algorithm (draft, needs confirmation)

1. Filter: drop every recipe requiring a tool not in `owned_tool`. Hard filter, no exceptions.
2. Score: `match% = owned_ingredients / total_ingredients` for the recipe.
3. Drop results below the user's slider threshold (20–90%).
4. Sort:
   a. recipes using an ingredient expiring soon (any) first, grouped under a header;
   b. within that group: match% desc, then name asc;
   c. remaining: match% desc;
   d. ties at 100%: name asc;
   e. ties below 100%: sum of affordability of missing ingredients asc, then name asc.

## 5. Expiry rule (draft, needs confirmation)

Spec says "10% of the listed expiration date (or 1 day left, whichever is bigger)". Reading it as:
notify when `days_remaining <= max(1, 0.10 * shelf_life_days)`, where shelf life is measured
from the date the item was added to the fridge to its expiry date.

## 6. Open questions

1. **App name and package id.** Resolved: `com.karoto.app` / "Karoto" on Android, with the
desktop and web runners renamed to match.
2. **Git remote.** Forgejo at `codehenilol` was mentioned. Need credentials or a push URL;
   GitHub mirror can follow.
3. **Seed recipe database.** Do I write 20–30 recipes to start, or build the schema and leave
   the content to Tranzi?
4. **Unit matching.** If the fridge has 500 g chicken and a recipe wants 2 pieces, do we treat
   that as a match? Options: (a) presence-only matching, quantities are advisory;
   (b) per-ingredient canonical unit with a conversion table; (c) both, with a warning badge.
5. **Bilingual or Russian-only.** English second locale costs little and helps the portfolio
   angle; Russian-only is simpler.
