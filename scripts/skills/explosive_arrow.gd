extends ProjectileWeapon
class_name ExplosiveArrow
## Skill gem (Ranger): an arrow with a lit charge. It sticks in the enemy it
## hits; FUSE_TIME seconds after the first one lands, every arrow stuck in
## that enemy goes off together in one fire blast. More arrows stuck =
## more damage and a bigger blast (up to MAX_STACK arrows). If the enemy
## dies first, the charges still go off where it fell.

const FUSE_TIME := 1.0
const BASE_RADIUS := 28.0  # before attack size
const RADIUS_PER_ARROW := 7.0
const MAX_STACK := 6
const BLAST_SHARE := 0.8  # of each stuck arrow's damage
const FIRE := Color(1.0, 0.55, 0.15)


func _init() -> void:
	weapon_name = "Explosive Arrow"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.5
	weapon_speed_multiplier = 1.1
	attack_type = AttackType.RANGED
	attack_range = 220.0
	mana_cost = 5.0
	projectile_speed = 360.0
	projectile_color = FIRE


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	projectile.on_hit = func(_p: Projectile, target: BaseCharacter, damage: float):
		Fuse.stick(self, target, damage)


## The charges stuck in one enemy: counts down, then blows them all.
class Fuse extends Node2D:
	var weapon: ExplosiveArrow
	var host: BaseCharacter
	var damages: Array[float] = []
	var _age := 0.0
	var _spot := Vector2.ZERO
	var _angles: Array[float] = []

	static func stick(weapon_: ExplosiveArrow, target: BaseCharacter, damage: float) -> void:
		var fuse: Fuse = target.get_meta("explosive_fuse") if target.has_meta("explosive_fuse") else null
		if not is_instance_valid(fuse):
			fuse = Fuse.new()
			fuse.weapon = weapon_
			fuse.host = target
			target.set_meta("explosive_fuse", fuse)
			target.get_parent().add_child(fuse)
			fuse.global_position = target.global_position
		if fuse.damages.size() < ExplosiveArrow.MAX_STACK:
			fuse.damages.append(damage)
			fuse._angles.append(randf_range(-2.4, -0.7))

	func _ready() -> void:
		z_index = 5

	func _physics_process(delta: float) -> void:
		_age += delta
		if is_instance_valid(host) and host.health > 0.0:
			global_position = host.global_position
		if _age >= ExplosiveArrow.FUSE_TIME:
			_blow()
		queue_redraw()

	func _blow() -> void:
		var world := get_parent()
		var count := damages.size()
		var total := 0.0
		for d in damages:
			total += d
		var size := weapon.get_attack_size() if is_instance_valid(weapon) else 1.0
		var radius := (ExplosiveArrow.BASE_RADIUS + ExplosiveArrow.RADIUS_PER_ARROW * (count - 1)) * size
		if is_instance_valid(host):
			host.remove_meta("explosive_fuse")
		for sheet in ["res://assets/vfx/explosion_b.json", "res://assets/vfx/fire_burst_b.json"]:
			var look := HeroAnimator.sheet_frames(sheet)
			if not look["frames"].is_empty():
				VfxBurst.spawn(world, global_position, look["frames"], look["fps"], radius / 22.0, true)
		Lighting.flash(world, global_position, ExplosiveArrow.FIRE, radius * 3.0, 0.3)
		AscFx.flash(world, global_position, "ring", ExplosiveArrow.FIRE, radius, 0.3)
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			var wielder := weapon.get_wielder()
			for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), global_position, radius):
				weapon.hit(c, total * ExplosiveArrow.BLAST_SHARE)
		queue_free()

	func _draw() -> void:
		# The stuck arrows, their charges blinking faster as the fuse runs out.
		var t := _age / ExplosiveArrow.FUSE_TIME
		var blink := 0.5 + 0.5 * sin(_age * (10.0 + 40.0 * t))
		for i in _angles.size():
			var a := _angles[i]
			var base := Vector2(cos(a) * 3.0, -8.0 + sin(a) * 3.0)
			var tail := base + Vector2.RIGHT.rotated(a) * 7.0
			draw_line(base, tail, Color(0.55, 0.4, 0.25), 1.2)
			draw_line(tail, tail + Vector2.RIGHT.rotated(a) * 2.0, Color(0.9, 0.9, 0.85), 1.5)
			draw_circle(base, 1.8, Color(0.25, 0.2, 0.18))
			draw_circle(base, 1.1, Color(1.0, 0.5 + 0.4 * blink, 0.2, 0.6 + 0.4 * blink))
		# Swelling warning ring at the feet.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		var size := weapon.get_attack_size() if is_instance_valid(weapon) else 1.0
		var radius := (ExplosiveArrow.BASE_RADIUS + ExplosiveArrow.RADIUS_PER_ARROW * (damages.size() - 1)) * size
		draw_arc(Vector2.ZERO, radius * t, 0.0, TAU, 28, Color(1.0, 0.5, 0.15, 0.5 * blink), 1.0)
		draw_set_transform(Vector2.ZERO)
