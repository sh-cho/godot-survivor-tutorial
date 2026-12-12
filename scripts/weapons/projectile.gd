extends Node2D
class_name Projectile
## Flies in a straight line and damages the first opponent it touches.
## Drawn as a simple line until we have art for it.

var direction := Vector2.RIGHT
var speed: float = 300.0
var damage: float = 0.0
## Groups it can hit: the shooter's opponents (see BaseCharacter.get_target_groups).
var target_groups: Array = ["enemy"]
## How close (in pixels) a target must be to count as hit.
var hit_radius: float = 8.0
## Removes itself after travelling this far.
var max_distance: float = 300.0
var color := Color.WHITE
## Who fired it, told about hits for on-hit effects (may be dead by then).
var source: BaseCharacter
## Elements of the hit (fire / cold / lightning) for ailments, and whether it crit.
var elements: Array = []
var crit := false
## SkillTags.Tag the hit shows as (damage number colour).
var damage_type: int = SkillTags.Tag.PHYSICAL
## Bounces left: after a hit it flies on to the closest enemy it hasn't hit.
var ricochets: int = 0
## Fire hits: ignite chance and burn strength (from the weapon).
var ignite_chance := Weapon.IGNITE_CHANCE
var ignite_dps := Weapon.IGNITE_DPS
## Enemies it flies through before stopping (-1 = all of them; Sniper).
var pierce := 0
## Turns towards the nearest enemy (radians per second; Wind Dancer).
var homing := 0.0
## The skill's tags (Artillerist and others check them).
var skill_tags: Array = []
const HOMING_RANGE := 140.0
## How far homing looks for an enemy (Guiding Arrow looks further).
var homing_range := HOMING_RANGE
## Above 0: explodes (radius in pixels) when it hits an enemy or a wall or
## runs out of range, hurting every enemy around for its damage.
var explode_radius := 0.0
## How far it looks for the next enemy to bounce to.
const RICOCHET_RANGE := 160.0

var _already_hit: Array[BaseCharacter] = []
## Skills react to their arrows: on_hit(projectile, target, damage) after each
## hit, on_end(position, last_target_or_null) once when it stops for good.
var on_hit := Callable()
var on_end := Callable()
## on_wall(position, normal) each time it hits a wall or rock (bouncing or not).
var on_wall := Callable()
var _last_target: BaseCharacter

var _distance_travelled: float = 0.0

## Animated look (e.g. a spinning bone); empty = a plain coloured line.
var frames: Array[Texture2D] = []
var frames_per_second := 10.0
var sprite_scale := 0.5
var _anim_time := 0.0
## Effect played where it hits an enemy or a wall (one picked at random).
var hit_effect_sheets: Array[String] = []
var hit_effect_scale := 0.5
## Chain Lightning support: jumps from each enemy hit (0 = none).
var chain_bounces := 0
## Alt colour (SkillPalette) for its hit effects and chains; null = original.
var palette: SkillPalette
var chain_damage_share := 0.5
## Fire Wall: flat fire damage added to each hit (gained flying through a
## wall of fire), and the walls it already took fire from.
var added_fire := 0.0
var fire_walls: Array = []
## Bounces off walls and rocks this many more times instead of stopping
## (Snipe Shot).
var wall_bounces := 0


func _ready() -> void:
	rotation = direction.angle()
	# Spells (fire, cold, lightning) glow and light up what they fly past.
	if damage_type in [SkillTags.Tag.FIRE, SkillTags.Tag.COLD, SkillTags.Tag.LIGHTNING]:
		Lighting.attach_glow(self, color, 45.0)


func _physics_process(delta: float) -> void:
	if not frames.is_empty():
		var before := int(_anim_time * frames_per_second)
		_anim_time += delta
		if int(_anim_time * frames_per_second) != before:
			queue_redraw()
	if homing > 0.0:
		_steer(delta)
	var step := speed * delta
	var before_step := global_position
	global_position += direction * step
	_distance_travelled += step
	if not FireWall.walls.is_empty():
		FireWall.check_projectile(self, before_step)
	# Walls and rocks stop projectiles (or turn them back: wall_bounces).
	if Arena.current != null and Arena.current.is_blocked(global_position):
		if wall_bounces > 0:
			_bounce_off_wall(before_step)
			return
		if on_wall.is_valid():
			on_wall.call(before_step, _wall_normal(before_step))
		_play_hit_effect()
		_explode()
		queue_free()
		return

	for target in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, hit_radius):
		if _already_hit.has(target):
			continue
		target.take_damage(damage, damage_type, crit)
		if added_fire > 0.0 and target.health > 0.0:
			target.take_damage(added_fire, SkillTags.Tag.FIRE, crit)
			Weapon.apply_ailments(target, added_fire, [SkillTags.Tag.FIRE], crit)
		_play_hit_effect(target.global_position)
		if chain_bounces > 0 and is_instance_valid(source):
			ChainLightning.start(get_parent(), source, target, damage * chain_damage_share, chain_bounces, crit, palette)
		Weapon.apply_ailments(target, damage, elements, crit, ignite_chance, ignite_dps)
		if is_instance_valid(source) and source.health > 0.0:
			source.on_hit(target, damage)
			source.on_projectile_hit(self, target, damage)
		_already_hit.append(target)
		_last_target = target
		if on_hit.is_valid():
			on_hit.call(self, target, damage)
		if ricochets > 0 and _bounce_from(target):
			return
		if pierce != 0:
			pierce -= 1  # flies on (-1 never runs out)
			continue
		_explode()
		queue_free()
		return

	if _distance_travelled >= max_distance:
		_explode()
		queue_free()


func _play_hit_effect(at = null) -> void:
	if hit_effect_sheets.is_empty() or get_parent() == null:
		return
	var look := HeroAnimator.sheet_frames(hit_effect_sheets.pick_random())
	var burst := VfxBurst.spawn(get_parent(), global_position if at == null else at, look["frames"], look["fps"], hit_effect_scale, true)
	SkillPalette.apply(burst, palette)


func _explode() -> void:
	if on_end.is_valid():
		var callback := on_end
		on_end = Callable()  # only once
		callback.call(global_position, _last_target if is_instance_valid(_last_target) else null)
	if explode_radius <= 0.0 or get_parent() == null:
		return
	var radius := explode_radius
	explode_radius = 0.0  # only once
	var blast := AscFx.blast(get_parent(), source if is_instance_valid(source) else null, global_position,
		radius, damage, color, damage_type, elements)
	blast.target_groups = target_groups


## Reflects off the wall it just flew into: flips whichever direction
## (sideways or up/down) ran into it, or both in a corner.
func _bounce_off_wall(from: Vector2) -> void:
	wall_bounces -= 1
	_play_hit_effect()
	var normal := _wall_normal(from)
	if on_wall.is_valid():
		on_wall.call(from, normal)
	if normal.x != 0.0:
		direction.x = -direction.x
	if normal.y != 0.0:
		direction.y = -direction.y
	global_position = from
	rotation = direction.angle()
	_already_hit.clear()  # can hit the same enemies again on the way back


## Which way the wall it just flew into faces (back towards from):
## sideways, up/down, or both in a corner.
func _wall_normal(from: Vector2) -> Vector2:
	var arena := Arena.current
	var flip_x := arena.is_blocked(Vector2(global_position.x, from.y))
	var flip_y := arena.is_blocked(Vector2(from.x, global_position.y))
	if not flip_x and not flip_y:
		flip_x = true
		flip_y = true
	return Vector2(-signf(direction.x) if flip_x else 0.0, -signf(direction.y) if flip_y else 0.0)


## Homing: turn a little towards the nearest enemy it hasn't hit.
func _steer(delta: float) -> void:
	var best: BaseCharacter = null
	var best_distance := homing_range
	for other in BaseCharacter.find_living(get_tree(), target_groups):
		if _already_hit.has(other):
			continue
		var distance := global_position.distance_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	if best == null:
		return
	var wanted := global_position.direction_to(best.global_position).angle()
	var turn := clampf(angle_difference(direction.angle(), wanted), -homing * delta, homing * delta)
	direction = direction.rotated(turn)
	rotation = direction.angle()


## Turns towards the closest enemy not hit yet. False if there is none in range.
func _bounce_from(from: BaseCharacter) -> bool:
	var best: BaseCharacter = null
	var best_distance := RICOCHET_RANGE
	for other in BaseCharacter.find_living(get_tree(), target_groups):
		if _already_hit.has(other):
			continue
		var distance := from.global_position.distance_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	if best == null:
		return false
	ricochets -= 1
	direction = global_position.direction_to(best.global_position)
	rotation = direction.angle()
	_distance_travelled = 0.0
	return true


func _draw() -> void:
	if added_fire > 0.0:
		# Wreathed in flames from the fire wall: a flickering tail.
		var flicker := sin(_distance_travelled * 0.4) * 1.5
		draw_colored_polygon(PackedVector2Array([Vector2(4, -3), Vector2(-14 + flicker, 0), Vector2(4, 3)]), Color(1.0, 0.45, 0.1, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(3, -1.5), Vector2(-8 - flicker, 0), Vector2(3, 1.5)]), Color(1.0, 0.85, 0.35, 0.9))
	_draw_body()


## The projectile itself (subclasses draw their own).
func _draw_body() -> void:
	if not frames.is_empty():
		var frame := frames[int(_anim_time * frames_per_second) % frames.size()]
		var size := frame.get_size() * sprite_scale
		draw_texture_rect(frame, Rect2(-size / 2.0, size), false)
		return
	draw_line(Vector2(-6, 0), Vector2(6, 0), color, 2.0)
