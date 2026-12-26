class_name Game
extends Node
## Base class for every game. main.gd instantiates the game's scene, adds it as
## a child, calls start(), forwards Room events, and waits for `finished`.
##
## A game owns the TV picture while it runs (it may be 2D Control or 3D) and
## tells phones what to show with Room.show(pid, view). It must handle players
## dropping out and coming back at any time (Room keeps their last view).

## points: pid -> points earned in this game (added to the evening total).
## lines: titles for the end screen, made with title_for().
signal finished(points: Dictionary, lines: Array)

var players: Array[String] = []
var world: Control = null  # the 3D lake of the menu, lent to games that want it; null without a screen


## Called once with the seated online players (seat order).
func start(p_players: Array[String]) -> void:
	players = p_players


func on_input(_pid: String, _value: Variant, _view: Dictionary) -> void:
	pass


func on_motion(_pid: String, _data: Dictionary) -> void:
	pass


func on_player_joined(_pid: String) -> void:
	pass


func on_player_left(_pid: String) -> void:
	pass


## Escape hatch from the TV keyboard: end now with whatever points exist.
func abort() -> void:
	finished.emit({}, [])


## Helpers

## A title for the end screen. The player keeps it for the evening.
## Pass the original title key so the badge can change languages between games.
func title_for(pid: String, emoji: String, title: String, text: String) -> Dictionary:
	return {"pid": pid, "emoji": emoji, "title": Locale.t(title), "title_key": title, "text": text}


func show(pid: String, view: Dictionary) -> int:
	return Room.show(pid, view)


func show_all(view: Dictionary) -> void:
	for pid in players:
		Room.show(pid, view)


func wait_all(text: String, emoji := "👀") -> void:
	show_all({"kind": "wait", "text": text, "emoji": emoji})


func timer(sec: float) -> Signal:
	return get_tree().create_timer(sec).timeout
