#!/usr/bin/env python3
"""Генерирует docs/tools.txt — справочник встроенного кухонного инвентаря.

Запуск из корня проекта:
    python3 tool/export_tools.py

Файл нужен при замене временных рецептов на постоянные: если инструмент
уже есть в этом списке, его не нужно создавать заново — достаточно
использовать то же название.
"""

import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets', 'seed', 'tools.json')
RECIPES = os.path.join(ROOT, 'assets', 'seed', 'recipes.json')
OUT = os.path.join(ROOT, 'docs', 'tools.txt')

with open(SRC, encoding='utf-8') as f:
    items = json.load(f)

# Сколько рецептов используют каждый инструмент — полезно при чистке списка.
usage = {}
try:
    with open(RECIPES, encoding='utf-8') as f:
        recipes = json.load(f)
    for r in recipes:
        for t in r.get('tools', []):
            usage[t] = usage.get(t, 0) + 1
except FileNotFoundError:
    recipes = []

items.sort(key=lambda t: t['name'].lower())

lines = []
lines.append('KAROTO — ВСТРОЕННЫЙ КУХОННЫЙ ИНВЕНТАРЬ')
lines.append('=' * 62)
lines.append('')
lines.append('Источник: assets/seed/tools.json')
lines.append('Всего инструментов: %d' % len(items))
if recipes:
    lines.append('Рецептов во временном наборе: %d' % len(recipes))
lines.append('')
lines.append('Инвентарь — жёсткий фильтр поиска: рецепт, требующий')
lines.append('инструмент, которого нет у пользователя, не показывается')
lines.append('никогда, даже при 100% совпадении продуктов.')
lines.append('')
lines.append('-' * 62)
lines.append('%-34s %s' % ('НАЗВАНИЕ', 'В РЕЦЕПТАХ'))
lines.append('-' * 62)

for it in items:
    name = it['name']
    count = usage.get(it['id'], 0)
    mark = str(count) if count else '—'
    lines.append('%-34s %s' % (name, mark))

lines.append('-' * 62)
lines.append('')
lines.append('Примечания')
lines.append('-' * 62)
lines.append('• Название — ключ: в базе оно уникально, повторное создание')
lines.append('  инструмента с тем же названием отклоняется.')
lines.append('• Колонка «В рецептах» показывает, сколько временных рецептов')
lines.append('  ссылаются на инструмент. Прочерк означает, что он объявлен,')
lines.append('  но пока нигде не используется.')
lines.append('• Пользователь отмечает владение инструментом в разделе')
lines.append('  «Кухонный инвентарь»; список пополняется своими записями')
lines.append('  в настройках.')
lines.append('')
lines.append('Сгенерировано из seed-данных. Не редактируйте вручную —')
lines.append('правьте assets/seed/tools.json и запускайте')
lines.append('python3 tool/export_tools.py заново.')

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')

print('written %s (%d tools)' % (OUT, len(items)))
