## GameManager.gd (Autoload)
## Dono dos dados do personagem: nickname, classe, nível, XP e gold.
## Calcula os atributos finais (base da classe + nível + equipamentos) e
## gerencia troca de cenas e zonas seguras (cidade).
## Unidades 2D: distâncias e velocidades em PIXELS (1 metro ~ 32 px).
extends Node

signal stats_changed
signal level_up(new_level: int)
signal gold_changed(new_gold: int)
signal xp_changed(xp: int, xp_to_next: int)

const MAX_LEVEL := 99
const STARTING_GOLD := 50
const MAIN_WORLD_SCENE := "res://scenes/world/MainWorld.tscn"
const CHARACTER_CREATION_SCENE := "res://scenes/ui/CharacterCreation.tscn"

## Atributos base (nível 1) e crescimento por nível de cada classe.
## vit = Vitalidade (HP/Defesa) | int = Inteligência (MP/Magia)
## str = Força (Ataque físico)  | dex = Destreza (velocidade, ataque do arqueiro)
const CLASS_DATA := {
	Enums.CharClass.WARRIOR: {
		"name": "Guerreiro",
		"description": "Mestre do combate corpo a corpo. Muito HP e Força.",
		"base": {"vit": 8, "int": 2, "str": 8, "dex": 4},
		"growth": {"vit": 3, "int": 1, "str": 3, "dex": 1},
		"hp_base": 150, "mp_base": 30,
		"attack_stat": "str",
		"damage_type": Enums.DamageType.PHYSICAL,
		"attack_range": 60.0, "ranged": false,
		"color": Color(0.75, 0.25, 0.2),
		# Sprites (pacote Noru). Se a pasta não existir, usa o desenho provisório.
		"sprite_folder": "res://assets/noru/personagens/guerreiro_inicial",
	},
	Enums.CharClass.MAGE: {
		"name": "Mago",
		"description": "Conjura magias devastadoras à distância. Muita Inteligência e MP.",
		"base": {"vit": 3, "int": 10, "str": 2, "dex": 4},
		"growth": {"vit": 1, "int": 4, "str": 1, "dex": 1},
		"hp_base": 90, "mp_base": 90,
		"attack_stat": "int",
		"damage_type": Enums.DamageType.MAGIC,
		"attack_range": 360.0, "ranged": true,
		"color": Color(0.3, 0.35, 0.9),
		# Sprites (pacote Noru). Se a pasta não existir, usa o desenho provisório.
		"sprite_folder": "res://assets/noru/personagens/mago_inicial",
	},
	Enums.CharClass.ARCHER: {
		"name": "Arqueiro",
		"description": "Ataques físicos à distância, rápido e ágil. Muita Destreza.",
		"base": {"vit": 4, "int": 3, "str": 3, "dex": 10},
		"growth": {"vit": 2, "int": 1, "str": 1, "dex": 3},
		"hp_base": 110, "mp_base": 50,
		"attack_stat": "dex",
		"damage_type": Enums.DamageType.PHYSICAL,
		"attack_range": 420.0, "ranged": true,
		"color": Color(0.25, 0.65, 0.3),
		# Sprites (pacote Noru). Se a pasta não existir, usa o desenho provisório.
		"sprite_folder": "res://assets/noru/personagens/arqueiro_veterano",
	},
	Enums.CharClass.HEALER: {
		"name": "Curandeiro",
		"description": "Suporte: cura e fortalece, além de causar dano mágico.",
		"base": {"vit": 5, "int": 8, "str": 2, "dex": 4},
		"growth": {"vit": 2, "int": 3, "str": 1, "dex": 1},
		"hp_base": 110, "mp_base": 80,
		"attack_stat": "int",
		"damage_type": Enums.DamageType.MAGIC,
		"attack_range": 320.0, "ranged": true,
		"color": Color(0.9, 0.8, 0.35),
		# Sprites (pacote Noru). Se a pasta não existir, usa o desenho provisório.
		"sprite_folder": "res://assets/noru/personagens/priest",
	},
}

# --- Dados do personagem atual ---
var has_character: bool = false
var nickname: String = ""
var char_class: int = Enums.CharClass.WARRIOR
var level: int = 1
var xp: int = 0
var gold: int = 0

## Referência ao jogador na cena (registrada pelo próprio Player).
var player: Player = null
## Zonas seguras registradas (cidade). Monstros não entram nelas.
var safe_zones: Array[SafeZone] = []
## Onde o jogador renasce.
var respawn_position: Vector2 = Vector2.ZERO
## Limites do mapa e da cidade (usados pelo minimapa). Definidos pelo MainWorld.
var world_bounds: Rect2 = Rect2(-3840, -1920, 7680, 7680)
var town_bounds: Rect2 = Rect2(-640, -640, 1280, 1280)
## Opções visuais.
var rain_enabled: bool = false


# ---------------------------------------------------------------------------
# Criação de personagem
# ---------------------------------------------------------------------------
## Personagem novo: Lv 1, 0 XP, 50 Gold, sem equipamentos ("pelado").
func create_character(nick: String, chosen_class: int) -> void:
	nickname = nick.strip_edges()
	char_class = chosen_class
	level = 1
	xp = 0
	gold = STARTING_GOLD
	has_character = true
	InventoryManager.reset()
	QuestManager.reset()
	stats_changed.emit()
	gold_changed.emit(gold)
	xp_changed.emit(xp, xp_to_next_level())


func start_game() -> void:
	get_tree().change_scene_to_file(MAIN_WORLD_SCENE)


func get_class_info(c: int = -1) -> Dictionary:
	if c < 0:
		c = char_class
	var info: Dictionary = CLASS_DATA[c]
	return info


# ---------------------------------------------------------------------------
# XP e nível
# ---------------------------------------------------------------------------
func xp_to_next_level(lv: int = -1) -> int:
	if lv < 0:
		lv = level
	return int(100.0 * pow(float(lv), 1.6))


func add_xp(amount: int) -> void:
	if amount <= 0 or level >= MAX_LEVEL:
		return
	xp += amount
	EventBus.message("+%d XP" % amount, Color(0.6, 0.85, 1.0))
	while level < MAX_LEVEL and xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		level_up.emit(level)
		EventBus.message("LEVEL UP! Agora você é nível %d" % level, Color.GOLD)
	xp_changed.emit(xp, xp_to_next_level())
	stats_changed.emit()


## XP de um monstro ajustada pela diferença de nível.
func calc_kill_xp(base_xp: int, enemy_level: int) -> int:
	var diff: int = enemy_level - level
	var mult: float = 1.0
	if diff <= -5:
		mult = 0.1
	elif diff < 0:
		mult = 1.0 + float(diff) * 0.15
	elif diff > 0:
		mult = 1.0 + float(mini(diff, 5)) * 0.1
	return maxi(1, int(float(base_xp) * mult))


# ---------------------------------------------------------------------------
# Gold
# ---------------------------------------------------------------------------
func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


## Retorna false (e não gasta) se não houver gold suficiente.
func spend_gold(amount: int) -> bool:
	if amount > gold:
		EventBus.message("Gold insuficiente!", Color.TOMATO)
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


# ---------------------------------------------------------------------------
# Atributos finais
# ---------------------------------------------------------------------------
## classe + nível + equipamentos. Buffs temporários são aplicados pelo Player.
func compute_stats() -> Dictionary:
	var info: Dictionary = get_class_info()
	var base: Dictionary = info["base"]
	var growth: Dictionary = info["growth"]
	var lv_bonus: int = level - 1
	var vit: int = int(base["vit"]) + int(growth["vit"]) * lv_bonus
	var intel: int = int(base["int"]) + int(growth["int"]) * lv_bonus
	var strength: int = int(base["str"]) + int(growth["str"]) * lv_bonus
	var dex: int = int(base["dex"]) + int(growth["dex"]) * lv_bonus
	var attack_stat: String = info["attack_stat"]
	var primary: int = strength
	if attack_stat == "int":
		primary = intel
	elif attack_stat == "dex":
		primary = dex

	var eq: Dictionary = InventoryManager.get_equipment_bonuses()
	var s: Dictionary = {
		"vit": vit, "int": intel, "str": strength, "dex": dex,
		"max_hp": int(info["hp_base"]) + vit * 20 + level * 10 + int(eq["max_hp"]),
		"max_mp": int(info["mp_base"]) + intel * 12 + level * 4 + int(eq["max_mp"]),
		"attack": primary * 2 + strength + level * 2 + int(eq["attack"]),
		"magic_attack": intel * 2 + level * 2 + int(eq["magic_attack"]),
		"defense": vit + level + int(eq["defense"]),
		"attack_speed": (1.0 + float(dex) * 0.005) * (1.0 + float(eq["attack_speed"])),
		# pixels por segundo
		"move_speed": (170.0 + float(dex) * 1.0) * (1.0 + float(eq["move_speed"])),
	}
	return s


# ---------------------------------------------------------------------------
# Zonas seguras
# ---------------------------------------------------------------------------
func register_safe_zone(zone: SafeZone) -> void:
	if not safe_zones.has(zone):
		safe_zones.append(zone)


func unregister_safe_zone(zone: SafeZone) -> void:
	safe_zones.erase(zone)


func is_in_safe_zone(pos: Vector2) -> bool:
	for zone: SafeZone in safe_zones:
		if is_instance_valid(zone) and zone.contains_point(pos):
			return true
	return false


## Usado ao rodar o MainWorld direto pelo editor (F6) sem passar pela criação.
func ensure_debug_character() -> void:
	if not has_character:
		create_character("Conrado", Enums.CharClass.ARCHER)
