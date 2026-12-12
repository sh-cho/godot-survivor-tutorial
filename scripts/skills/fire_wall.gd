extends Weapon
class_name FireWall
## Skill gem (Witch): raises an arc of flames in front of you, facing an
## enemy, for DURATION seconds. Enemies in the flames take fire damage
## (can ignite). Your own projectiles that fly through the wall catch fire:
## every hit they make afterwards adds this skill's fire damage. Only
## projectiles shot straight count: not Aerial ones (rain, mortars, traps),
## not ones from minions or clones, and not things that fall from the sky
## (Comet). Up to MAX_WALLS at once. Needs a wand or staff.

const DURATION := 4.0
const ARC_RADIUS := 62.0  # from where you stood, before attack size
const HALF_ANGLE := 48.0  # degrees each side of the aim
const THICKNESS := 9.0
const BURN_INTERVAL := 0.5
const BURN_SHARE := 0.6  # damage to enemies in the flames vs. added to projectiles
const MAX_WALLS := 2
const FIRE := Color(1.0, 0.5, 0.15)

## Every burning wall (projectiles check them as they fly).
static var walls: Array = []

var _mine: Array = []


func _init() -> void:
	weapon_name = "Fire Wall"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 6.0
	max_damage = 10.0
	attacks_per_second = 0.35
	attack_range = 200.0
	mana_cost = 12.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	_mine = _mine.filter(func(w): return is_instance_valid(w))
	while _mine.size() >= MAX_WALLS:
		_mine.pop_front().queue_free()
	var wall := Wall.new()
	wall.weapon = self
	wall.source = wielder
	wall.aim = wielder.global_position.direction_to(at).angle()
	wall.radius = ARC_RADIUS * get_attack_size()
	wall.target_groups = wielder.get_target_groups()
	wall.position = wielder.global_position
	wielder.get_parent().add_child(wall)
	_mine.append(wall)


## Called by every projectile each step (only while a wall burns): lights
## it if it just crossed one of the walls.
static func check_projectile(projectile: Projectile, from: Vector2) -> void:
	if not is_instance_valid(projectile.source) or not projectile.source.is_in_group("player"):
		return  # minions, clones and monsters don't get it
	if projectile.skill_tags.has(SkillTags.Tag.AERIAL):
		return
	for wall in walls:
		if is_instance_valid(wall) and not projectile.fire_walls.has(wall) \
				and wall.crossed(from, projectile.global_position):
			projectile.fire_walls.append(wall)
			projectile.added_fire += wall.added_fire()
			projectile.queue_redraw()
			Lighting.flash(projectile.get_parent(), projectile.global_position, FIRE, 40.0, 0.15)


func _exit_tree() -> void:
	for wall in _mine:
		if is_instance_valid(wall):
			wall.queue_free()
	_mine.clear()


class Wall extends Node2D:
	const RISE := 0.25
	const FADE := 0.4
	var weapon: FireWall
	var source: BaseCharacter
	var aim := 0.0
	var radius := 62.0
	var target_groups: Array = []
	var _age := 0.0
	var _burn_left := 0.15
	var _fallback := 6.0

	func _ready() -> void:
		z_index = 1
		FireWall.walls.append(self)
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i in 3:
			var glow := Node2D.new()
			glow.position = Vector2.RIGHT.rotated(aim + deg_to_rad(FireWall.HALF_ANGLE) * (i - 1)) * radius
			add_child(glow)
			Lighting.attach_glow(glow, FireWall.FIRE, 60.0)
		if is_instance_valid(weapon):
			_fallback = weapon.get_damage()

	func _exit_tree() -> void:
		FireWall.walls.erase(self)

	## The fire a projectile picks up going through (rolled each time).
	func added_fire() -> float:
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			return weapon.get_damage()
		return _fallback

	## Whether the step from a to b went through the flames.
	func crossed(a: Vector2, b: Vector2) -> bool:
		if _age < RISE * 0.5:
			return false
		var o := global_position
		var da := a.distance_to(o) - radius
		var db := b.distance_to(o) - radius
		if signf(da) == signf(db) and minf(absf(da), absf(db)) > FireWall.THICKNESS:
			return false
		return _in_arc(b)

	func _in_arc(point: Vector2) -> bool:
		var angle := (point - global_position).angle()
		return absf(angle_difference(aim, angle)) <= deg_to_rad(FireWall.HALF_ANGLE)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= FireWall.DURATION + FADE:
			queue_free()
			return
		_burn_left -= delta
		if _burn_left <= 0.0 and _age < FireWall.DURATION:
			_burn_left += FireWall.BURN_INTERVAL
			_burn()
		queue_redraw()

	func _burn() -> void:
		var reach := radius + FireWall.THICKNESS + 6.0
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, reach):
			var d := c.global_position.distance_to(global_position)
			if absf(d - radius) > FireWall.THICKNESS + 6.0 or not _in_arc(c.global_position):
				continue
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				weapon.hit(c, weapon.get_damage() * FireWall.BURN_SHARE)
			else:
				c.take_damage(_fallback * FireWall.BURN_SHARE, SkillTags.Tag.FIRE)

	func _draw() -> void:
		var height := clampf(_age / RISE, 0.0, 1.0)
		var alpha := 1.0
		if _age > FireWall.DURATION:
			alpha = clampf(1.0 - (_age - FireWall.DURATION) / FADE, 0.0, 1.0)
			height *= alpha
		var half := deg_to_rad(FireWall.HALF_ANGLE)
		var count := int(radius * half * 2.0 / 7.0) + 1
		# Scorched ground along the arc.
		draw_arc(Vector2.ZERO, radius, aim - half, aim + half, 24, Color(0.25, 0.08, 0.02, 0.45 * alpha), FireWall.THICKNESS * 1.6)
		draw_arc(Vector2.ZERO, radius, aim - half, aim + half, 24, Color(1.0, 0.45, 0.1, 0.35 * alpha), FireWall.THICKNESS * 0.8)
		# Tongues of flame standing up along it, flickering.
		for i in count:
			var t := float(i) / maxf(count - 1, 1)
			var a := aim - half + t * half * 2.0
			var base := Vector2.RIGHT.rotated(a) * radius
			var seed_ := float(i) * 1.7
			var h := (12.0 + 5.0 * sin(_age * 9.0 + seed_ * 2.3) + 3.0 * sin(_age * 15.0 + seed_)) * height
			var w := 3.5 + sin(seed_) * 0.8
			var sway := sin(_age * 7.0 + seed_) * 2.0
			draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(sway, -h), base + Vector2(w, 0)]),
				Color(1.0, 0.35, 0.05, 0.8 * alpha))
			draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.55, 0), base + Vector2(sway * 0.6, -h * 0.65), base + Vector2(w * 0.55, 0)]),
				Color(1.0, 0.75, 0.25, 0.9 * alpha))
			draw_circle(base + Vector2(0, -1), w * 0.45, Color(1.0, 0.95, 0.7, 0.8 * alpha))
