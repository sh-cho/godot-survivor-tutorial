extends Weapon
class_name SeismicStomp
## Skill gem (Barbarian): stomp three times where you stand, STOMP_GAP
## seconds apart, each sending out a bigger ring of force. The third
## stomp is the strongest and stuns. You can't move until it's done.

const STOMP_GAP := 0.25
const RADII := [38.0, 56.0, 80.0]  # before attack size
const SHARES := [0.6, 0.8, 1.3]
const STUN := 1.0
const EARTH := Color(0.85, 0.7, 0.5)
const DUST_SHEET := "res://assets/vfx/slam_impact.json"


func _init() -> void:
	weapon_name = "Seismic Stomp"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.0
	weapon_speed_multiplier = 0.6
	attack_type = AttackType.MELEE
	attack_range = 60.0
	mana_cost = 9.0
	plays_out_in_full = true


func get_play_out_time() -> float:
	return STOMP_GAP * 2.0 + 0.1


func attack(_target: BaseCharacter) -> void:
	var stomper := Stomper.new()
	stomper.weapon = self
	get_wielder().get_parent().add_child(stomper)


class Stomper extends Node:
	var weapon: SeismicStomp
	var _index := 0
	var _next := 0.0

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			queue_free()
			return
		_next -= delta
		if _next > 0.0:
			return
		_next += SeismicStomp.STOMP_GAP
		_stomp(_index)
		_index += 1
		if _index >= SeismicStomp.RADII.size():
			queue_free()

	func _stomp(index: int) -> void:
		var wielder := weapon.get_wielder()
		var world := wielder.get_parent()
		var at := wielder.global_position
		var radius: float = SeismicStomp.RADII[index] * weapon.get_attack_size()
		var last := index == SeismicStomp.RADII.size() - 1
		var look := HeroAnimator.sheet_frames(SeismicStomp.DUST_SHEET)
		SkillPalette.apply(VfxBurst.spawn(world, at + Vector2(0, 4), look["frames"], look["fps"], radius / 45.0), weapon.get_palette())
		AscFx.flash(world, at, "ring", SeismicStomp.EARTH, radius, 0.3 if not last else 0.4)
		if last:
			AscFx.flash(world, at, "circle", Color(SeismicStomp.EARTH, 0.3), radius, 0.25)
		Lighting.flash(world, at, SeismicStomp.EARTH, radius * 2.0, 0.2)
		var hits: Array = []
		for c in BaseCharacter.find_living_near(weapon.get_tree(), wielder.get_target_groups(), at, radius):
			weapon.hit(c, weapon.get_damage() * SeismicStomp.SHARES[index])
			if last and c.health > 0.0:
				c.apply_stun(SeismicStomp.STUN)
			hits.append(c)
		if last:
			weapon.trigger_super_slam(at, at + Vector2(0, 6), radius)
			weapon.trigger_volcano(Weapon.sort_by_distance(hits, at))
