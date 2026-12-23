extends RefCounted
class_name GameContent

const ITEMS = {
    "meat": {"name":"Мясо","price":8,"kind":"ingredient","icon":"M"},
    "potato": {"name":"Картофель","price":3,"kind":"ingredient","icon":"P"},
    "carrot": {"name":"Морковь","price":3,"kind":"ingredient","icon":"C"},
    "mushroom": {"name":"Грибы","price":5,"kind":"ingredient","icon":"F"},
    "flour": {"name":"Мука","price":4,"kind":"ingredient","icon":"W"},
    "berries": {"name":"Ягоды","price":6,"kind":"ingredient","icon":"B"},
    "fish": {"name":"Рыба","price":10,"kind":"ingredient","icon":"~"},
    "wheat": {"name":"Пшеница","price":4,"kind":"crop","icon":"w"},
    "herb": {"name":"Травы","price":5,"kind":"ingredient","icon":"h"},
    "water": {"name":"Вода","price":1,"kind":"ingredient","icon":"o"},
    "ale": {"name":"Эль","price":12,"kind":"drink","icon":"A"},
    "mead": {"name":"Медовуха","price":17,"kind":"drink","icon":"D"},
    "stew": {"name":"Походное рагу","price":25,"kind":"dish","icon":"S"},
    "mushroom_soup": {"name":"Грибной суп","price":19,"kind":"dish","icon":"U"},
    "roast": {"name":"Жаркое трактирщика","price":34,"kind":"dish","icon":"R"},
    "bread": {"name":"Свежий хлеб","price":14,"kind":"dish","icon":"b"},
    "berry_pie": {"name":"Ягодный пирог","price":29,"kind":"dish","icon":"p"},
    "grilled_fish": {"name":"Рыба на углях","price":28,"kind":"dish","icon":"f"},
    "wood": {"name":"Древесина","price":4,"kind":"material","icon":"T"},
    "stone": {"name":"Камень","price":4,"kind":"material","icon":"#"},
    "iron_ore": {"name":"Железная руда","price":9,"kind":"material","icon":"I"},
    "crystal": {"name":"Синий кристалл","price":28,"kind":"rare","icon":"*"},
    "clay": {"name":"Глина","price":5,"kind":"material","icon":"c"},
    "linen": {"name":"Лён","price":7,"kind":"material","icon":"L"},
    "sturdy_table": {"name":"Крепкий стол","price":45,"kind":"furniture","icon":"T"},
    "lantern": {"name":"Кованый фонарь","price":35,"kind":"furniture","icon":"+"},
    "bait": {"name":"Наживка","price":3,"kind":"tool","icon":"."},
    "carrot_seed": {"name":"Семена моркови","price":5,"kind":"seed","icon":"s"},
    "potato_seed": {"name":"Семенной картофель","price":6,"kind":"seed","icon":"s"},
    "berry_seed": {"name":"Саженец ягод","price":9,"kind":"seed","icon":"s"}
}

const RECIPES = {
    "stew": {"name":"Походное рагу","price":25,"time":8.0,"level":1,"ingredients":{"meat":1,"potato":1,"carrot":1},"xp":18,"description":"Сытное блюдо для путников."},
    "mushroom_soup": {"name":"Грибной суп","price":19,"time":6.0,"level":1,"ingredients":{"mushroom":2,"carrot":1},"xp":15,"description":"Ароматный суп из лесных грибов."},
    "bread": {"name":"Свежий хлеб","price":14,"time":5.0,"level":1,"ingredients":{"flour":2},"xp":12,"description":"Тёплый хлеб из печи."},
    "roast": {"name":"Жаркое трактирщика","price":34,"time":11.0,"level":2,"ingredients":{"meat":2,"potato":1,"herb":1},"xp":26,"description":"Фирменное блюдо дома."},
    "berry_pie": {"name":"Ягодный пирог","price":29,"time":9.0,"level":2,"ingredients":{"flour":2,"berries":2},"xp":23,"description":"Сладкая выпечка к чаю."},
    "grilled_fish": {"name":"Рыба на углях","price":28,"time":8.0,"level":2,"ingredients":{"fish":1,"herb":1},"xp":24,"description":"Улов с побережья на углях."}
}

const SHOP = {
    "meat": {"price":8,"stock":40},
    "potato": {"price":3,"stock":60},
    "carrot": {"price":3,"stock":60},
    "mushroom": {"price":5,"stock":35},
    "flour": {"price":4,"stock":60},
    "berries": {"price":6,"stock":30},
    "herb": {"price":5,"stock":35},
    "bait": {"price":3,"stock":30},
    "carrot_seed": {"price":5,"stock":25},
    "potato_seed": {"price":6,"stock":25},
    "berry_seed": {"price":9,"stock":15},
    "wood": {"price":4,"stock":80},
    "stone": {"price":4,"stock":80}
}

const FISH = [
    {"id":"fish","name":"Речная форель","value":12,"weight":52},
    {"id":"fish","name":"Серебряный лещ","value":16,"weight":30},
    {"id":"fish","name":"Синяя щука","value":25,"weight":14},
    {"id":"crystal","name":"Светящийся угорь","value":42,"weight":4}
]

const QUESTS = {
    "first_service": {"name":"Первый вечер","description":"Обслужи трёх гостей в таверне.","target":3,"key":"guests_served","reward_coins":80,"reward_xp":40},
    "green_fingers": {"name":"Зелёные пальцы","description":"Собери пять урожаев на ферме.","target":5,"key":"harvested","reward_coins":65,"reward_xp":35},
    "river_gifts": {"name":"Дары реки","description":"Поймай три рыбы на побережье.","target":3,"key":"fish_caught","reward_coins":70,"reward_xp":35},
    "under_the_hill": {"name":"Под холмом","description":"Добудь пять единиц руды в старой шахте.","target":5,"key":"ore_mined","reward_coins":90,"reward_xp":45},
    "festival_prep": {"name":"Праздничный стол","description":"Набери 30 очков на ярмарочном празднике.","target":30,"key":"festival_points","reward_coins":150,"reward_xp":80},
    "town_friends": {"name":"Соседи","description":"Поговори с тремя жителями посёлка.","target":3,"key":"people_met","reward_coins":55,"reward_xp":30}
}

const TOWN_NPCS = [
    {"id":"mara","name":"Мара, торговка","role":"Поставщица","greeting":"Хороший хозяин знает цену свежим продуктам. Что тебе нужно?","gift":"berries"},
    {"id":"oswin","name":"Освин, кузнец","role":"Мастер","greeting":"Инструменты не любят спешки. Но хороший металл я всегда найду.","gift":"iron_ore"},
    {"id":"elin","name":"Элин, рыбачка","role":"Рыбачка","greeting":"Утром вода спокойнее. На отмели сегодня видела серебряную стаю.","gift":"bait"},
    {"id":"bram","name":"Брам, староста","role":"Староста","greeting":"Твой трактир оживил перекрёсток. Людям здесь стало где собраться.","gift":"wood"}
]

const LOCATION_NAMES = {
    "tavern":"Таверна",
    "town":"Рыночная площадь",
    "farm":"Ферма",
    "coast":"Побережье",
    "cave":"Старая шахта",
    "cellar":"Погреб",
    "rooms":"Гостевые комнаты",
    "festival":"Праздничная площадь"
}
