extends Weapon
class_name Sunder
## Skill gem (Barbarian): slam your weapon down and split the ground: a
## crack races forwards LENGTH pixels, hitting enemies along it. Every
## enemy it hits erupts in a small burst of rock that hits the enemies
## around that one too (BURST_SHARE of the damage).

const LENGTH := 160.0  # before attack size
const HALF_WIDTH := 13.0  # before attack size
const SPEED := 420.0  # how fast the crack runs
const BURST_RADIUS := 28.0  # before attack size
const BURST_SHARE := 0.5
const ROCK := Color(0.65, 0.55, 0.45)
const DUST_SHEET := "res://assets/vfx/slam_impact.json"


func _init() -> void:
	weapon_name = "Sunder"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.0
	weapon_speed_multiplier = 0.8
	attack_type = AttackType.MELEE
	attack_range = 90.0
	mana_cost = 7.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var crack := Crack.new()
	crack.weapon = self
	crack.aim = aim
	crack.length = LENGTH * get_attack_size()
	crack.half_width = HALF_WIDTH * get_attack_size()
	crack.burst_radius = BURST_RADIUS * get_attack_size()
	crack.target_groups = wielder.get_target_groups()
	crack.palette = get_palette()
	crack.position = wielder.global_position + aim * 8.0
	wielder.get_parent().add_child(crack)
	var look := HeroAnimator.sheet_frames(DUST_SHEET)
	SkillPalette.apply(VfxBurst.spawn(wielder.get_parent(), crack.position + Vector2(0, 2), look["frames"], look["fps"], 0.55), crack.palette)


class Crack extends Node2D:
	const FADE := 0.6
	var weapon: Sunder
	var aim := Vector2.RIGHT
	var length := 160.0
	var half_width := 13.0
	var burst_radius := 28.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _reach := 0.0
	var _hit: Array = []
	var _points: Array[Vector2] = [Vector2.ZERO]  # the jagged crack line
	var _bursts: Array = []  # [position, age]
	var _done_at := -1.0

	func _physics_process(delta: float) -> void:
		_age += delta
		for b in _bursts:
			b[1] += delta
		if _done_at < 0.0:
			_reach = minf(_reach + Sunder.SPEED * delta, length)
			while _points[-1].length() < _reach - 8.0:
				var along := _points[-1].length() + randf_range(6.0, 10.0)
				_points.append(aim * along + aim.orthogonal() * randf_range(-3.0, 3.0))
			if Arena.current != null and Arena.current.is_blocked(global_position + aim * _reach):
				_done_at = _age  # the crack stops at walls
			_hit_along()
			if _reach >= length:
				_done_at = _age
		elif _age - _done_at > FADE + 0.4:
			queue_free()
		queue_redraw()

	func _hit_along() -> void:
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			return
		var centre := global_position + aim * _reach * 0.5
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, centre, _reach * 0.5 + half_width):
			if _hit.has(c):
				continue
			var local := c.global_position - global_position
			var along := local.dot(aim)
			if along < -6.0 or along > _reach or absf(local.dot(aim.orthogonal())) > half_width:
				continue
			_hit.append(c)
			var damage := weapon.get_damage()
			weapon.hit(c, damage)
			_burst(c.global_position, damage, c)

	## The rock burst around an enemy the crack ran under.
	func _burst(at: Vector2, damage: float, origin: BaseCharacter) -> void:
		_bursts.append([at - global_position, 0.0])
		var world := get_parent()
		Lighting.flash(world, at, Sunder.ROCK, burst_radius * 2.0, 0.15)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, at, burst_radius):
			if c == origin:
				continue
			weapon.hit(c, damage * Sunder.BURST_SHARE)

	func _draw() -> void:
		var alpha := 1.0
		if _done_at >= 0.0:
			alpha = clampf(1.0 - (_age - _done_at - 0.4) / FADE, 0.0, 1.0)
		# The split in the ground: dark gash with lit edges, wider near you.
		if _points.size() > 1:
			for i in range(1, _points.size()):
				var w := lerpf(3.5, 1.5, float(i) / _points.size())
				draw_line(_points[i - 1], _points[i], Color(0.08, 0.05, 0.04, 0.9 * alpha), w)
				draw_line(_points[i - 1] + Vector2(0, -1), _points[i] + Vector2(0, -1), Color(Sunder.ROCK.lightened(0.2), 0.6 * alpha), 1.0)
		# Dust rolling at the tip while it runs.
		if _done_at < 0.0:
			var tip := aim * _reach
			draw_circle(tip, half_width * 0.8, Color(0.8, 0.72, 0.6, 0.35))
			draw_circle(tip + Vector2(0, -3), half_width * 0.5, Color(0.85, 0.78, 0.65, 0.4))
		# Rock bursts: a ring, chunks flung up and dust.
		for b in _bursts:
			var t: float = b[1]
			if t > 0.5:
				continue
			var u := t / 0.5
			var p: Vector2 = b[0]
			draw_set_transform(p, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, burst_radius * (0.4 + 0.7 * u), 0.0, TAU, 24, Color(Sunder.ROCK, 1.0 - u), 2.0)
			draw_set_transform(Vector2.ZERO)
			for k in 6:
				var a := TAU * k / 6.0 + 0.3
				var chunk := p + Vector2(cos(a), sin(a) * 0.55) * burst_radius * 0.7 * u + Vector2(0, -sin(u * PI) * 14.0)
				draw_rect(Rect2(chunk - Vector2(1.5, 1.5), Vector2(3, 3)), Color(Sunder.ROCK.darkened(0.2), 1.0 - u))
			draw_circle(p + Vector2(0, -4), 6.0 + 8.0 * u, Color(0.8, 0.72, 0.6, 0.3 * (1.0 - u)))
