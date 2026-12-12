extends Weapon
class_name BlightBloom
## Skill gem (Witch): plants a cursed flower by an enemy. For BLOOM_TIME
## seconds it puffs out a cloud of blight every PULSE_INTERVAL seconds:
## chaos damage to every enemy in the cloud. Each enemy killed inside makes
## the flower (and its cloud) grow by GROWTH, up to MAX_GROWTH.
## Up to MAX_BLOOMS at once. Needs a wand or staff.

const BLOOM_TIME := 4.0
const PULSE_INTERVAL := 0.5
const RADIUS := 38.0  # before attack size
const GROWTH := 0.1
const MAX_GROWTH := 1.6
const MAX_BLOOMS := 2
const BLIGHT := Color(0.55, 0.85, 0.25)
const PETAL := Color(0.55, 0.2, 0.6)

var _blooms: Array = []


func _init() -> void:
	weapon_name = "Blight Bloom"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.CHAOS]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 4.0
	max_damage = 7.0
	attacks_per_second = 0.45
	attack_range = 190.0
	mana_cost = 10.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	_blooms = _blooms.filter(func(b): return is_instance_valid(b))
	while _blooms.size() >= MAX_BLOOMS:
		_blooms.pop_front().wither()
	var bloom := Bloom.new()
	bloom.weapon = self
	bloom.radius = RADIUS * get_attack_size()
	bloom.target_groups = wielder.get_target_groups()
	bloom.position = at
	wielder.get_parent().add_child(bloom)
	_blooms.append(bloom)


class Bloom extends Node2D:
	const FADE := 0.4
	var weapon: BlightBloom
	var radius := 38.0
	var target_groups: Array = []
	var growth := 1.0
	var _age := 0.0
	var _next_pulse := 0.3
	var _pulse_flash := 0.0
	var _withering := -1.0
	var _puffs: Array = []  # [offset, age]

	func wither() -> void:
		if _withering < 0.0:
			_withering = _age

	func _ready() -> void:
		z_index = 0

	func _physics_process(delta: float) -> void:
		_age += delta
		_pulse_flash = maxf(_pulse_flash - delta * 3.0, 0.0)
		for puff in _puffs:
			puff[1] += delta
		_puffs = _puffs.filter(func(p): return p[1] < 1.0)
		if _withering < 0.0 and (_age >= BlightBloom.BLOOM_TIME or not is_instance_valid(weapon) or weapon.get_wielder() == null):
			wither()
		if _withering >= 0.0:
			if _age - _withering >= FADE:
				queue_free()
			queue_redraw()
			return
		_next_pulse -= delta
		if _next_pulse <= 0.0:
			_next_pulse += BlightBloom.PULSE_INTERVAL
			_pulse()
		queue_redraw()

	func _pulse() -> void:
		_pulse_flash = 1.0
		var r := radius * growth
		for i in 5:
			_puffs.append([Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.2, 0.9) * r, 0.0])
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, r):
			weapon.hit(c, weapon.get_damage())
			if c.health <= 0.0:
				growth = minf(growth + BlightBloom.GROWTH, BlightBloom.MAX_GROWTH)

	func _draw() -> void:
		var alpha := 1.0
		if _withering >= 0.0:
			alpha = clampf(1.0 - (_age - _withering) / FADE, 0.0, 1.0)
		var grow := clampf(_age / 0.3, 0.0, 1.0)
		var r := radius * growth * grow
		# The cloud.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, r, Color(BlightBloom.BLIGHT, (0.12 + 0.15 * _pulse_flash) * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(BlightBloom.BLIGHT, 0.4 * alpha), 1.0)
		draw_set_transform(Vector2.ZERO)
		for puff in _puffs:
			var t: float = puff[1]
			draw_circle(puff[0] * Vector2(1.0, 0.6) + Vector2(0, -t * 10.0), 3.0 + t * 6.0,
				Color(0.6, 0.9, 0.3, 0.35 * (1.0 - t) * alpha))
		# The flower: a stem, petals opening and a glowing heart.
		var s := 0.7 + 0.3 * growth
		var sway := sin(_age * 2.0) * 1.5
		draw_line(Vector2(0, 2), Vector2(sway, -10 * s), Color(0.25, 0.45, 0.15, alpha), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -2), Vector2(-6, -5), Vector2(-1, -6)]), Color(0.3, 0.55, 0.2, alpha))
		var head := Vector2(sway, -12 * s)
		for i in 5:
			var a := TAU * i / 5.0 + _age * 0.5
			var tip := head + Vector2.RIGHT.rotated(a) * 6.0 * s * grow
			draw_colored_polygon(PackedVector2Array([head, tip + Vector2.RIGHT.rotated(a + 1.2) * 2.5 * s, tip, tip + Vector2.RIGHT.rotated(a - 1.2) * 2.5 * s]),
				Color(BlightBloom.PETAL, alpha))
		draw_circle(head, 2.5 * s, Color(0.75, 1.0, 0.35, (0.7 + 0.3 * _pulse_flash) * alpha))
