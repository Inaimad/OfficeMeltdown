class_name CardView
extends Node3D
## What you hold before you are given a weapon: the access card, pinched between thumb and fingers.

const REST := Vector3(0.13, -0.15, -0.36)

var _t := 0.0
var _tween: Tween


func _ready() -> void:
	position = REST
	rotation = Vector3(-0.35, 0.18, -0.06)
	var skin := Hands.skin()
	var white := Mats.solid(Color(0.94, 0.95, 0.97))
	var green := Mats.solid(Color(0.12, 0.55, 0.36))
	var dark := Mats.solid(Color(0.12, 0.12, 0.15))
	var photo := Mats.solid(Color(0.80, 0.62, 0.50))
	var gold := Mats.solid(Color(0.85, 0.7, 0.25))
	var card: Array = [
		Shapes.pbox(Vector3.ZERO, Vector3(0.086, 0.054, 0.003), white, 0.003),
		Shapes.pbox(Vector3(0, 0.0195, 0.0017), Vector3(0.086, 0.015, 0.0006), green, 0.0),
		Shapes.pbox(Vector3(-0.026, -0.004, 0.0017), Vector3(0.024, 0.028, 0.0006), photo, 0.0),
		Shapes.pbox(Vector3(0.012, -0.002, 0.0017), Vector3(0.04, 0.004, 0.0006), dark, 0.0),
		Shapes.pbox(Vector3(0.008, -0.010, 0.0017), Vector3(0.032, 0.003, 0.0006), dark, 0.0),
		Shapes.pbox(Vector3(0.03, -0.019, 0.0017), Vector3(0.012, 0.009, 0.0006), gold, 0.0),
	]
	Build.model(self, card)
	var hand: Array = []
	# thumb on the front of the lower right corner, fingers behind the card, back of the hand below
	hand.append_array(Hands.limb([Vector3(0.056, -0.050, 0.020), Vector3(0.046, -0.034, 0.012), Vector3(0.036, -0.022, 0.006)], 0.0098, skin, 8, 0.0085))
	for i in 3:
		hand.append_array(Hands.limb([Vector3(0.062, -0.046 + i * 0.001, -0.026 - i * 0.004), Vector3(0.046, -0.030 + i * 0.002, -0.012), Vector3(0.034, -0.020, -0.003)], 0.0078, skin, 8, 0.007))
	hand.append(Shapes.pbox(Vector3(0.07, -0.062, -0.03), Vector3(0.06, 0.04, 0.05), skin, 0.014, Vector3(0.3, 0.2, 0.2), false, 3))
	hand.append_array(Hands.forearm(Vector3(0.07, -0.075, -0.035), Vector3(0.16, -0.22, 0.18), true))
	Build.model(self, hand)


func _process(delta: float) -> void:
	_t += delta
	if _tween == null or not _tween.is_running():
		position = REST + Vector3(0, sin(_t * 1.4) * 0.0025, 0)


## The card is brought up into view.
func raise() -> void:
	position = REST + Vector3(0.0, -0.32, 0.05)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "position", REST, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
