extends Weapon
class_name MeteorShower
## Skill gem (Witch): burning rocks rain down around you for SHOWER_TIME
## seconds, METEORS of them, each aimed at a random enemy near you (or a
## random spot when there are too few). Each crashes in a small fiery
## blast and leaves a burning patch for PATCH_TIME seconds that burns
## enemies standing on it. Can ignite. Needs a wand or staff.

const METEORS := 6
const SHOWER_TIME := 1.8
const FALL_TIME := 0.45
const AREA := 140.0  # around you, before range bonuses
const BLAST_RADIUS := 24.0  # before attack size
const PATCH_TIME := 1.5
const PATCH_INTERVAL := 0.5
const PATCH_SHARE := 0.25
const FIRE := Color(1.0, 0.5, 0.15)
const BLAST_SHEETS: Array[String] = ["res://assets/vfx/explosion_a.json",
	"res://assets/vfx/explosion_b.json", "res://assets/vfx/explosion_c.json"]


func _init() -> void:
	weapon_name = "Meteor Shower"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 11.0
	max_damage = 17.0
	attacks_per_second = 0.35
	attack_range = 170.0
	mana_cost = 15.0


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var shower := Shower.new()
	shower.weapon = self
	shower.source = wielder
	shower.area = AREA * get_attack_range() / attack_range
	shower.radius = BLAST_RADIUS * get_attack_size()
	shower.target_groups = wielder.get_target_groups()
	shower.palette = get_palette()
	wielder.get_parent().add_child(shower)


## Drops the meteors one by one, around where you are at that moment.
class Shower extends Node:
	var weapon: MeteorShower
	var source: BaseCharacter
	var area := 140.0
	var radius := 24.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _dropped := 0
	var _next := 0.0

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(source) or source.health <= 0.0 or not is_instance_valid(weapon):
			queue_free()
			return
		_next -= delta
		if _next > 0.0:
			return
		_next += MeteorShower.SHOWER_TIME / MeteorShower.METEORS
		_drop()
		_dropped += 1
		if _dropped >= MeteorShower.METEORS:
			queue_free()

	func _drop() -> void:
		var centre := source.global_position
		var near := BaseCharacter.find_living_near(get_tree(), target_groups, centre, area)
		var at: Vector2
		if not near.is_empty() and randf() < 0.8:
			at = near.pick_random().global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		else:
			at = centre + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(30.0, area)
		var meteor := Meteor.new()
		meteor.weapon = weapon
		meteor.source = source
		meteor.radius = radius
		meteor.target_groups = target_groups
		meteor.palette = palette
		meteor.position = at
		source.get_parent().add_child(meteor)


## One rock: a warning shadow while it falls, then the blast and a
## burning patch.
class Meteor extends Node2D:
	const HEIGHT := 180.0
	var weapon: MeteorShower
	var source: BaseCharacter
	var radius := 24.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _landed := false
	var _burn_left := 0.0
	var _from := Vector2(-60, -180)

	func _ready() -> void:
		z_index = 3
		_from = Vector2(randf_range(-70, -40), -HEIGHT)

	func _physics_process(delta: float) -> void:
		_age += delta
		if not _landed and _age >= MeteorShower.FALL_TIME:
			_landed = true
			_crash()
		if _landed:
			_burn_left -= delta
			if _burn_left <= 0.0 and _age < MeteorShower.FALL_TIME + MeteorShower.PATCH_TIME:
				_burn_left += MeteorShower.PATCH_INTERVAL
				if _age > MeteorShower.FALL_TIME + 0.1:
					_burn()
		if _age >= MeteorShower.FALL_TIME + MeteorShower.PATCH_TIME + 0.3:
			queue_free()
		queue_redraw()

	func _crash() -> void:
		var world := get_parent()
		var look := HeroAnimator.sheet_frames(MeteorShower.BLAST_SHEETS.pick_random())
		if not look["frames"].is_empty():
			SkillPalette.apply(VfxBurst.spawn(world, global_position, look["frames"], look["fps"], radius / 22.0, true), palette)
		Lighting.flash(world, global_position, MeteorShower.FIRE, radius * 3.0, 0.3)
		AscFx.flash(world, global_position, "ring", MeteorShower.FIRE, radius, 0.25)
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			return
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			weapon.hit(c, weapon.get_damage())

	func _burn() -> void:
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			return
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius * 0.8):
			weapon.hit(c, weapon.get_damage() * MeteorShower.PATCH_SHARE)

	func _draw() -> void:
		var r := radius
		if not _landed:
			var t := _age / MeteorShower.FALL_TIME
			# Shadow growing where it will land.
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, r * (0.3 + 0.7 * t), Color(0.1, 0.0, 0.0, 0.35))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(1.0, 0.5, 0.15, 0.5), 1.0)
			draw_set_transform(Vector2.ZERO)
			# The rock and its fiery tail.
			var at := _from.lerp(Vector2.ZERO, t * t)
			var back := _from.normalized() * 22.0
			draw_line(at, at + back, Color(1.0, 0.45, 0.1, 0.6), 6.0)
			draw_line(at, at + back * 0.6, Color(1.0, 0.85, 0.4, 0.8), 3.0)
			draw_circle(at, 4.5, Color(0.35, 0.15, 0.08))
			draw_circle(at + Vector2(-1, -1), 2.5, Color(1.0, 0.6, 0.2))
			return
		var since := _age - MeteorShower.FALL_TIME
		var alpha := clampf(1.0 - (since - MeteorShower.PATCH_TIME) / 0.3, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, r * 0.85, Color(0.18, 0.05, 0.02, 0.6 * alpha))
		draw_circle(Vector2.ZERO, r * 0.6, Color(1.0, 0.35, 0.05, (0.35 + 0.15 * sin(_age * 14.0)) * alpha))
		draw_set_transform(Vector2.ZERO)
		for i in 5:
			var a := TAU * i / 5.0 + 0.4
			var base := Vector2(cos(a) * r * 0.5, sin(a) * r * 0.28)
			var h := (6.0 + 3.0 * sin(_age * 11.0 + i * 1.9)) * alpha
			draw_colored_polygon(PackedVector2Array([base + Vector2(-2.5, 0), base + Vector2(0, -h), base + Vector2(2.5, 0)]),
				Color(1.0, 0.6, 0.15, 0.85 * alpha))
