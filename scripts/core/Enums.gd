## Enums.gd
## Enumerações e constantes compartilhadas por todo o projeto.
## Por ter `class_name`, pode ser acessado de qualquer script: Enums.CharClass.WARRIOR
class_name Enums
extends RefCounted

## Classes jogáveis.
enum CharClass { WARRIOR, MAGE, ARCHER, HEALER }

## Os 7 slots de equipamento obrigatórios.
enum EquipSlot { NONE = -1, WEAPON, ARMOR, HELMET, PANTS, GLOVES, BOOTS, SHIELD }

## Categoria geral do item.
enum ItemType { EQUIPMENT, CONSUMABLE, MATERIAL }

## Tipos de arma (cada classe usa uma).
enum WeaponType { NONE, SWORD, STAFF, BOW, FAN }

## Tipo de dano (físico usa Ataque, mágico usa Ataque Mágico).
enum DamageType { PHYSICAL, MAGIC }

## Tipos de NPC de loja.
enum ShopType { GENERAL, BLACKSMITH, ARMOR, WEAPON }

## Camadas de física (bits). Mantenha em sincronia com project.godot > layer_names.
const LAYER_WORLD := 1        # camada 1
const LAYER_PLAYER := 2       # camada 2
const LAYER_ENEMIES := 4      # camada 3
const LAYER_NPCS := 8         # camada 4
const LAYER_LOOT := 16        # camada 5

const EQUIP_SLOTS: Array[int] = [
	EquipSlot.WEAPON, EquipSlot.ARMOR, EquipSlot.HELMET, EquipSlot.PANTS,
	EquipSlot.GLOVES, EquipSlot.BOOTS, EquipSlot.SHIELD,
]

const CLASS_NAMES := {
	CharClass.WARRIOR: "Guerreiro",
	CharClass.MAGE: "Mago",
	CharClass.ARCHER: "Arqueiro",
	CharClass.HEALER: "Curandeiro",
}

const SLOT_NAMES := {
	EquipSlot.WEAPON: "Arma",
	EquipSlot.ARMOR: "Armadura",
	EquipSlot.HELMET: "Elmo",
	EquipSlot.PANTS: "Calça",
	EquipSlot.GLOVES: "Luva",
	EquipSlot.BOOTS: "Bota",
	EquipSlot.SHIELD: "Escudo",
}

const WEAPON_FOR_CLASS := {
	CharClass.WARRIOR: WeaponType.SWORD,
	CharClass.MAGE: WeaponType.STAFF,
	CharClass.ARCHER: WeaponType.BOW,
	CharClass.HEALER: WeaponType.FAN,
}


static func class_display_name(c: int) -> String:
	return CLASS_NAMES.get(c, "???")


static func slot_display_name(s: int) -> String:
	return SLOT_NAMES.get(s, "-")
