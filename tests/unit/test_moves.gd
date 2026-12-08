extends "res://tests/framework/test_case.gd"
## Movements (D-170): every action the player can pick has its drawing.

const World := preload("res://scripts/world/world.gd")
const Sprite := preload("res://scripts/npc/villager_sprite.gd")


func test_every_move_has_an_animation() -> void:
	for m: Array in World.MOVES:
		assert_true(Sprite.ANIMS.has(m[0]), m[0])
