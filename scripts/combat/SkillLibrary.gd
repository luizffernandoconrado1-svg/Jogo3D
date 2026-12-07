## SkillLibrary.gd
## Definição das 4 habilidades de cada classe (dados puros, sem lógica).
## O Player.gd interpreta o campo "type" e executa a habilidade.
## Distâncias (radius, range, dash_distance) em PIXELS.
##
## Tipos suportados:
##  - "aoe_self"        : dano em área ao redor do jogador
##  - "dash_aoe"        : avança `dash_distance` pixels e causa dano em área no destino
##  - "projectile"      : dispara um projétil no alvo mais próximo
##  - "multi_projectile": dispara `count` projéteis em sequência
##  - "aoe_target"      : dano em área centrado no alvo mais próximo (ou à frente)
##  - "heal"            : cura o jogador
##  - "buff"            : multiplica um atributo (`stat`) por `value` durante `duration`
class_name SkillLibrary
extends RefCounted

const SKILLS := {
	Enums.CharClass.WARRIOR: [
		{"name": "Golpe Giratório", "short": "Giro", "type": "aoe_self", "cooldown": 5.0, "mp_cost": 10,
			"damage_mult": 2.2, "radius": 110.0, "damage_type": Enums.DamageType.PHYSICAL},
		{"name": "Investida", "short": "Inv.", "type": "dash_aoe", "cooldown": 8.0, "mp_cost": 15,
			"damage_mult": 1.8, "radius": 80.0, "dash_distance": 190.0, "damage_type": Enums.DamageType.PHYSICAL},
		{"name": "Corpo de Aço", "short": "Aço", "type": "buff", "cooldown": 30.0, "mp_cost": 20,
			"stat": "defense", "value": 1.5, "duration": 15.0},
		{"name": "Golpe Sísmico", "short": "Sism.", "type": "aoe_self", "cooldown": 14.0, "mp_cost": 30,
			"damage_mult": 3.0, "radius": 160.0, "damage_type": Enums.DamageType.PHYSICAL},
	],
	Enums.CharClass.MAGE: [
		{"name": "Bola de Fogo", "short": "Fogo", "type": "projectile", "cooldown": 3.0, "mp_cost": 12,
			"damage_mult": 2.5, "damage_type": Enums.DamageType.MAGIC, "color": Color(1.0, 0.45, 0.1)},
		{"name": "Explosão Arcana", "short": "Arc.", "type": "aoe_target", "cooldown": 7.0, "mp_cost": 20,
			"damage_mult": 2.2, "radius": 100.0, "range": 380.0, "damage_type": Enums.DamageType.MAGIC},
		{"name": "Escudo de Mana", "short": "Esc.", "type": "buff", "cooldown": 30.0, "mp_cost": 25,
			"stat": "defense", "value": 1.6, "duration": 15.0},
		{"name": "Chuva de Meteoros", "short": "Met.", "type": "aoe_target", "cooldown": 16.0, "mp_cost": 40,
			"damage_mult": 3.5, "radius": 160.0, "range": 440.0, "damage_type": Enums.DamageType.MAGIC},
	],
	Enums.CharClass.ARCHER: [
		{"name": "Tiro Repetido", "short": "Rep.", "type": "multi_projectile", "cooldown": 4.0, "mp_cost": 10,
			"damage_mult": 1.0, "count": 3, "damage_type": Enums.DamageType.PHYSICAL, "color": Color(0.9, 0.9, 0.6)},
		{"name": "Flecha Perfurante", "short": "Perf.", "type": "projectile", "cooldown": 6.0, "mp_cost": 15,
			"damage_mult": 2.8, "damage_type": Enums.DamageType.PHYSICAL, "color": Color(1.0, 1.0, 0.3)},
		{"name": "Passo Ágil", "short": "Ágil", "type": "buff", "cooldown": 25.0, "mp_cost": 15,
			"stat": "move_speed", "value": 1.4, "duration": 8.0},
		{"name": "Chuva de Flechas", "short": "Chuva", "type": "aoe_target", "cooldown": 14.0, "mp_cost": 30,
			"damage_mult": 2.5, "radius": 130.0, "range": 440.0, "damage_type": Enums.DamageType.PHYSICAL},
	],
	Enums.CharClass.HEALER: [
		{"name": "Cura", "short": "Cura", "type": "heal", "cooldown": 8.0, "mp_cost": 20,
			"heal_percent": 0.3, "heal_magic_mult": 2.0},
		{"name": "Leque Cortante", "short": "Leque", "type": "projectile", "cooldown": 3.0, "mp_cost": 10,
			"damage_mult": 2.0, "damage_type": Enums.DamageType.MAGIC, "color": Color(0.6, 1.0, 0.7)},
		{"name": "Bênção", "short": "Bênç.", "type": "buff", "cooldown": 30.0, "mp_cost": 25,
			"stat": "attack_power", "value": 1.3, "duration": 15.0},
		{"name": "Relâmpago", "short": "Raio", "type": "aoe_target", "cooldown": 10.0, "mp_cost": 30,
			"damage_mult": 2.6, "radius": 100.0, "range": 380.0, "damage_type": Enums.DamageType.MAGIC},
	],
}


static func get_skills(char_class: int) -> Array:
	var list: Array = SKILLS.get(char_class, [])
	return list
