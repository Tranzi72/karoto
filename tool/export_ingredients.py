#!/usr/bin/env python3
"""Генерирует docs/ingredients.txt — справочник встроенных ингредиентов.

Запуск из корня проекта:
    python3 tool/export_ingredients.py

Файл нужен при замене временных рецептов на постоянные: если ингредиент
уже есть в этом списке, его не нужно создавать заново — достаточно
использовать то же название, единицу измерения и оценку дороговизны.
"""

import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets', 'seed', 'ingredients.json')
OUT = os.path.join(ROOT, 'docs', 'ingredients.txt')

UNIT_RU = {'g': 'г', 'ml': 'мл', 'piece': 'шт'}

with open(SRC, encoding='utf-8') as f:
    items = json.load(f)

# Сортируем по названию, как в приложении.
items.sort(key=lambda i: i['name'].lower())

by_unit = {}
for it in items:
    by_unit.setdefault(it['unit'], 0)
    by_unit[it['unit']] += 1

lines = []
lines.append('KAROTO — ВСТРОЕННЫЕ ИНГРЕДИЕНТЫ')
lines.append('=' * 62)
lines.append('')
lines.append('Источник: assets/seed/ingredients.json')
lines.append('Всего ингредиентов: %d' % len(items))
lines.append('')
lines.append('Единицы измерения по умолчанию:')
for unit in ('g', 'ml', 'piece'):
    if unit in by_unit:
        lines.append('  %-4s (%s) — %d' % (UNIT_RU[unit], unit, by_unit[unit]))
lines.append('')
lines.append('Шкала дороговизны: 1 — как килограмм моркови, 10 — как килограмм')
lines.append('говядины. Значение хранится у ингредиента, а не у рецепта.')
lines.append('')
lines.append('-' * 62)
lines.append('%-34s %-6s %s' % ('НАЗВАНИЕ', 'ЕД.', 'ДОРОГОВИЗНА'))
lines.append('-' * 62)

for it in items:
    name = it['name']
    unit = UNIT_RU.get(it['unit'], it['unit'])
    lines.append('%-34s %-6s %d' % (name, unit, it['affordability']))

lines.append('-' * 62)
lines.append('')
lines.append('Примечания')
lines.append('-' * 62)
lines.append('• Название — ключ: в базе оно уникально, повторное создание')
lines.append('  ингредиента с тем же названием отклоняется.')
lines.append('• Единица измерения задаёт, в чём по умолчанию вводят количество.')
lines.append('  Кг и л в интерфейсе переводятся в г и мл при сохранении.')
lines.append('• Дороговизна используется только для сортировки результатов')
lines.append('  поиска: при равном совпадении рецепты с более дешёвыми')
lines.append('  недостающими продуктами идут выше.')
lines.append('')
lines.append('Сгенерировано из seed-данных. Не редактируйте вручную —')
lines.append('правьте assets/seed/ingredients.json и запускайте')
lines.append('python3 tool/export_ingredients.py заново.')

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')

print('written %s (%d ingredients)' % (OUT, len(items)))
