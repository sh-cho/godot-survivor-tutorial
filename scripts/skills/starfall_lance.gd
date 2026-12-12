extends Weapon
class_name StarfallLance
## Skill gem (Witch): a bolt of light from the heavens comes down on an
## enemy and stays locked onto it for DURATION seconds, following it as it
## moves (it slides over to the nearest enemy if that one dies). Every
## TICK seconds it burns everything at its foot. Lightning: can shock.
## Up to MAX_LANCES at once. Needs a wand or staff.

const DURATION := 3.0
const TICK := 0.2
const RADIUS := 16.0  # at the foot of the beam, before attack size
const FOLLOW_SPEED := 140.0  # how fast it slides after its target
const RETARGET_RANGE := 90.0
const MAX_LANCES := 2
const LIGHT := Color(1.0, 0.95, 0.7)
const CORE := Color(1.0, 1.0, 0.95)

var _lances: Array = []


func _init() -> void:
	weapon_name = "Starfall Lance"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 4.0
	max_damage = 6.0
	attacks_per_second = 0.4
	attack_range = 220.0
	mana_cost = 12.0


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	_lances = _lances.filter(func(l): return is_instance_valid(l))
	while _lances.size() >= MAX_LANCES:
		_lances.pop_front().finish()
	var lance := Lance.new()
	lance.weapon = self
	lance.target = target
	lance.radius = RADIUS * get_attack_size()
	lance.target_groups = wielder.get_target_groups()
	lance.palette = get_palette()
	lance.position = target.global_position
	wielder.get_parent().add_child(lance)
	_lances.append(lance)


func _exit_tree() -> void:
	for lance in _lances:
		if is_instance_valid(lance):
			lance.queue_free()


class Lance extends Node2D:
	const STRIKE := 0.18  # the bolt crashing down from the sky
	const FADE := 0.35
	const TOP := -260.0  # far above the top of the screen
	var weapon: StarfallLance
	var target: BaseCharacter
	var radius := 16.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _next_tick := STRIKE
	var _ending := -1.0
	var _motes: Array = []  # [x offset, y, speed]
	var _glow: Node

	func finish() -> void:
		if _ending < 0.0:
			_ending = _age

	func _ready() -> void:
		z_index = 20  # over the characters it shines down on
		material = CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		Lighting.attach_glow(self, _colour(), 90.0)

	func _colour() -> Color:
		return palette.get_colour() if palette != null else StarfallLance.LIGHT

	func _physics_process(delta: float) -> void:
		_age += delta
		if _ending >= 0.0:
			if _age - _ending >= FADE:
				queue_free()
			queue_redraw()
			return
		if _age >= StarfallLance.DURATION or not is_instance_valid(weapon) or weapon.get_wielder() == null:
			finish()
			return
		# Locked on: slide after the target; find another if it fell.
		if not is_instance_valid(target) or target.health <= 0.0:
			target = null
			var best := StarfallLance.RETARGET_RANGE
			for c in BaseCharacter.find_living(get_tree(), target_groups):
				var d := c.global_position.distance_to(global_position)
				if d < best:
					best = d
					target = c
		if target != null:
			var to := target.global_position - global_position
			var step := StarfallLance.FOLLOW_SPEED * delta
			global_position += to if to.length() <= step else to.normalized() * step
		# Sparkles drifting down the beam.
		if randf() < 0.6:
			_motes.append([randf_range(-5.0, 5.0), StarfallLance.Lance.TOP * randf_range(0.3, 1.0), randf_range(160.0, 260.0)])
		for m in _motes:
			m[1] += m[2] * delta
		_motes = _motes.filter(func(m): return m[1] < 0.0)
		_next_tick -= delta
		if _next_tick <= 0.0:
			_next_tick += StarfallLance.TICK
			for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
				weapon.hit(c, weapon.get_damage())
		queue_redraw()

	func _draw() -> void:
		var c := _colour()
		var alpha := 1.0
		if _ending >= 0.0:
			alpha = clampf(1.0 - (_age - _ending) / FADE, 0.0, 1.0)
		var flicker := 0.85 + 0.15 * sin(_age * 40.0)
		# The strike: a thin bolt shooting down from the sky first.
		var reach := clampf(_age / STRIKE, 0.0, 1.0)
		var bottom := lerpf(TOP, 0.0, reach)
		var width := radius * (0.9 if _age > STRIKE else 0.35)
		if _ending >= 0.0:
			width *= alpha
		# Wide soft column, narrower bright one, white-hot core.
		draw_rect(Rect2(-width * 1.6, TOP, width * 3.2, bottom - TOP), Color(c, 0.12 * alpha))
		draw_rect(Rect2(-width * 0.8, TOP, width * 1.6, bottom - TOP), Color(c, 0.35 * alpha * flicker))
		draw_rect(Rect2(-width * 0.25, TOP, width * 0.5, bottom - TOP), Color(StarfallLance.CORE, 0.9 * alpha))
		for m in _motes:
			draw_circle(Vector2(m[0], m[1]), 1.0, Color(1, 1, 1, 0.8 * alpha))
		if _age < STRIKE:
			return
		# Where it meets the ground: a burning pool of light and a turning ring of runes.
		var impact := clampf(1.0 - (_age - STRIKE) / 0.25, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius * (1.3 + impact * 1.5), Color(c, (0.3 + impact * 0.5) * alpha))
		draw_circle(Vector2.ZERO, radius * 0.6, Color(StarfallLance.CORE, 0.8 * alpha))
		draw_arc(Vector2.ZERO, radius * 1.6, 0.0, TAU, 32, Color(c, 0.6 * alpha), 1.0)
		for i in 6:
			var a := _age * 2.5 + TAU * i / 6.0
			var p := Vector2.RIGHT.rotated(a) * radius * 1.6
			draw_rect(Rect2(p - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(1, 1, 0.9, 0.9 * alpha))
		draw_set_transform(Vector2.ZERO)
		# Rays bursting out when it first lands.
		if impact > 0.0:
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(Vector2.ZERO, Vector2(cos(a), sin(a) * 0.45) * radius * (2.0 + (1.0 - impact) * 2.0), Color(c, impact * alpha), 1.5)
