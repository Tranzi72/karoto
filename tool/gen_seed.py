import json, os, io

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'seed')
os.makedirs(OUT, exist_ok=True)

# id, name_ru, default_unit, affordability
ING = [
 ("morkov","Морковь","g",1),("luk","Лук репчатый","g",1),("kartofel","Картофель","g",1),
 ("kapusta","Капуста белокочанная","g",1),("svekla","Свёкла","g",1),("repa","Репа","g",2),
 ("kabachok","Кабачок","g",2),("tykva","Тыква","g",2),("pomidor","Помидор","g",2),
 ("ogurec","Огурец","g",2),("perec_bolg","Перец болгарский","g",3),("chesnok","Чеснок","g",2),
 ("petrushka","Петрушка","g",2),("ukrop","Укроп","g",2),("luk_zelenyy","Лук зелёный","g",2),
 ("redis","Редис","g",2),("yabloko","Яблоко","g",2),("banan","Банан","piece",3),
 ("apelsin","Апельсин","piece",3),("limon","Лимон","piece",3),("ris","Рис","g",2),
 ("grechka","Гречка","g",2),("makarony","Макароны","g",2),("muka","Мука","g",1),
 ("sahar","Сахар","g",1),("sol","Соль","g",1),("voda","Вода","ml",1),
 ("maslo_rast","Масло растительное","ml",2),("ovsyanka","Овсяные хлопья","g",2),
 ("hleb","Хлеб","g",2),("mолoko_placeholder","", "g",1),
 ("moloko","Молоко","ml",3),("kefir","Кефир","ml",3),("yayca","Яйца","piece",3),
 ("smetana","Сметана","g",4),("tvorog","Творог","g",4),("syr","Сыр","g",6),
 ("maslo_sliv","Масло сливочное","g",5),("yogurt","Йогурт","g",4),
 ("kurica","Куриное филе","g",5),("farsh","Фарш свиной","g",6),("svinina","Свинина","g",7),
 ("minтай","", "g",5),("mintay","Минтай","g",5),("seld","Сельдь","g",4),
 ("tunec","Тунец консервированный","g",5),("krevetki","Креветки","g",8),
 ("shampinyony","", "g",5),("shampinyon","Шампиньоны","g",5),
 ("fasol","Фасоль","g",3),("goroshek","Горошек зелёный","g",3),("kukuruza","Кукуруза","g",3),
 ("tomat_pasta","Томатная паста","g",3),("mayonez","Майонез","g",4),("ketchup","Кетчуп","g",3),
 ("soevyy_sous","Соевый соус","ml",5),("uksus","Уксус","ml",2),("med","Мёд","g",6),
 ("orehi_greckie","Орехи грецкие","g",8),("izyum","Изюм","g",5),("kuraga","Курага","g",6),
 ("chernosliv","Чернослив","g",6),("kakao","Какао","g",5),("shokolad","Шоколад","g",6),
 ("drozhzhi","Дрожжи","g",3),("razryhlitel","Разрыхлитель","g",3),("soda","Сода","g",1),
 ("vanilin","Ванилин","g",4),("korica","Корица","g",4),("lavr","Лавровый лист","piece",2),
 ("perec_chernyy","Перец чёрный","g",2),("paprika","Паприка","g",3),("kurkuma","Куркума","g",4),
 ("imbir","Имбирь","g",5),("bazilik","Базилик","g",4),("oregano","Орегано","g",4),
 ("timyan","Тимьян","g",4),("govyadina","Говядина","g",10),("baranina","Баранина","g",9),
 ("indeyka","Индейка","g",7),("losos","Лосось","g",10),("forel","Форель","g",9),
 ("parmezan","Сыр пармезан","g",9),("mocarella","Сыр моцарелла","g",7),("slivki","Сливки","ml",5),
 ("vino_beloe","Вино белое","ml",7),("mindal","Миндаль","g",9),("fistashki","Фисташки","g",9),
 ("kedrovye","Кедровые орехи","g",10),("maskarpone","Маскарпоне","g",8),("rikotta","Рикотта","g",8),
 ("proshutto","Прошутто","g",9),("bekon","Бекон","g",7),("kolbasa","Колбаса","g",6),
 ("sosiski","Сосиски","piece",5),("vetчина","", "g",6),("vetchina","Ветчина","g",6),
 ("krahmal","Крахмал","g",2),("zhelatin","Желатин","g",4),("sguschenka","Сгущённое молоко","g",5),
 ("povidlo","Повидло","g",4),("krupa_mannaya","Манная крупа","g",2),("perlovka","Перловка","g",2),
 ("bulgur","Булгур","g",3),("kuskus","Кускус","g",3),("chechevica","Чечевица","g",3),
 ("nori","Нори","piece",8),("avokado","Авокадо","piece",7),("tomaty_cherri","Помидоры черри","g",5),
 ("kukuruza_kons","Кукуруза консервированная","g",3),("olivki","Оливки","g",5),
 ("kapari","Каперсы","g",8),("gorchica","Горчица","g",3),("hren","Хрен","g",3),
]

# dedupe by id, drop empty names
seen=set(); ingredients=[]
for i,n,u,a in ING:
    if not n or i in seen: continue
    seen.add(i); ingredients.append({"id":i,"name":n,"unit":u,"affordability":a})

TOOLS = [
 ("nozh","Нож"),("doska","Разделочная доска"),("skovoroda","Сковорода"),("kastryulya","Кастрюля"),
 ("duhovka","Духовка"),("blender","Блендер"),("venchik","Венчик"),("terka","Тёрка"),
 ("durshlag","Дуршлаг"),("protven","Противень"),("forma","Форма для запекания"),
 ("mikrovolnovka","Микроволновка"),("toster","Тостер"),("multivarka","Мультиварка"),
 ("sito","Сито"),("skalka","Скалка"),("vesy","Кухонные весы"),("polovnik","Половник"),
 ("lopatka","Лопатка"),("schipcy","Щипцы"),("nozhnicy","Ножницы"),("stupka","Ступка"),
 ("sokovyzhimalka","Соковыжималка"),("parovar","Пароварка"),("friturnica","Фритюрница"),("tolkushka","Толкушка"),
]
tools=[{"id":i,"name":n} for i,n in TOOLS]

TYPES = [("zavtrak","Завтрак"),("obed","Обед"),("osnovnoe","Основное блюдо"),
         ("zakuska","Закуска"),("perekus","Перекус"),("napitok","Напиток")]
dish_types=[{"id":i,"name":n} for i,n in TYPES]

def r(rid,name,ings,tools_,types,steps,mins=None):
    return {"id":rid,"name":name,"is_custom":0,"temporary":1,
            "cook_time_min":mins,"steps":steps,
            "ingredients":[{"ingredient_id":a,"qty":b,"unit":c} for a,b,c in ings],
            "tools":tools_,"types":types}

RECIPES = [
 r("r01","Овсяная каша на молоке",[("ovsyanka",60,"g"),("moloko",250,"ml"),("sahar",10,"g"),("sol",2,"g"),("maslo_sliv",10,"g")],["kastryulya","lopatka"],["zavtrak"],"1. Довести молоко до кипения.\n2. Всыпать хлопья, варить 7 минут, помешивая.\n3. Добавить соль, сахар и масло, дать постоять 2 минуты.",10),
 r("r02","Яичница-глазунья",[("yayca",2,"piece"),("maslo_sliv",15,"g"),("sol",2,"g"),("perec_chernyy",1,"g")],["skovoroda","lopatka"],["zavtrak"],"1. Разогреть масло на сковороде.\n2. Аккуратно разбить яйца.\n3. Готовить 3 минуты на среднем огне, посолить.",5),
 r("r03","Омлет с сыром",[("yayca",3,"piece"),("moloko",60,"ml"),("syr",50,"g"),("maslo_sliv",10,"g"),("sol",2,"g")],["skovoroda","venchik","lopatka"],["zavtrak"],"1. Взбить яйца с молоком и солью.\n2. Вылить на разогретую сковороду.\n3. Посыпать тёртым сыром, накрыть крышкой на 4 минуты.",10),
 r("r04","Сырники",[("tvorog",400,"g"),("yayca",1,"piece"),("muka",60,"g"),("sahar",40,"g"),("vanilin",2,"g"),("maslo_rast",30,"ml")],["kastryulya","skovoroda","lopatka"],["zavtrak","perekus"],"1. Смешать творог, яйцо, сахар и ванилин.\n2. Всыпать муку, замесить.\n3. Сформировать лепёшки и обжарить по 3 минуты с каждой стороны.",25),
 r("r05","Блины",[("muka",250,"g"),("moloko",500,"ml"),("yayca",2,"piece"),("sahar",20,"g"),("sol",3,"g"),("maslo_rast",30,"ml")],["venchik","skovoroda","lopatka"],["zavtrak","perekus"],"1. Взбить яйца с сахаром и солью.\n2. Влить молоко, всыпать муку, размешать до однородности.\n3. Жарить тонкие блины по 1 минуте с каждой стороны.",30),
 r("r06","Борщ",[("svekla",200,"g"),("kapusta",200,"g"),("kartofel",300,"g"),("morkov",100,"g"),("luk",100,"g"),("tomat_pasta",40,"g"),("govyadina",400,"g"),("sol",5,"g"),("lavr",2,"piece"),("smetana",50,"g")],["kastryulya","nozh","doska","terka","polovnik"],["obed","osnovnoe"],"1. Сварить бульон из говядины, 90 минут.\n2. Добавить картофель и капусту.\n3. Обжарить лук, морковь и свёклу с томатной пастой.\n4. Добавить зажарку в бульон, варить 15 минут.\n5. Подать со сметаной.",120),
 r("r07","Щи из свежей капусты",[("kapusta",300,"g"),("kartofel",200,"g"),("morkov",80,"g"),("luk",80,"g"),("voda",1500,"ml"),("sol",5,"g"),("lavr",2,"piece")],["kastryulya","nozh","doska"],["obed","osnovnoe"],"1. Вскипятить воду.\n2. Добавить нарезанный картофель, варить 10 минут.\n3. Добавить капусту и зажарку из лука с морковью.\n4. Варить 15 минут, посолить.",50),
 r("r08","Куриный суп с лапшой",[("kurica",300,"g"),("makarony",80,"g"),("kartofel",200,"g"),("morkov",80,"g"),("luk",60,"g"),("voda",1500,"ml"),("sol",5,"g")],["kastryulya","nozh","doska"],["obed"],"1. Сварить курицу 25 минут, снимая пену.\n2. Добавить картофель и зажарку.\n3. Через 10 минут всыпать лапшу, варить 5 минут.",45),
 r("r09","Гречка с маслом",[("grechka",200,"g"),("voda",400,"ml"),("maslo_sliv",20,"g"),("sol",3,"g")],["kastryulya"],["obed","osnovnoe"],"1. Промыть крупу.\n2. Залить водой, посолить, довести до кипения.\n3. Варить под крышкой 15 минут.\n4. Добавить масло.",25),
 r("r10","Макароны с сыром",[("makarony",250,"g"),("syr",100,"g"),("maslo_sliv",30,"g"),("sol",4,"g")],["kastryulya","durshlag","terka"],["obed","osnovnoe"],"1. Отварить макароны в подсоленной воде.\n2. Слить воду.\n3. Смешать с маслом и тёртым сыром.",20),
 r("r11","Картофельное пюре",[("kartofel",800,"g"),("moloko",150,"ml"),("maslo_sliv",50,"g"),("sol",5,"g")],["kastryulya","tolkushka","durshlag"],["osnovnoe"],"1. Отварить картофель 20 минут.\n2. Слить воду.\n3. Добавить горячее молоко и масло, размять.",30),
 r("r12","Жареная картошка",[("kartofel",700,"g"),("maslo_rast",50,"ml"),("luk",100,"g"),("sol",5,"g")],["skovoroda","nozh","doska","lopatka"],["obed","osnovnoe"],"1. Нарезать картофель соломкой.\n2. Обжарить на разогретом масле 20 минут.\n3. Добавить лук за 5 минут до готовности.",30),
 r("r13","Салат овощной",[("pomidor",200,"g"),("ogurec",200,"g"),("luk_zelenyy",30,"g"),("maslo_rast",20,"ml"),("sol",2,"g")],["nozh","doska"],["zakuska"],"1. Нарезать помидоры и огурцы.\n2. Добавить зелень, посолить, заправить маслом.",10),
 r("r14","Винегрет",[("svekla",200,"g"),("kartofel",200,"g"),("morkov",150,"g"),("ogurec",100,"g"),("kapusta",100,"g"),("maslo_rast",40,"ml"),("sol",3,"g")],["kastryulya","nozh","doska"],["zakuska","obed"],"1. Отварить свёклу, картофель и морковь.\n2. Остудить и нарезать кубиком.\n3. Добавить капусту и огурец, заправить маслом.",60),
 r("r15","Куриное филе на сковороде",[("kurica",500,"g"),("maslo_rast",30,"ml"),("paprika",5,"g"),("sol",4,"g"),("perec_chernyy",2,"g")],["skovoroda","lopatka"],["osnovnoe"],"1. Натереть филе специями.\n2. Обжарить по 6 минут с каждой стороны под крышкой.",20),
 r("r16","Котлеты домашние",[("farsh",500,"g"),("hleb",80,"g"),("luk",100,"g"),("yayca",1,"piece"),("sol",5,"g"),("maslo_rast",40,"ml")],["kastryulya","skovoroda","nozh","doska","lopatka"],["osnovnoe"],"1. Замочить хлеб в воде.\n2. Смешать фарш, хлеб, тёртый лук и яйцо.\n3. Сформировать котлеты и обжарить по 5 минут с каждой стороны.",40),
 r("r17","Плов с курицей",[("ris",300,"g"),("kurica",500,"g"),("morkov",200,"g"),("luk",150,"g"),("maslo_rast",60,"ml"),("sol",6,"g"),("chesnok",20,"g")],["kastryulya","nozh","doska","lopatka"],["obed","osnovnoe"],"1. Обжарить курицу с луком и морковью.\n2. Всыпать рис, залить водой на 2 см выше крупы.\n3. Тушить под крышкой 25 минут, добавить чеснок.",60),
 r("r18","Макароны по-флотски",[("makarony",300,"g"),("farsh",400,"g"),("luk",100,"g"),("maslo_rast",30,"ml"),("sol",5,"g")],["kastryulya","skovoroda","durshlag","lopatka"],["obed","osnovnoe"],"1. Отварить макароны.\n2. Обжарить фарш с луком.\n3. Смешать и прогреть 3 минуты.",30),
 r("r19","Рыба запечённая",[("mintay",600,"g"),("limon",1,"piece"),("maslo_rast",30,"ml"),("sol",5,"g"),("paprika",5,"g")],["duhovka","protven","nozh"],["osnovnoe"],"1. Разогреть духовку до 200 °C.\n2. Выложить рыбу на противень, сбрызнуть лимоном и маслом.\n3. Запекать 25 минут.",35),
 r("r20","Сырный соус",[("syr",150,"g"),("moloko",200,"ml"),("maslo_sliv",30,"g"),("muka",20,"g"),("sol",2,"g")],["kastryulya","venchik","terka"],["osnovnoe"],"1. Растопить масло, добавить муку.\n2. Влить молоко, помешивая.\n3. Добавить сыр и соль, прогреть до загустения.",15),
 r("r21","Компот из яблок",[("yabloko",4,"piece"),("sahar",80,"g"),("voda",1500,"ml")],["kastryulya","nozh"],["napitok"],"1. Нарезать яблоки.\n2. Вскипятить воду с сахаром.\n3. Добавить яблоки и варить 10 минут.",20),
 r("r22","Чай с лимоном",[("voda",250,"ml"),("limon",0.5,"piece"),("sahar",10,"g")],["kastryulya"],["napitok"],"1. Вскипятить воду.\n2. Заварить чай, добавить лимон и сахар.",5),
 r("r23","Бутерброд с сыром",[("hleb",60,"g"),("syr",40,"g"),("maslo_sliv",10,"g")],["nozh","doska"],["perekus","zavtrak"],"1. Намазать хлеб маслом.\n2. Положить ломтик сыра.",3),
 r("r24","Овощной суп",[("kartofel",300,"g"),("morkov",100,"g"),("luk",80,"g"),("kabachok",200,"g"),("voda",1500,"ml"),("sol",5,"g"),("maslo_rast",20,"ml")],["kastryulya","nozh","doska"],["obed"],"1. Вскипятить воду.\n2. Добавить картофель и кабачок.\n3. Через 10 минут добавить зажарку из лука и моркови.\n4. Варить 10 минут.",40),
 r("r25","Гречка с грибами",[("grechka",200,"g"),("shampinyon",250,"g"),("luk",100,"g"),("maslo_rast",40,"ml"),("sol",4,"g")],["kastryulya","skovoroda","nozh","doska"],["osnovnoe","obed"],"1. Отварить гречку.\n2. Обжарить лук и грибы 10 минут.\n3. Смешать.",35),
 r("r26","Оладьи",[("kefir",400,"ml"),("muka",300,"g"),("yayca",2,"piece"),("sahar",30,"g"),("soda",5,"g"),("maslo_rast",40,"ml")],["venchik","skovoroda","lopatka"],["zavtrak","perekus"],"1. Смешать кефир, яйца и сахар.\n2. Всыпать муку и соду, размешать.\n3. Жарить оладьи по 2 минуты с каждой стороны.",30),
 r("r28","Салат с горчичной заправкой",[("ogurec",200,"g"),("pomidor",200,"g"),("luk_zelenyy",30,"g"),("maslo_rast",2,"tbsp"),("uksus",1,"tbsp"),("gorchica",1,"tsp"),("med",1,"tsp"),("sol",1,"tsp")],["nozh","doska","venchik"],["zakuska"],"1. Нарезать огурцы и помидоры, добавить зелень.\n2. Смешать масло, уксус, горчицу и мёд.\n3. Залить заправкой, посолить и перемешать.",10),
 r("r29","Маринад для курицы",[("kurica",600,"g"),("soevyy_sous",3,"tbsp"),("med",1,"tbsp"),("chesnok",2,"tsp"),("maslo_rast",1,"tbsp"),("perec_chernyy",1,"tsp")],["nozh","doska","venchik"],["osnovnoe"],"1. Смешать соевый соус, мёд, чеснок и масло.\n2. Залить курицу маринадом.\n3. Оставить на 30 минут.",40),
 r("r30","Соус тартар",[("mayonez",4,"tbsp"),("smetana",2,"tbsp"),("ogurec",80,"g"),("gorchica",1,"tsp"),("luk_zelenyy",20,"g"),("sol",1,"tsp")],["nozh","doska","venchik"],["zakuska"],"1. Мелко нарезать огурец и зелень.\n2. Смешать с майонезом и сметаной.\n3. Добавить горчицу и соль, перемешать.",10),
 r("r27","Творожная запеканка",[("tvorog",500,"g"),("yayca",2,"piece"),("sahar",60,"g"),("muka",50,"g"),("krupa_mannaya",40,"g"),("slivki",100,"ml")],["duhovka","forma","venchik"],["zavtrak","perekus"],"1. Смешать творог, яйца, сахар и муку.\n2. Выложить в форму.\n3. Запекать при 180 °C 40 минут.",60),
]

# clean up malformed recipe entries
clean=[]
for rec in RECIPES:
    ings=[]
    for it in rec["ingredients"]:
        if not it.get("ingredient_id"): continue
        ings.append(it)
    rec["ingredients"]=ings
    clean.append(rec)
RECIPES=clean

def dump(name, obj):
    p=os.path.join(OUT,name)
    with io.open(p,'w',encoding='utf-8') as f:
        json.dump(obj,f,ensure_ascii=False,indent=1)
    print(name, len(obj) if isinstance(obj,list) else '', os.path.getsize(p))

dump('ingredients.json', ingredients)
dump('tools.json', tools)
dump('dish_types.json', dish_types)
dump('recipes.json', RECIPES)
