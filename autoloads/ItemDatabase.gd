## ItemDatabase.gd (Autoload)
## Catálogo de todos os itens (templates ItemData) e tabelas de loot.
##
## Os itens são gerados por código para o protótipo funcionar sem arquivos .tres.
## Para usar itens criados no editor, coloque arquivos .tres em ITEMS_DIR: eles são
## carregados automaticamente e SOBRESCREVEM itens de mesmo `id`.
extends Node

const ITEMS_DIR := "res://resources/items/"

## id -> ItemData (template, nunca entregue direto ao jogador)
var _items: Dictionary = {}

# Prefixos/nomes de cada classe para gerar os sets iniciais.
const CLASS_SET_NAMES := {
	Enums.CharClass.WARRIOR: "do Guerreiro",
	Enums.CharClass.MAGE: "do Mago",
	Enums.CharClass.ARCHER: "do Arqueiro",
	Enums.CharClass.HEALER: "do Curandeiro",
}
const CLASS_KEYS := {
	Enums.CharClass.WARRIOR: "warrior",
	Enums.CharClass.MAGE: "mage",
	Enums.CharClass.ARCHER: "archer",
	Enums.CharClass.HEALER: "healer",
}
## Tier 1 = vendido nas lojas (Lv1). Tier 2 = apenas drop (Lv5).
const TIERS := [
	{"tier": 1, "level": 1, "mult": 1.0, "prefix": "", "price_mult": 1.0},
	{"tier": 2, "level": 5, "mult": 2.2, "prefix": "Reforçad", "price_mult": 3.0},
]


func _ready() -> void:
	_build_consumables()
	_build_weapons()
	_build_armor_sets()
	_load_tres_overrides()


# ---------------------------------------------------------------------------
# API pública
# ---------------------------------------------------------------------------
func has_item(id: String) -> bool:
	return _items.has(id)


## Template (somente leitura).
func get_item(id: String) -> ItemData:
	return _items.get(id) as ItemData


## Nova instância pronta para ir para o inventário.
func create_item(id: String, amount: int = 1) -> ItemData:
	var template := get_item(id)
	if template == null:
		push_error("ItemDatabase: item '%s' não existe." % id)
		return null
	return template.create_instance(amount)


## Lista de ids que cada tipo de NPC vende (quando o NPC não define uma lista própria).
func get_shop_stock(shop_type: int) -> Array[String]:
	var ids: Array[String] = []
	match shop_type:
		Enums.ShopType.GENERAL:
			ids = ["potion_hp_s", "potion_mp_s", "potion_hp_m", "potion_mp_m"]
		Enums.ShopType.WEAPON:
			for c in CLASS_KEYS.values():
				ids.append("weapon_%s_t1" % c)
		Enums.ShopType.ARMOR:
			for c in CLASS_KEYS.values():
				for part in ["armor", "helmet", "pants", "gloves", "boots"]:
					ids.append("%s_%s_t1" % [part, c])
			ids.append("shield_t1")
		Enums.ShopType.BLACKSMITH:
			pass # O ferreiro não vende, apenas refina.
	return ids


## Rola o loot de um monstro. Retorna uma lista de INSTÂNCIAS de itens.
func roll_loot(enemy_level: int) -> Array[ItemData]:
	var result: Array[ItemData] = []
	# Poções: 25%
	if randf() < 0.25:
		var potion: ItemData = create_item("potion_hp_s" if randf() < 0.7 else "potion_mp_s")
		if potion != null:
			result.append(potion)
	# Equipamento: 8% (tier 1 para Lv1-4, tier 2 possível a partir do Lv4)
	if randf() < 0.08:
		var tier: int = 2 if (enemy_level >= 4 and randf() < 0.5) else 1
		var pool: Array[String] = []
		for id: String in _items.keys():
			var it: ItemData = _items[id]
			if it.is_equipment() and id.ends_with("_t%d" % tier):
				pool.append(id)
		if not pool.is_empty():
			var item: ItemData = create_item(pool[randi() % pool.size()])
			# Pequena chance de vir já refinado.
			if item != null:
				if randf() < 0.15:
					item.upgrade_level = randi_range(1, 2)
				result.append(item)
	return result


# ---------------------------------------------------------------------------
# Construção do catálogo
# ---------------------------------------------------------------------------
## Ícones do pacote de arte: res://assets/noru/itens/<id>.png (opcional).
const ICON_DIR := "res://assets/noru/itens"


func _register(item: ItemData) -> void:
	if item.icon == null:
		var icon_path: String = "%s/%s.png" % [ICON_DIR, item.id]
		if ResourceLoader.exists(icon_path):
			item.icon = load(icon_path) as Texture2D
	_items[item.id] = item


func _build_consumables() -> void:
	var defs := [
		["potion_hp_s", "Poção Vermelha (P)", 80, 0, 10, Color(0.9, 0.15, 0.15)],
		["potion_mp_s", "Poção Azul (P)", 0, 50, 12, Color(0.2, 0.35, 0.95)],
		["potion_hp_m", "Poção Vermelha (M)", 250, 0, 40, Color(0.75, 0.05, 0.05)],
		["potion_mp_m", "Poção Azul (M)", 0, 150, 45, Color(0.1, 0.2, 0.8)],
	]
	for d in defs:
		var it := ItemData.new()
		it.id = d[0]
		it.display_name = d[1]
		it.item_type = Enums.ItemType.CONSUMABLE
		it.heal_hp = d[2]
		it.heal_mp = d[3]
		it.buy_price = d[4]
		it.stackable = true
		it.max_stack = 200
		it.placeholder_color = d[5]
		it.weight = 0.2
		_register(it)


func _build_weapons() -> void:
	# [classe, tipo, nome base, atk, matk, vel. ataque, preço]
	var defs := [
		[Enums.CharClass.WARRIOR, Enums.WeaponType.SWORD, "Espada", 14, 0, 0.0, 35],
		[Enums.CharClass.MAGE, Enums.WeaponType.STAFF, "Cajado", 4, 14, 0.0, 35],
		[Enums.CharClass.ARCHER, Enums.WeaponType.BOW, "Arco", 13, 0, 0.05, 35],
		[Enums.CharClass.HEALER, Enums.WeaponType.FAN, "Leque", 4, 12, 0.05, 35],
	]
	for d in defs:
		for t in TIERS:
			var it := ItemData.new()
			var c: int = d[0]
			it.id = "weapon_%s_t%d" % [CLASS_KEYS[c], t.tier]
			it.display_name = d[2] + ("" if t.tier == 1 else " de Aço")
			it.item_type = Enums.ItemType.EQUIPMENT
			it.equip_slot = Enums.EquipSlot.WEAPON
			it.weapon_type = d[1]
			it.allowed_classes = [c]
			it.required_level = t.level
			it.attack = int(d[3] * t.mult)
			it.magic_attack = int(d[4] * t.mult)
			it.attack_speed_bonus = d[5]
			it.buy_price = int(d[6] * t.price_mult)
			it.placeholder_color = Color(0.75, 0.75, 0.8) if t.tier == 1 else Color(0.55, 0.8, 1.0)
			it.rarity = 0 if t.tier == 1 else 2
			it.weight = 4.0
			it.description = "Arma inicial." if t.tier == 1 else "Arma reforçada, encontrada em monstros."
			_register(it)


func _build_armor_sets() -> void:
	# [parte, slot, nome, defesa, hp, mp, vel.mov, preço]
	var parts := [
		["armor", Enums.EquipSlot.ARMOR, "Armadura", 6, 20, 0, 0.0, 30],
		["helmet", Enums.EquipSlot.HELMET, "Elmo", 3, 10, 0, 0.0, 20],
		["pants", Enums.EquipSlot.PANTS, "Calça", 3, 10, 0, 0.0, 18],
		["gloves", Enums.EquipSlot.GLOVES, "Luva", 2, 0, 10, 0.0, 15],
		["boots", Enums.EquipSlot.BOOTS, "Bota", 2, 0, 0, 0.05, 15],
	]
	for c in CLASS_KEYS.keys():
		var class_color: Color = GameManager.CLASS_DATA[c].color
		for p in parts:
			for t in TIERS:
				var it := ItemData.new()
				it.id = "%s_%s_t%d" % [p[0], CLASS_KEYS[c], t.tier]
				it.display_name = "%s %s" % [p[2], CLASS_SET_NAMES[c]]
				if t.tier == 2:
					it.display_name += " (Reforçado)"
				it.item_type = Enums.ItemType.EQUIPMENT
				it.equip_slot = p[1]
				it.allowed_classes = [c]
				it.required_level = t.level
				it.defense = int(p[3] * t.mult)
				it.bonus_hp = int(p[4] * t.mult)
				it.bonus_mp = int(p[5] * t.mult)
				it.move_speed_bonus = p[6]
				it.buy_price = int(p[7] * t.price_mult)
				it.placeholder_color = class_color.darkened(0.2 if t.tier == 1 else 0.0)
				it.rarity = 0 if t.tier == 1 else 1
				it.weight = 6.0 if p[0] == "armor" else 2.5
				_register(it)
	# Escudo: universal (todas as classes).
	for t in TIERS:
		var sh := ItemData.new()
		sh.id = "shield_t%d" % t.tier
		sh.display_name = "Escudo de Madeira" if t.tier == 1 else "Escudo de Ferro"
		sh.item_type = Enums.ItemType.EQUIPMENT
		sh.equip_slot = Enums.EquipSlot.SHIELD
		sh.required_level = t.level
		sh.defense = int(5 * t.mult)
		sh.bonus_hp = int(15 * t.mult)
		sh.buy_price = int(25 * t.price_mult)
		sh.placeholder_color = Color(0.55, 0.35, 0.15) if t.tier == 1 else Color(0.6, 0.6, 0.65)
		sh.rarity = 0 if t.tier == 1 else 1
		sh.weight = 5.0
		_register(sh)


## Carrega .tres criados no editor (opcional). Sobrescreve itens de mesmo id.
func _load_tres_overrides() -> void:
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		return
	for file: String in dir.get_files():
		# Em builds exportados os arquivos podem aparecer como ".tres.remap".
		var path: String = ITEMS_DIR + file.trim_suffix(".remap")
		if path.ends_with(".tres") or path.ends_with(".res"):
			var res: Resource = load(path)
			var item := res as ItemData
			if item != null and item.id != "":
				_register(item)
