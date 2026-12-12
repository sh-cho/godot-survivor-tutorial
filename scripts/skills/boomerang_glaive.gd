extends Weapon
class_name BoomerangGlaive
## Skill gem (Ranger): hurls a three-bladed glaive that spins out towards
## an enemy, slows to a stop OUT_DISTANCE away, then whips back to you,
## hitting every enemy it passes - once on the way out and again on the
## way back. Glances off walls and turns home early. Uses your bow's damage.

const OUT_DISTANCE := 170.0  # before range bonuses
const OUT_TIME := 0.5
const SPEED_BACK := 300.0
const RADIUS := 11.0  # before attack size
const STEEL := Color(0.85, 0.9, 0.95)


func _init() -> void:
	weapon_name = "Boomerang Glaive"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.9
	weapon_speed_multiplier = 0.8
	attack_type = AttackType.RANGED
	attack_range = 180.0
	mana_cost = 5.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var count := maxi(get_projectile_count(), 1)
	for i in count:
		var glaive := Glaive.new()
		glaive.weapon = self
		glaive.direction = aim.rotated(deg_to_rad((i - (count - 1) / 2.0) * 20.0))
		glaive.distance = OUT_DISTANCE * get_attack_range() / attack_range
		glaive.radius = RADIUS * get_attack_size()
		glaive.target_groups = wielder.get_target_groups()
		glaive.position = wielder.global_position
		wielder.get_parent().add_child(glaive)


class Glaive extends Node2D:
	var weapon: BoomerangGlaive
	var direction := Vector2.RIGHT
	var distance := 170.0
	var radius := 11.0
	var target_groups: Array = []
	var _age := 0.0
	var _out := 0.0  # how far along the way out (0-1)
	var _returning := false
	var _start := Vector2.ZERO
	var _hit_out: Array = []
	var _hit_back: Array = []
	var _spin := 0.0
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		z_index = 3
		_start = global_position

	func _physics_process(delta: float) -> void:
		_age += delta
		var wielder := weapon.get_wielder() if is_instance_valid(weapon) else null
		if wielder == null:
			queue_free()
			return
		var before := global_position
		if not _returning:
			# Fast at first, easing to a stop at the far end.
			_out = minf(_out + delta / BoomerangGlaive.OUT_TIME, 1.0)
			var u := 1.0 - (1.0 - _out) * (1.0 - _out)
			global_position = _start + direction * distance * u
			if _out >= 1.0 or (Arena.current != null and Arena.current.is_blocked(global_position)):
				if Arena.current != null and Arena.current.is_blocked(global_position):
					global_position = before
				_returning = true
		else:
			var to := wielder.global_position - global_position
			var step := BoomerangGlaive.SPEED_BACK * delta
			if to.length() <= step + 6.0:
				queue_free()
				return
			global_position += to.normalized() * step
		_spin += delta * 26.0
		_trail.push_front(global_position)
		if _trail.size() > 6:
			_trail.pop_back()
		var list := _hit_back if _returning else _hit_out
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius + 4.0):
			if list.has(c):
				continue
			list.append(c)
			weapon.hit(c, weapon.get_damage())
		queue_redraw()

	func _draw() -> void:
		for i in range(1, _trail.size()):
			var f := 1.0 - float(i) / _trail.size()
			draw_arc(_trail[i] - global_position, radius * 0.9, _spin - i * 0.6, _spin - i * 0.6 + 2.0, 8, Color(BoomerangGlaive.STEEL, 0.35 * f), 1.5)
		draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, radius * 0.7, Color(0, 0, 0, 0.25))
		draw_set_transform(Vector2.ZERO)
		# Three curved blades round a hub.
		for k in 3:
			var a := _spin + TAU * k / 3.0
			var tip := Vector2.RIGHT.rotated(a) * radius
			var back := Vector2.RIGHT.rotated(a - 0.9) * radius * 0.55
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, back, tip, Vector2.RIGHT.rotated(a + 0.35) * radius * 0.4]),
				BoomerangGlaive.STEEL)
			draw_line(back, tip, Color(1, 1, 1, 0.9), 1.0)
		draw_circle(Vector2.ZERO, 2.5, Color(0.55, 0.35, 0.2))
