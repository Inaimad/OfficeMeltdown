class_name PersonHitbox
extends StaticBody3D
## One hit zone of a Person (head, torso, arm, leg). It rides on the animated body part, so bullets
## (rays on layer 1) hit exactly where the body is, and forwards damage to the person.

var person: Person
var zone := "torso"


func take_damage(amount: int, hit_pos: Vector3, hit_normal: Vector3) -> void:
	if person != null and is_instance_valid(person):
		person.hit(zone, float(amount), hit_pos, hit_normal)
