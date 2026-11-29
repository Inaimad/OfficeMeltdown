class_name PersonHitbox
extends StaticBody3D
## One hit zone of a Person (head, torso, arm, leg). It rides on the animated body part, so bullets
## (rays on layer 1) hit exactly where the body is, and forwards damage to the person.

var person: Person
var part := "torso"  # which body part (hips, torso, head, arm_l, fore_l, ...)
var zone := "torso"  # damage zone (head, torso, arm, leg)


func take_damage(amount: int, hit_pos: Vector3, hit_normal: Vector3) -> void:
	if person != null and is_instance_valid(person):
		person.hit(part, float(amount), hit_pos, hit_normal)


## Called by weapons so a shotgun blast can tear the part off.
func take_weapon_hit(weapon: Weapon, hit_pos: Vector3, hit_normal: Vector3, dir: Vector3) -> void:
	if person != null and is_instance_valid(person):
		person.hit(part, float(weapon.damage), hit_pos, hit_normal, dir, weapon.dismembers)


## Talking: looking at someone who has something to say shows "[E] TALK TO ...".
func interact_prompt() -> String:
	return person.interact_prompt() if person != null and is_instance_valid(person) else ""


func interact(player: Node) -> void:
	if person != null and is_instance_valid(person):
		person.interact(player)
