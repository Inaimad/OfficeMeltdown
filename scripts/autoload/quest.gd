extends Node
## The mission: get an access card from the guard, find your desk, work (spreadsheet), and then... see the Finale.
## Autoload "Quest"; the level calls reset() when it starts.

signal changed
signal toast(text: String)

enum Stage { TALK_TO_GUARD, FIND_DESK, WORK, DONE }

const DESK_RADIUS := 3.2  # how close you must get to "find" your desk

var stage := Stage.TALK_TO_GUARD
var has_card := false
var desk: Node3D  # the workstation that is yours
var guard: Person
var armed := false  # weapons stay locked until the finale is over


func reset() -> void:
	stage = Stage.TALK_TO_GUARD
	has_card = false
	desk = null
	guard = null
	armed = false
	changed.emit()


func set_armed(v: bool) -> void:
	armed = v
	changed.emit()


## After the finale: the weapons are yours.
func arm() -> void:
	if armed:
		return
	armed = true
	Sfx.play_2d(self, Sfx.pump(), -2.0)
	toast.emit("WEAPONS UNLOCKED   1 PISTOL   2 SHOTGUN   0 GRENADE")
	changed.emit()


func objective() -> String:
	match stage:
		Stage.TALK_TO_GUARD:
			return "TALK TO THE SECURITY GUARD IN THE LOBBY (E) - GET AN ACCESS CARD"
		Stage.FIND_DESK:
			return "TAKE THE LIFT TO THE OPEN SPACE AND FIND YOUR DESK (CACTUS, PINK NOTE)"
		Stage.WORK:
			return "SIT DOWN AT YOUR DESK: LOOK AT IT AND PRESS E TO START WORKING"
	return "MISSION COMPLETE. WHATEVER JUST HAPPENED. (THE WEAPONS ARE YOURS NOW)"


func give_card() -> void:
	if has_card:
		return
	has_card = true
	stage = Stage.FIND_DESK
	Sfx.play_2d(self, Sfx.ding(), -4.0)
	toast.emit("ACCESS CARD ACQUIRED")
	changed.emit()


## The guard was killed before he handed the card over: you take it from the body.
func guard_killed(_who: Node = null) -> void:
	if has_card:
		return
	give_card()
	toast.emit("YOU TOOK THE CARD FROM THE GUARD'S BODY. HR WILL HEAR ABOUT THIS.")


func found_desk() -> void:
	if stage != Stage.FIND_DESK:
		return
	stage = Stage.WORK
	Sfx.play_2d(self, Sfx.ding(), -6.0)
	toast.emit("YOU FOUND YOUR DESK")
	changed.emit()


func can_work() -> bool:
	return stage == Stage.WORK


func start_work(player: Node) -> void:
	if stage != Stage.WORK:
		return
	var ui := get_tree().get_first_node_in_group("spreadsheet") as SpreadsheetUI
	if ui != null and not ui.is_open:
		if not ui.finished.is_connected(work_done):
			ui.finished.connect(work_done, CONNECT_ONE_SHOT)
		ui.open(player as Player)


func work_done() -> void:
	if stage != Stage.WORK:
		return
	stage = Stage.DONE
	changed.emit()
	var player := get_tree().get_first_node_in_group("player") as Player
	var finale := get_tree().get_first_node_in_group("finale") as Finale
	if finale != null:
		finale.play(player)


func _process(_delta: float) -> void:
	if stage != Stage.FIND_DESK or desk == null or not is_instance_valid(desk):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var d := player.global_position - desk.global_position
	d.y = 0.0
	if d.length() < DESK_RADIUS:
		found_desk()
