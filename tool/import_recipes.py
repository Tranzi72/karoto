#!/usr/bin/env python3
"""Собирает assets/seed/recipes.json из таблицы docs/recipes/Recipes_list.xlsx.

Запуск из корня проекта:
    python3 tool/import_recipes.py

Источник правды для встроенных рецептов — таблица. Формат листов:
Название рецепта | Название ингредиента | Количество | Инвентарь | Тип блюда | Шаги
Первая строка рецепта содержит название и типы; следующие строки — продолжение
списков ингредиентов, инвентаря и шагов. Листы (буквы) значения не имеют —
рецепты сортируются по алфавиту.

Скрипт также дописывает в ingredients.json / tools.json / dish_types.json
недостающие записи и переименовывает существующие ингредиенты под написание
из таблицы (старое имя сохраняется в поле "formerly", чтобы приложение
переименовало строку у уже установленных пользователей, а не создало дубль).
"""

import json
import os
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEED = os.path.join(ROOT, 'assets', 'seed')
SRC = os.path.join(ROOT, 'docs', 'recipes', 'Recipes_list.xlsx')

NS = {'m': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
      'r': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}

UNITS = {'г': 'g', 'кг': 'kg', 'мл': 'ml', 'л': 'l', 'шт': 'piece',
         'ст. л.': 'tbsp', 'ч. л.': 'tsp'}

# Существующие ингредиенты, которые в таблице названы иначе.
RENAME = {
    'luk': 'Лук', 'ogurec': 'Огурцы', 'perec_bolg': 'Болгарский перец',
    'luk_zelenyy': 'Зелёный лук', 'yabloko': 'Яблоки',
    'maslo_rast': 'Подсолнечное масло', 'maslo_sliv': 'Сливочное масло',
    'perec_chernyy': 'Перец', 'pomidor': 'Томат',
    'olivki': 'Маслины консервированные', 'kapusta': 'Капуста',
    'ovsyanka': 'Овсяная крупа',
}

# Единица по умолчанию (для холодильника) и дороговизна 1..10 новых продуктов.
NEW_ING = {
    'Агар-агар': ('g', 5), 'Ананас консервированный': ('piece', 5), 'Арбуз': ('g', 3),
    'Брынза': ('g', 6), 'Ванильный сахар': ('g', 2), 'Варёная сгущёнка': ('g', 5),
    'Вишня': ('g', 5), 'Газированная вода': ('ml', 1), 'Говяжий фарш': ('g', 7),
    'Голубика': ('g', 7), 'Грейпфрут': ('piece', 4), 'Грибы': ('g', 5), 'Зефир': ('piece', 4),
    'Квашеная капуста': ('g', 2), 'Киви': ('piece', 3), 'Клубника': ('g', 6),
    'Кокосовая стружка': ('g', 4), 'Кофе': ('g', 6), 'Крабовые палочки': ('g', 4),
    'Красный лук': ('piece', 2), 'Кукурузная крупа': ('g', 2), 'Кумин': ('g', 4),
    'Кунжут': ('g', 4), 'Куриная грудка': ('g', 5), 'Куриные бёдра': ('g', 4),
    'Куриный фарш': ('g', 5), 'Лаваш': ('piece', 2), 'Лайм': ('piece', 4),
    'Лапша быстрого приготовления': ('piece', 2), 'Лимонная кислота': ('g', 1),
    'Лёд': ('g', 1), 'Мак': ('g', 4), 'Малина': ('g', 7), 'Мандарины': ('piece', 3),
    'Маринованные огурцы': ('piece', 3), 'Молотый красный перец': ('g', 3),
    'Мороженое': ('g', 5), 'Мята': ('g', 3), 'Облепиха': ('g', 6),
    'Оливковое масло': ('ml', 7), 'Панировочные сухари': ('g', 2), 'Пельмени': ('g', 5),
    'Песочное печенье': ('g', 4), 'Печенье': ('g', 3), 'Печенье савоярди': ('g', 7),
    'Плавленый сырок': ('g', 3), 'Растворимый кофе': ('g', 5), 'Рисовая мука': ('g', 4),
    'Сахарная пудра': ('g', 2), 'Свекольная ботва': ('g', 2), 'Сладкий йогурт': ('ml', 4),
    'Сливки 33%': ('ml', 6), 'Слоёное тесто': ('g', 4), 'Сметана 20%': ('g', 4),
    'Солёные огурцы': ('piece', 3), 'Спагетти': ('g', 3), 'Сулугуни': ('g', 7),
    'Сухие дрожжи': ('g', 3), 'Сушёная зелень': ('g', 3), 'Сушёный чеснок': ('g', 3),
    'Творожно-сливочный сыр': ('g', 7), 'Томатный сок': ('ml', 3), 'Тортилья': ('piece', 4),
    'Тостовый хлеб': ('g', 3), 'Тёмный шоколад': ('g', 7), 'Тёртый сыр': ('g', 6),
    'Фундук': ('g', 8), 'Хлопья чили': ('g', 4), 'Черника': ('g', 7),
    'Чёрная смородина': ('g', 6), 'Шпинат': ('g', 5),
}

NEW_TOOLS = {'Миска': 'miska', 'Жаровня': 'zharovnya', 'Кулинарная кисть': 'kist',
             'Миксер': 'mikser', 'Форма для выпечки': 'forma_vypechka',
             'Формочки для печенья': 'formochki_pechenye', 'Формы для кексов': 'formy_keksy'}
NEW_TYPES = {'Ужин': 'uzhin', 'Выпечка': 'vypechka', 'Десерт': 'desert',
             'Салат': 'salat', 'Соус': 'sous'}

TR = dict(zip('абвгдеёжзийклмнопрстуфхцчшщъыьэюя',
              ['a','b','v','g','d','e','e','zh','z','i','y','k','l','m','n','o','p','r',
               's','t','u','f','h','c','ch','sh','sch','','y','','e','yu','ya']))


def slug(name):
    s = ''.join(TR.get(ch, ch) for ch in name.lower())
    return re.sub(r'[^a-z0-9]+', '_', s).strip('_')


def read_xlsx(path):
    z = zipfile.ZipFile(path)
    ss = []
    if 'xl/sharedStrings.xml' in z.namelist():
        for si in ET.fromstring(z.read('xl/sharedStrings.xml')).findall('m:si', NS):
            ss.append(''.join(t.text or '' for t in si.iter('{%s}t' % NS['m'])))
    wb = ET.fromstring(z.read('xl/workbook.xml'))
    rels = {x.get('Id'): x.get('Target')
            for x in ET.fromstring(z.read('xl/_rels/workbook.xml.rels'))}
    recipes = []
    for sheet in wb.find('m:sheets', NS):
        target = rels[sheet.get('{%s}id' % NS['r'])].lstrip('/')
        if not target.startswith('xl/'):
            target = 'xl/' + target
        cur = None
        for row in ET.fromstring(z.read(target)).iter('{%s}row' % NS['m']):
            if row.get('r') == '1':
                continue
            d = {}
            for c in row.findall('m:c', NS):
                col = re.match(r'[A-Z]+', c.get('r')).group()
                v, inl = c.find('m:v', NS), c.find('m:is', NS)
                if c.get('t') == 's' and v is not None:
                    d[col] = ss[int(v.text)]
                elif inl is not None:
                    d[col] = ''.join(t.text or '' for t in inl.iter('{%s}t' % NS['m']))
                elif v is not None:
                    d[col] = v.text
            d = {k: v.strip() for k, v in d.items() if v and v.strip()}
            if 'A' in d:
                cur = {'name': d['A'], 'ing': [], 'tools': [], 'types': [], 'steps': []}
                recipes.append(cur)
                if 'E' in d:
                    cur['types'] = [t.strip() for t in d['E'].split(',') if t.strip()]
            if cur is None:
                continue
            if 'B' in d:
                cur['ing'].append((d['B'], d.get('C', '')))
            if 'D' in d:
                cur['tools'].append(d['D'])
            if 'F' in d:
                cur['steps'].append(re.sub(r'^\d+\.\s*', '', d['F']))
    return recipes


def parse_qty(text, where):
    m = re.fullmatch(r'([\d.,]+)\s*(.+)', text)
    if not m or m.group(2) not in UNITS:
        sys.exit(f'Не понял количество "{text}" ({where})')
    return float(m.group(1).replace(',', '.')), UNITS[m.group(2)]


def load(name):
    with open(os.path.join(SEED, name), encoding='utf-8') as f:
        return json.load(f)


def dump(name, obj):
    with open(os.path.join(SEED, name), 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
        f.write('\n')


def main():
    src = read_xlsx(sys.argv[1] if len(sys.argv) > 1 else SRC)
    src.sort(key=lambda r: r['name'].lower().replace('ё', 'е'))
    names = Counter(r['name'] for r in src)
    dupes = [n for n, c in names.items() if c > 1]
    if dupes:
        sys.exit(f'Повторяются названия рецептов: {dupes}')

    ingredients = load('ingredients.json')
    for it in ingredients:
        new = RENAME.get(it['id'])
        if new and it['name'] != new:
            it.setdefault('formerly', [])
            if it['name'] not in it['formerly']:
                it['formerly'].append(it['name'])
            it['name'] = new
    ing_by_name = {it['name']: it['id'] for it in ingredients}

    tools = load('tools.json')
    tool_by_name = {t['name']: t['id'] for t in tools}
    types = load('dish_types.json')
    type_by_name = {t['name']: t['id'] for t in types}

    def ensure(table, by_name, name, make):
        if name not in by_name:
            entry = make(name)
            table.append(entry)
            by_name[name] = entry['id']
        return by_name[name]

    def make_ing(name):
        if name not in NEW_ING:
            sys.exit(f'Новый ингредиент "{name}": добавьте его в NEW_ING')
        unit, aff = NEW_ING[name]
        return {'id': slug(name), 'name': name, 'unit': unit, 'affordability': aff}

    def make_tool(name):
        return {'id': NEW_TOOLS.get(name) or slug(name), 'name': name}

    def make_type(name):
        return {'id': NEW_TYPES.get(name) or slug(name), 'name': name}

    out = []
    for n, r in enumerate(src, 1):
        if not r['ing'] or not r['steps']:
            sys.exit(f'У рецепта "{r["name"]}" нет ингредиентов или шагов')
        ings = []
        for name, qty in r['ing']:
            q, u = parse_qty(qty, f'{r["name"]} / {name}')
            ings.append({'ingredient_id': ensure(ingredients, ing_by_name, name, make_ing),
                         'qty': int(q) if q == int(q) else q, 'unit': u})
        out.append({
            'id': f'r{n:03d}',
            'name': r['name'],
            'is_custom': 0,
            'temporary': 0,
            'cook_time_min': None,
            'steps': '\n'.join(f'{i}. {s}' for i, s in enumerate(r['steps'], 1)),
            'ingredients': ings,
            'tools': [ensure(tools, tool_by_name, t, make_tool) for t in r['tools']],
            'types': [ensure(types, type_by_name, t, make_type) for t in r['types']],
        })

    for table, label in ((ingredients, 'ingredients'), (tools, 'tools'), (types, 'dish types')):
        ids = Counter(x['id'] for x in table)
        clash = [i for i, c in ids.items() if c > 1]
        if clash:
            sys.exit(f'Повторяющиеся id в {label}: {clash}')

    dump('ingredients.json', ingredients)
    dump('tools.json', tools)
    dump('dish_types.json', types)
    dump('recipes.json', out)
    print(f'recipes: {len(out)}, ingredients: {len(ingredients)}, '
          f'tools: {len(tools)}, dish types: {len(types)}')


if __name__ == '__main__':
    main()
