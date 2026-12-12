extends Weapon
class_name BladeTrap
## Skill gem (Ranger): throws a spring-loaded blade trap in front of an
## enemy. When an enemy steps on it, it snaps open and flings a ring of
## spinning blades: physical damage around it, and everyone hit bleeds.
## At most MAX_TRAPS lie around at once (the oldest goes); each lasts
## TRAP_LIFETIME. Uses your bow's damage.

const MAX_TRAPS := 3
const TRAP_LIFETIME := 10.0
const THROW_TIME := 0.3
const ARM_TIME := 0.25
const TRIGGER_RADIUS := 14.0
const TRIGGER_DELAY := 0.15
const RADIUS := 42.0  # before attack size
const BLEED_SHARE := 0.5
const BLEED_TIME := 4.0
const STEEL := Color(0.8, 0.85, 0.9)

var _traps: Array = []


func _init() -> void:
	weapon_name = "Blade Trap"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.AERIAL, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.4
	weapon_speed_multiplier = 0.7
	attack_type = AttackType.RANGED
	attack_range = 170.0
	mana_cost = 7.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position + target.velocity.normalized() * 12.0)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	_traps = _traps.filter(func(t): return is_instance_valid(t))
	while _traps.size() >= MAX_TRAPS:
		_traps.pop_front().queue_free()
	var trap := Trap.new()
	trap.weapon = self
	trap.thrown_from = wielder.global_position - at
	trap.radius = RADIUS * get_attack_size()
	trap.target_groups = wielder.get_target_groups()
	trap.position = at
	wielder.get_parent().add_child(trap)
	_traps.append(trap)


func _exit_tree() -> void:
	for trap in _traps:
		if is_instance_valid(trap):
			trap.queue_free()
	_traps.clear()


class Trap extends Node2D:
	var weapon: BladeTrap
	var thrown_from := Vector2.ZERO  # offset from the landing spot
	var radius := 42.0
	var target_groups: Array = []
	var _age := 0.0
	var _triggered := -1.0
	var _sprung := -1.0
	var _blades: Array = []  # [angle, spin]

	func _ready() -> void:
		z_index = 0

	func _physics_process(delta: float) -> void:
		_age += delta
		if _sprung >= 0.0:
			if _age - _sprung > 0.35:
				queue_free()
			queue_redraw()
			return
		if not is_instance_valid(weapon) or weapon.get_wielder() == null or _age > BladeTrap.TRAP_LIFETIME:
			queue_free()
			return
		if _triggered < 0.0 and _age > BladeTrap.THROW_TIME + BladeTrap.ARM_TIME:
			if not BaseCharacter.find_living_near(get_tree(), target_groups, global_position, BladeTrap.TRIGGER_RADIUS).is_empty():
				_triggered = _age
		if _triggered >= 0.0 and _age - _triggered >= BladeTrap.TRIGGER_DELAY:
			_spring()
		queue_redraw()

	func _spring() -> void:
		_sprung = _age
		for i in 8:
			_blades.append([TAU * i / 8.0 + randf_range(-0.15, 0.15), randf_range(12.0, 18.0)])
		var world := get_parent()
		Lighting.flash(world, global_position, BladeTrap.STEEL, radius * 2.0, 0.15)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			var damage := weapon.get_damage()
			weapon.hit(c, damage)
			if c.health > 0.0:
				c.apply_dot("bleed", damage * BladeTrap.BLEED_SHARE, BladeTrap.BLEED_TIME)

	func _draw() -> void:
		if _sprung >= 0.0:
			# Blades flying out and spinning, fading at the edge.
			var t := (_age - _sprung) / 0.35
			for blade in _blades:
				var at := Vector2.RIGHT.rotated(blade[0]) * radius * minf(t * 1.4, 1.0)
				at.y *= 0.6
				var spin: float = blade[1] * t
				var a := 1.0 - t
				var p := PackedVector2Array()
				for k in 4:
					var r := 4.5 if k % 2 == 0 else 1.5
					p.append(at + Vector2.RIGHT.rotated(spin + k * PI / 2.0) * r)
				draw_colored_polygon(p, Color(BladeTrap.STEEL, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
			draw_arc(Vector2.ZERO, radius * minf(t * 1.4, 1.0), 0.0, TAU, 28, Color(1.0, 0.4, 0.4, 0.5 * (1.0 - t)), 1.5)
			draw_set_transform(Vector2.ZERO)
			return
		var offset := Vector2.ZERO
		if _age < BladeTrap.THROW_TIME:
			var u := _age / BladeTrap.THROW_TIME
			offset = thrown_from * (1.0 - u) + Vector2(0, -sin(u * PI) * 24.0)
		var armed := _age > BladeTrap.THROW_TIME + BladeTrap.ARM_TIME
		draw_set_transform(offset, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, 7.0, Color(0.2, 0.2, 0.22))
		draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 16, Color(0.55, 0.58, 0.62), 1.5)
		# Teeth round the rim; they twitch when triggered.
		var twitch := 1.5 if _triggered >= 0.0 else 0.0
		for i in 8:
			var a := TAU * i / 8.0
			var base := Vector2.RIGHT.rotated(a) * 6.0
			draw_line(base, base + Vector2.RIGHT.rotated(a) * (3.0 + twitch), BladeTrap.STEEL, 1.5)
		var light := Color(1.0, 0.3, 0.3) if armed else Color(0.5, 0.5, 0.5)
		if armed and _triggered < 0.0:
			light.a = 0.5 + 0.5 * sin(_age * 6.0)
		draw_circle(Vector2.ZERO, 2.0, light)
		draw_set_transform(Vector2.ZERO)
