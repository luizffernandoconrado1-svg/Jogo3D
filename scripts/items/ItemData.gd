## ItemData.gd
## Resource base de TODOS os itens do jogo (equipamentos, poções, materiais).
##
## - Pode ser criado no editor (FileSystem > Novo Recurso > ItemData) e salvo como .tres
##   em res://resources/items/, ou gerado por código (ver ItemDatabase.gd).
## - O ItemData registrado no banco é um "TEMPLATE". Cada item que o jogador possui é uma
##   CÓPIA (create_instance()), assim o refinamento (+1..+9) e a quantidade são individuais.
class_name ItemData
extends Resource

const MAX_UPGRADE := 9
## Chance de sucesso do Ferreiro por nível atual (índice = nível atual, 0 -> +1).
const UPGRADE_CHANCES: Array[float] = [0.95, 0.90, 0.80, 0.70, 0.60, 0.50, 0.40, 0.30, 0.20]

@export_group("Identificação")
@export var id: String = ""
@export var display_name: String = "Item"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var item_type: Enums.ItemType = Enums.ItemType.EQUIPMENT

@export_group("Equipamento")
@export var equip_slot: Enums.EquipSlot = Enums.EquipSlot.NONE
@export var weapon_type: Enums.WeaponType = Enums.WeaponType.NONE
## Valores de Enums.CharClass permitidos. Vazio = todas as classes.
@export var allowed_classes: Array[int] = []
@export var required_level: int = 1

@export_group("Atributos")
@export var attack: int = 0
@export var magic_attack: int = 0
@export var defense: int = 0
@export var bonus_hp: int = 0
@export var bonus_mp: int = 0
## Multiplicador aditivo (0.1 = +10% de velocidade de ataque).
@export var attack_speed_bonus: float = 0.0
@export var move_speed_bonus: float = 0.0

@export_group("Consumível")
@export var heal_hp: int = 0
@export var heal_mp: int = 0

@export_group("Pilha / Economia")
@export var stackable: bool = false
@export var max_stack: int = 1
@export var quantity: int = 1
@export var buy_price: int = 10
## -1 = calcula automaticamente (25% do preço de compra).
@export var sell_price: int = -1

@export_group("Refinamento")
@export_range(0, 9) var upgrade_level: int = 0

@export_group("Raridade / Peso")
## 0 Comum, 1 Incomum, 2 Raro, 3 Épico (cor da borda no inventário).
@export_range(0, 3) var rarity: int = 0
## Peso usado pela barra de capacidade da mochila.
@export var weight: float = 1.0

@export_group("Visual 2D (camadas do personagem)")
## Opção 1: imagem única ou spritesheet (use sheet_hframes/sheet_vframes) desenhada sobre
## o corpo. Âncora: PÉS na origem (armaduras) / centro (arma e escudo).
@export var equip_texture: Texture2D
@export var sheet_hframes: int = 1
@export var sheet_vframes: int = 1
@export var sheet_fps: float = 8.0
## Opção 2: SpriteFrames com as MESMAS animações do corpo (idle, run, attack, death...).
## Suporta sufixos de direção: "run_down", "run_up", "run_side".
@export var equip_frames: SpriteFrames
## Opção 0 (recomendada, formato Noru/PixelLab): pasta com <nome>.json + sheets/ ou frames/.
## Vazio = procura automaticamente em res://assets/noru/equipamentos/<id>.
@export_dir var sprite_folder: String = ""
## Ajuste fino da posição do sprite na camada.
@export var sprite_offset: Vector2 = Vector2.ZERO
## Cor usada pelo desenho provisório (placeholder) e pelo ícone na UI.
@export var placeholder_color: Color = Color.GRAY


# ---------------------------------------------------------------------------
# Consultas
# ---------------------------------------------------------------------------
func is_equipment() -> bool:
	return item_type == Enums.ItemType.EQUIPMENT and equip_slot != Enums.EquipSlot.NONE


func is_consumable() -> bool:
	return item_type == Enums.ItemType.CONSUMABLE


func get_display_name() -> String:
	var n := display_name
	if is_equipment() and upgrade_level > 0:
		n += " +%d" % upgrade_level
	if stackable and quantity > 1:
		n += " x%d" % quantity
	return n


func get_sell_price() -> int:
	var base: int = sell_price if sell_price >= 0 else int(buy_price * 0.25)
	# Itens refinados valem mais.
	return maxi(1, int(base * (1.0 + upgrade_level * 0.25)))


func can_be_equipped_by(char_class: int, level: int) -> bool:
	if not is_equipment():
		return false
	if level < required_level:
		return false
	return allowed_classes.is_empty() or allowed_classes.has(char_class)


## Aplica o bônus de refinamento a um atributo base.
## Cada "+" soma 12% do valor base, com no mínimo +1 por nível.
func _upgraded(value: int) -> int:
	if value <= 0 or upgrade_level <= 0:
		return value
	return value + maxi(upgrade_level, roundi(float(value) * 0.12 * float(upgrade_level)))


func get_attack() -> int:
	return _upgraded(attack)


func get_magic_attack() -> int:
	return _upgraded(magic_attack)


func get_defense() -> int:
	return _upgraded(defense)


## Dicionário com todos os bônus que este item soma ao jogador.
func get_stat_bonuses() -> Dictionary:
	return {
		"attack": get_attack(),
		"magic_attack": get_magic_attack(),
		"defense": get_defense(),
		"max_hp": _upgraded(bonus_hp),
		"max_mp": _upgraded(bonus_mp),
		"attack_speed": attack_speed_bonus,
		"move_speed": move_speed_bonus,
	}


# ---------------------------------------------------------------------------
# Refinamento (Ferreiro)
# ---------------------------------------------------------------------------
func can_upgrade() -> bool:
	return is_equipment() and upgrade_level < MAX_UPGRADE


func get_upgrade_cost() -> int:
	return int((buy_price * 0.5 + 50) * (upgrade_level + 1))


func get_upgrade_chance() -> float:
	if upgrade_level >= MAX_UPGRADE:
		return 0.0
	return UPGRADE_CHANCES[upgrade_level]


# ---------------------------------------------------------------------------
# Instâncias / pilhas
# ---------------------------------------------------------------------------
## Cria uma cópia independente deste template.
func create_instance(amount: int = 1) -> ItemData:
	var copy := duplicate() as ItemData
	copy.quantity = clampi(amount, 1, maxi(1, max_stack))
	return copy


func can_stack_with(other: ItemData) -> bool:
	return other != null and stackable and other.id == id and quantity < max_stack


## Texto para tooltip/painel de detalhes.
func get_tooltip() -> String:
	var lines: Array[String] = [get_display_name()]
	if is_equipment():
		lines.append("Slot: %s | Nível req.: %d" % [Enums.slot_display_name(equip_slot), required_level])
		if not allowed_classes.is_empty():
			var names: Array[String] = []
			for c: int in allowed_classes:
				names.append(Enums.class_display_name(c))
			lines.append("Classe: " + ", ".join(names))
		var b: Dictionary = get_stat_bonuses()
		if b.attack > 0: lines.append("Ataque: +%d" % b.attack)
		if b.magic_attack > 0: lines.append("Ataque Mágico: +%d" % b.magic_attack)
		if b.defense > 0: lines.append("Defesa: +%d" % b.defense)
		if b.max_hp > 0: lines.append("HP Máx: +%d" % b.max_hp)
		if b.max_mp > 0: lines.append("MP Máx: +%d" % b.max_mp)
		if attack_speed_bonus > 0.0: lines.append("Vel. Ataque: +%d%%" % int(attack_speed_bonus * 100))
		if move_speed_bonus > 0.0: lines.append("Vel. Movimento: +%d%%" % int(move_speed_bonus * 100))
	if is_consumable():
		if heal_hp > 0: lines.append("Recupera %d HP" % heal_hp)
		if heal_mp > 0: lines.append("Recupera %d MP" % heal_mp)
	if description != "":
		lines.append(description)
	lines.append("Venda: %d Gold" % get_sell_price())
	return "\n".join(lines)
