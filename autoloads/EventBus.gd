## EventBus.gd (Autoload)
## Barramento global de eventos. Desacopla sistemas: o inimigo não precisa conhecer o
## QuestManager, o NPC não precisa conhecer o HUD, etc. Todos apenas emitem/escutam aqui.
extends Node

@warning_ignore("unused_signal")
signal enemy_killed(enemy_type_id: String, enemy_level: int, position: Vector2)
@warning_ignore("unused_signal")
signal npc_interacted(npc_id: String)
@warning_ignore("unused_signal")
signal item_upgraded(item: ItemData, success: bool)
@warning_ignore("unused_signal")
signal item_bought(item_id: String)
@warning_ignore("unused_signal")
signal item_picked_up(item: ItemData)
## Mensagem genérica para o log/notificações do HUD.
@warning_ignore("unused_signal")
signal notify(text: String, color: Color)
## Feed de coleta (canto esquerdo da HUD): título, subtítulo, quantidade e cor.
@warning_ignore("unused_signal")
signal pickup_feed(title: String, subtitle: String, amount: int, color: Color)
@warning_ignore("unused_signal")
signal rain_toggled(enabled: bool)
@warning_ignore("unused_signal")
signal player_died
@warning_ignore("unused_signal")
signal player_respawned
@warning_ignore("unused_signal")
signal safe_zone_changed(inside: bool)


## Atalho para mandar mensagens ao HUD de qualquer lugar.
func message(text: String, color: Color = Color.WHITE) -> void:
	notify.emit(text, color)
