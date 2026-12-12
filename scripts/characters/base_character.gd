extends CharacterBody2D
class_name BaseCharacter
## Parent class for every character in the game (players and enemies).
## Subclasses (Witch, Ranger, Barbarian, ...) set their own defaults in _init().

signal health_changed(current_health: float, max_health: float)
signal mana_changed(current_mana: float, max_mana: float)
signal energy_shield_changed(current_energy_shield: float, max_energy_shield: float)
signal shield_changed(current_shield: float)
signal died
signal leveled_up(new_level: int)
signal skill_slots_changed(slot_count: int)
signal gold_changed(gold: int)
## Something in the inventory, equipment or skill gems changed (for the UI).
signal gear_changed
## A socketed skill gem reached a new level.
## A socketed skill gem has the experience to level up.
signal gem_ready(gem: SkillGem)
signal gem_levelled(gem: SkillGem)

const BASE_SKILL_SLOTS := 2
const MAX_SKILL_SLOTS := 4
const LEVELS_PER_SKILL_SLOT := 5

## What each attribute point gives (on top of item requirements):
##   Strength: more life. Dexterity: faster attacks and casts. Intelligence: mana regen.
const LIFE_PER_STRENGTH := 2.0
const SPEED_PER_DEXTERITY := 0.01   # +1% attack/cast speed
const MANA_REGEN_PER_INTELLIGENCE := 0.1
## Who attacks whom. Enemies go for you and your clones (group "ally");
## you and your clones go for enemies.
const ENEMY_TARGET_GROUPS := ["player", "ally"]
## "breakable": things you can hit that aren't monsters (Ice Pillars).
const PLAYER_TARGET_GROUPS := ["enemy", "breakable"]

## true: changing a weapon takes out every skill gem. false: only the ones
## the new weapons can't use (e.g. Cyclone when you swap your axe for a bow).
const UNSOCKET_ALL_ON_WEAPON_CHANGE := false

## Free points to spend on the character sheet (C) per level up.
const ATTRIBUTE_POINTS_PER_LEVEL := 3

@export var character_name: String = "Character"
@export var is_enemy_type: bool = false
## The hero you control (WASD, dash, sprint). Clones and enemies are false.
@export var is_player_controlled: bool = false
## Pixels per second.
@export var move_speed: float = 100.0
## Optional: flipped to face the direction the character moves.
@export var sprite: Sprite2D
## Plays sprite-sheet animations (idle, run, attack, summon, death, dash)
## for heroes that have one; null otherwise.
var animator: HeroAnimator

@export_group("Movement")
## Shift + move: move_speed is multiplied by this while you have stamina.
@export var sprint_multiplier: float = 1.5
@export var max_stamina: float = 100.0
## Stamina used per second of sprinting.
@export var sprint_stamina_cost: float = 35.0
## Stamina regained per second, once you've stopped sprinting for stamina_regen_delay seconds.
@export var stamina_regen: float = 25.0
@export var stamina_regen_delay: float = 0.6
## Space: dash this many pixels in the direction you're holding.
@export var dash_distance: float = 80.0
## How long the dash takes (seconds). You can't be hit while dashing.
@export var dash_duration: float = 0.15
## Seconds before you can dash again.
@export var dash_cooldown: float = 1.0

@export_group("Stats")
@export var max_health: float = 100.0
@export var max_mana: float = 50.0
@export var max_energy_shield: float = 0.0
## Mana regained per second.
@export var mana_regen: float = 1.0
## Energy shield starts recharging after this many seconds without taking damage...
@export var energy_shield_recharge_delay: float = 2.0
## ...at this share of max energy shield per second (0.15 = 15%/s).
@export var energy_shield_recharge_rate: float = 0.15
@export var strength: int = 10
@export var intelligence: int = 10
@export var dexterity: int = 10
## Attributes gained per level up (heroes raise their main attribute faster).
@export var strength_per_level: int = 1
@export var dexterity_per_level: int = 1
@export var intelligence_per_level: int = 1

@export_group("Defences")
## Base values; equipped items add on top (see get_defence() etc.).
## How they reduce damage is not decided yet, so take_damage() ignores them for now.
@export var defence: float = 0.0
@export var evasion: float = 0.0
## Chance (in %) to block spell damage.
@export var spell_block: float = 0.0

@export_group("Multipliers")
## These scale every weapon the character holds. 1.0 = no change.
## Later the skill tree will raise them (e.g. 1.2 = +20%).
@export var damage_multiplier: float = 1.0
@export var attack_range_multiplier: float = 1.0
@export var attack_size_multiplier: float = 1.0
## Attack and cast speed (dexterity raises it).
@export var attack_speed_multiplier: float = 1.0
## Added to every weapon's and skill's critical strike chance (0.05 = +5%).
@export var crit_chance_bonus: float = 0.0
## Extra movement speed from items (0.1 = +10%).
@export var move_speed_bonus: float = 0.0

@export_group("Progression")
@export var level: int = 1
@export var exp: float = 0.0
@export var max_exp: float = 30.0

# Current values. They start full in _ready().
var health: float
var mana: float
var energy_shield: float
## Temporary extra protection (e.g. from a skill or potion). Has no maximum and
## does not recharge; it is used up before energy shield and health.
var shield: float = 0.0

var equipment := Equipment.new()
## Players only (null for enemies).
var inventory: Inventory
## Players only. One entry per unlocked skill slot.
var skill_slots: Array[SkillSlot] = []
## Players only. The basic Attack: a locked gem + 6 support sockets whose
## supports apply to the weapons you have equipped.
var attack_slot: SkillSlot

## Status effects from enemy hits. Chill slows movement; ignite burns.
var chill_amount := 0.0
var chill_time := 0.0
var ignite_dps := 0.0
var ignite_time := 0.0
## Shock: takes this much more damage (0.2 = +20%).
var shock_amount := 0.0
var shock_time := 0.0
## Frozen solid (see Enemy.add_freeze_buildup): can't move, act or attack
## until frozen_time runs out. frozen_total is how long this freeze lasts.
var frozen_time := 0.0
var frozen_total := 0.0
## True while burning damage is being applied (enemies don't flash for it).
var is_damage_over_time := false

## Players only: unspent points for strength / dexterity / intelligence.
var attribute_points := 0

## Items that didn't fit in the inventory while not in a room (e.g. on the
## map screen). The next room drops them on the floor next to you.
var overflow_items: Array[Item] = []
## Gems taken out of their sockets during an item move. They're handed back
## (see _finish_item_change) only once the move is done, so they can't land
## in the inventory slot the move is about to fill.
var _items_to_return: Array[Item] = []
var _weapons_changed := false

## Players only. Money for the shop; doesn't take an inventory slot.
var gold: int = 0
## Multiplies gold you pick up (Ascension tree, Lucky Coin relic).
var gold_find := 1.0
## Extra damage for skills with a tag, e.g. {SkillTags.Tag.SPELL: 0.12}
## (class nodes on the Ascension tree).
var tag_damage_bonus := {}
## Relics you own (see Relic): odd or useful passive effects.
var relics: Array[Relic] = []
## Your ascendancy classes (picked at levels 10 and 30) and their effects.
## null for enemies and minions.
var ascendancy: Ascendancy
## Damage taken is multiplied by this (Berserker: 0.75).
var damage_taken_multiplier := 1.0
## Multiplies the next real hit taken (not damage over time), then resets
## to 1 (Ground Slam: launched enemies take double from the next hit).
var next_hit_multiplier := 1.0
## Set while taking damage from the floor (explosions, comets...), so
## "when hit" effects can ignore it.
var is_ground_damage := false
## Seconds left being ignored by enemies (Invoker's Ghost Walk).
var untargetable_time := 0.0
## Damage over time other than burning: kind ("bleed", "poison") -> [dps, seconds].
var dots := {}
## Contagion (see Contagion): true damage every Contagion.TICK seconds,
## spreading to nearby characters of the same side when this one dies.
var contagion_tick := 0.0
var contagion_time := 0.0
var contagion_source: BaseCharacter
var contagion_groups: Array = []
var _contagion_wait := 0.0
## Being knocked back: velocity, seconds left, damage if slammed into a
## wall, and whether it knocks other enemies it passes (Typhoon Lord).
## Chance (0-1) that a skill's knockback works on this character. Enemies
## set it by type (bosses 0). A skill with knockback_chance 0.8 knocks back
## a character with knockback_chance 0.5 40% of the time.
var knockback_chance := 1.0
## Leap Slam: flying from _leap_from to _leap_to (the shadow stays on the ground).
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _leap_time := 0.0
var _leap_duration := 0.0
var _leap_height := 0.0
var _on_land := Callable()
## Witch: Space blinks (teleports) instead of dashing.
var dash_is_blink := false
var _knockback_velocity := Vector2.ZERO
var _knockback_time := 0.0
var _knockback_wall_damage := 0.0
var _knockback_chain := false
var _knocked_by_this: Array = []

## Seconds since this character last took damage (for energy shield recharge).
var time_since_damage := 999.0

## Players only (see _update_player_movement).
var stamina: float
var dash_cooldown_left := 0.0
var _dash_time_left := 0.0
var _dash_direction := Vector2.ZERO
## Last direction you moved, for dashing while standing still.
var _facing := Vector2.RIGHT
var _stamina_regen_wait := 0.0
## Out of stamina: no sprinting until Shift is released.
var exhausted := false

var _initialized := false
var _weapon_nodes := {}  # Equipment.Slot -> Weapon spawned for that slot
## This character's Weapon children, kept up to date as children come and go
## (rather than sorting through every child each frame).
var _weapons: Array[Weapon] = []
var _weapons_dirty := true


func _ready() -> void:
	initialize()


## Sets health/mana to full, creates the inventory and gives the starting weapon.
## Runs once, from _ready(); call it yourself to use a character before it is
## added to the scene (e.g. the player is created on the hero select screen).
## Note: _ready() only runs the first time a node enters the tree, so the
## player keeps its health etc. when it moves from room to room.
func initialize() -> void:
	if _initialized:
		return
	_initialized = true
	child_entered_tree.connect(func(_c: Node) -> void: _weapons_dirty = true)
	child_exiting_tree.connect(func(_c: Node) -> void: _weapons_dirty = true)
	health = max_health
	mana = max_mana
	energy_shield = max_energy_shield
	stamina = max_stamina

	equipment.item_equipped.connect(_on_item_equipped)
	equipment.item_unequipped.connect(_on_item_unequipped)

	if not is_enemy_type:
		attack_slot = SkillSlot.new()
		attack_slot.skill_gem = SkillGem.create_basic_attack()
		inventory = Inventory.new()
		inventory.changed.connect(func(): gear_changed.emit())
		_update_skill_slots()

	# Give the class its starting weapon, unless the scene already has one.
	var has_weapon := get_children().any(func(child): return child is Weapon)
	if not has_weapon and equipment.get_item(Equipment.Slot.MAIN_HAND) == null:
		var item := create_starting_item()
		if item != null:
			equip_item(item, Equipment.Slot.MAIN_HAND)
	if is_player_controlled:
		setup_starting_skills()


## Override to socket skill gems the class starts with (heroes only).
func setup_starting_skills() -> void:
	pass


## Override in subclasses to return the class's starting weapon item.
func create_starting_item() -> Item:
	return null


# --- Defences (base + equipped items) ---------------------------------------

func get_defence() -> float:
	return defence + equipment.get_total("defence")


func get_evasion() -> float:
	return evasion + equipment.get_total("evasion")


func get_spell_block() -> float:
	return spell_block + equipment.get_total("spell_block")


# --- Moving items (inventory, equipment, skill gems, support gems) -------------

## The item at a location, or null.
func get_item_at(location: ItemLocation) -> Item:
	match location.kind:
		ItemLocation.Kind.INVENTORY:
			return inventory.get_item(location.index) if inventory != null else null
		ItemLocation.Kind.EQUIPMENT:
			return equipment.get_item(location.index)
		ItemLocation.Kind.SKILL:
			var slot := get_skill_slot(location.index)
			return slot.skill_gem if slot != null else null
		ItemLocation.Kind.SUPPORT:
			var slot := get_skill_slot(location.index)
			return slot.support_gems[location.support_index] if slot != null else null
	return null


## Whether the item may be put at the location (null = leaving it empty).
func can_place_at(location: ItemLocation, item: Item) -> bool:
	match location.kind:
		ItemLocation.Kind.INVENTORY:
			return inventory != null
		ItemLocation.Kind.EQUIPMENT:
			return item == null or (Equipment.can_go_in_slot(item, location.index) and meets_requirements(item))
		ItemLocation.Kind.SKILL:
			# The Attack socket never takes anything else.
			if location.index == ItemLocation.ATTACK_SLOT or get_skill_slot(location.index) == null:
				return false
			if item == null:
				return true
			# Skill gems also need the right weapon equipped (e.g. Fireball: Wand or Staff).
			return item is SkillGem and meets_requirements(item) \
				and has_weapon_for(item.get_required_weapon_types())
		ItemLocation.Kind.SUPPORT:
			# Needs a skill in the slot that the support works with.
			if get_skill_slot(location.index) == null:
				return false
			if item == null:
				return true
			# A modifiable skill's first socket takes a skill gem instead: one
			# that costs mana (so no auras on minions) and isn't modifiable itself.
			var holder: SkillGem = get_skill_slot(location.index).skill_gem
			if is_skill_socket(location):
				# Each modifiable skill decides which skills it takes (see
				# Weapon.inner_skill_filter): Mirror Arrow skills that cost mana,
				# totems spells or melee, the Aura Statue auras.
				return item is SkillGem and meets_requirements(item) \
					and holder.accepts_inner_skill(item) \
					and has_weapon_for(item.get_required_weapon_types())
			if holder != null and holder.minion_supports_only() and item is SupportGem \
					and not item.supported_tags.has(SkillTags.Tag.MINION):
				return false
			return item is SupportGem and meets_requirements(item) \
				and holder != null \
				and item.can_support(get_skill_tags(location.index)) \
				and not _family_taken(location, item)
	return false


## Whether another socket of this skill already holds a support of the same
## family (Lesser / normal / Greater of one support): a skill takes only one.
func _family_taken(location: ItemLocation, gem: SupportGem) -> bool:
	var slot := get_skill_slot(location.index)
	for i in slot.support_gems.size():
		var other = slot.support_gems[i]
		if i != location.support_index and other is SupportGem and other != gem \
				and other.get_family() == gem.get_family():
			return true
	return false


## Whether the skill in this slot is MODIFIABLE (Mirror Arrow).
func is_modifiable_slot(index: int) -> bool:
	var slot := get_skill_slot(index)
	return index != ItemLocation.ATTACK_SLOT and slot != null and slot.skill_gem != null \
		and slot.skill_gem.get_tags().has(SkillTags.Tag.MODIFIABLE)


## The first support socket of a modifiable skill: holds a skill gem.
func is_skill_socket(location: ItemLocation) -> bool:
	return location.kind == ItemLocation.Kind.SUPPORT and location.support_index == 0 \
		and is_modifiable_slot(location.index)


## The skill gem held in a modifiable skill's first socket, or null.
func get_inner_skill(index: int) -> SkillGem:
	if not is_modifiable_slot(index):
		return null
	return get_skill_slot(index).support_gems[0] as SkillGem


## Level and Str/Dex/Int high enough for the item.
func meets_requirements(item: Item) -> bool:
	return level >= item.required_level and strength >= item.required_strength \
		and dexterity >= item.required_dexterity and intelligence >= item.required_intelligence


## Whether an equipped weapon is one of these types (empty list = always true).
func has_weapon_for(weapon_types: Array) -> bool:
	return weapon_types.is_empty() or find_attack_weapon(weapon_types) != null


## First equipped weapon (main hand first) of one of these types; any
## weapon if the list is empty. null if none.
func find_attack_weapon(weapon_types: Array) -> Weapon:
	for weapon in get_attack_weapons():
		if weapon_types.is_empty() or weapon_types.has(weapon.weapon_type):
			return weapon
	return null


## Whether a skill slot's skill can be used: it needs a gem, and the right
## weapon if the gem asks for one. The Attack row is always usable.
func is_skill_usable(index: int) -> bool:
	if index == ItemLocation.ATTACK_SLOT:
		return true
	var slot := get_skill_slot(index)
	if slot == null or slot.skill_gem == null or not meets_requirements(slot.skill_gem) \
			or not has_weapon_for(slot.skill_gem.get_required_weapon_types()):
		return false
	# Mirror Arrow does nothing without a skill gem in its first socket.
	if is_modifiable_slot(index):
		var inner := get_inner_skill(index)
		return inner != null and meets_requirements(inner) and has_weapon_for(inner.get_required_weapon_types())
	return true


## Tags of the skill in a slot. For the Attack row: the tags of all equipped
## weapons combined (just ATTACK with no weapon).
func get_skill_tags(index: int) -> Array:
	if index == ItemLocation.ATTACK_SLOT:
		var tags: Array = []
		for weapon in get_attack_weapons():
			for tag in weapon.tags:
				if not tags.has(tag):
					tags.append(tag)
		return tags if not tags.is_empty() else [SkillTags.Tag.ATTACK]
	var slot := get_skill_slot(index)
	if slot == null or slot.skill_gem == null:
		return []
	# Modifiable: its own tags plus the held skill's (supports fit either).
	var tags: Array = slot.skill_gem.get_tags().duplicate()
	var inner := get_inner_skill(index)
	if inner != null:
		for tag in inner.get_tags():
			if not tags.has(tag):
				tags.append(tag)
	return tags


## Whether the support at this socket is doing anything. A support can go
## inactive when the skill (or, for Attack, the weapon) is swapped for one it
## doesn't work with.
func is_support_active(location: ItemLocation) -> bool:
	if is_skill_socket(location):
		var inner := get_item_at(location) as SkillGem
		return inner != null and has_weapon_for(inner.get_required_weapon_types())
	var support := get_item_at(location) as SupportGem
	return support != null and get_skill_slot(location.index).skill_gem != null \
		and support.can_support(get_skill_tags(location.index))


## Whether move_item(from, to) would work. The item at "to" (if any) swaps
## into "from", so it must be allowed there too.
func can_move_item(from: ItemLocation, to: ItemLocation) -> bool:
	if from.equals(to):
		return false
	var moving := get_item_at(from)
	var replaced := get_item_at(to)
	if moving == null or moving.locked or (replaced != null and replaced.locked):
		return false
	return can_place_at(to, moving) and can_place_at(from, replaced)


## Dragging an orb onto an item in the inventory uses the orb on it.
func can_use_currency(from: ItemLocation, to: ItemLocation) -> bool:
	var orb := get_item_at(from) as Currency
	return orb != null and to.kind == ItemLocation.Kind.INVENTORY \
		and orb.can_apply_to(get_item_at(to))


func use_currency(from: ItemLocation, to: ItemLocation) -> bool:
	if not can_use_currency(from, to):
		return false
	var orb := get_item_at(from) as Currency
	orb.apply_to(get_item_at(to))
	_use_one(from)
	return true


## Takes one from the stack at the location (removing it when empty).
func _use_one(location: ItemLocation) -> void:
	var item := get_item_at(location)
	item.stack_count -= 1
	if item.stack_count <= 0:
		_set_item_at(location, null)
	elif inventory != null:
		inventory.changed.emit()


## Dragging a stack onto the same kind of stack tops it up.
func can_merge_stacks(from: ItemLocation, to: ItemLocation) -> bool:
	var moving := get_item_at(from)
	var target := get_item_at(to)
	return moving != null and moving.stacks_with(target) and target.stack_count < target.max_stack


func merge_stacks(from: ItemLocation, to: ItemLocation) -> bool:
	if not can_merge_stacks(from, to):
		return false
	var moving := get_item_at(from)
	var target := get_item_at(to)
	var moved := mini(moving.stack_count, target.max_stack - target.stack_count)
	target.stack_count += moved
	moving.stack_count -= moved
	if moving.stack_count <= 0:
		_set_item_at(from, null)
	elif inventory != null:
		inventory.changed.emit()
	return true


## Takes the item out of an inventory or equipment slot (e.g. when selling it).
func remove_item_at(location: ItemLocation) -> Item:
	var item := get_item_at(location)
	if item != null:
		_set_item_at(location, null)
		_finish_item_change()
	return item


## Seconds before an item you threw away can be picked up again.
const THROW_AWAY_PICKUP_DELAY := 30.0


## Whether the item at location can be thrown away (not the locked Attack gem).
func can_throw_away(location: ItemLocation) -> bool:
	var item := get_item_at(location)
	return item != null and not item.locked


## Takes the item out and drops it on the floor (it can't be picked up for
## THROW_AWAY_PICKUP_DELAY seconds). Outside a room (on the map) it's gone.
func throw_away(location: ItemLocation) -> void:
	if not can_throw_away(location):
		return
	var item := remove_item_at(location)
	if item != null and is_inside_tree() and get_parent() is Node2D:
		drop_item(item, THROW_AWAY_PICKUP_DELAY)


## Moves the item at "from" to "to", swapping with whatever is there.
func move_item(from: ItemLocation, to: ItemLocation) -> bool:
	if not can_move_item(from, to):
		return false
	var moving := get_item_at(from)
	var replaced := get_item_at(to)
	_set_item_at(from, replaced)
	_set_item_at(to, moving)
	_finish_item_change()
	return true


## Equips an item that is not in the inventory (e.g. a starting item or a pickup).
## Whatever was in the slot goes to the inventory. Returns false if the item
## can't go in that slot, or the old item has nowhere to go.
func equip_item(item: Item, slot: Equipment.Slot) -> bool:
	if not Equipment.can_go_in_slot(item, slot):
		return false
	var old := equipment.get_item(slot)
	if old != null and inventory != null and inventory.is_full():
		return false
	equipment.set_item(slot, item)
	if old != null and inventory != null:
		inventory.add_item(old)
	_finish_item_change()
	return true


## Equips the item at an inventory index; the old item (if any) takes its place.
func equip_from_inventory(index: int, slot: Equipment.Slot) -> bool:
	return move_item(ItemLocation.inventory(index), ItemLocation.equipment(slot))


## Moves an equipped item into the first free inventory cell.
func unequip_to_inventory(slot: Equipment.Slot) -> bool:
	if inventory == null or inventory.is_full():
		return false
	return move_item(ItemLocation.equipment(slot), ItemLocation.inventory(inventory.find_empty_slot()))


func _set_item_at(location: ItemLocation, item: Item) -> void:
	match location.kind:
		ItemLocation.Kind.INVENTORY:
			inventory.set_item(location.index, item)
		ItemLocation.Kind.EQUIPMENT:
			equipment.set_item(location.index, item)
		ItemLocation.Kind.SKILL:
			var slot := get_skill_slot(location.index)
			# A different skill: its supports come out (they were picked for the old one).
			if slot.skill_gem != item:
				_unsocket_supports(slot)
			slot.skill_gem = item
			_refresh_skill(location.index)
		ItemLocation.Kind.SUPPORT:
			get_skill_slot(location.index).support_gems[location.support_index] = item
			_refresh_skill(location.index)


## Takes every support (and a socketed skill, for Mirror Arrow) out of a slot.
func _unsocket_supports(slot: SkillSlot) -> void:
	for i in slot.support_gems.size():
		if slot.support_gems[i] != null:
			_items_to_return.append(slot.support_gems[i])
			slot.support_gems[i] = null


## Runs after every item move: takes out skills the weapons can't use any
## more, then gives everything taken out back (inventory, or the floor if full).
func _finish_item_change() -> void:
	if _weapons_changed:
		_weapons_changed = false
		for i in skill_slots.size():
			var slot := skill_slots[i]
			if slot.skill_gem == null:
				continue
			if UNSOCKET_ALL_ON_WEAPON_CHANGE or not has_weapon_for(slot.skill_gem.get_required_weapon_types()):
				_items_to_return.append(slot.skill_gem)
				_unsocket_supports(slot)
				slot.skill_gem = null
			else:
				# A skill held inside Mirror Arrow can need a weapon too.
				var inner := slot.support_gems[0] as SkillGem
				if inner != null and not has_weapon_for(inner.get_required_weapon_types()):
					_items_to_return.append(inner)
					slot.support_gems[0] = null
			_refresh_skill(i)
	if _items_to_return.is_empty():
		return
	var returning := _items_to_return.duplicate()
	_items_to_return.clear()
	for item in returning:
		give_item(item)
	gear_changed.emit()


## Puts an item in the inventory; if it's full, drops it on the floor.
func give_item(item: Item) -> void:
	if inventory != null and inventory.add_item(item):
		return
	drop_item(item)


## Drops an item on the floor next to you (or keeps it for the next room
## when you're not in one). pickup_delay: seconds before it can be picked up.
func drop_item(item: Item, pickup_delay: float = 0.0) -> void:
	var world := get_parent() as Node2D
	if world == null or not is_inside_tree():
		overflow_items.append(item)
		return
	var pickup := ItemPickup.new()
	pickup.item = item
	pickup.pickup_delay = pickup_delay
	pickup.position = position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(14, 24)
	world.add_child(pickup)


func _on_item_equipped(slot: Equipment.Slot, item: Item) -> void:
	if item.item_type == Item.ItemType.WEAPON:
		_weapons_changed = true
	_apply_item_stats(item, 1)
	if item.weapon_script != null:
		var weapon := _spawn_weapon(item)
		_weapon_nodes[slot] = weapon
		if attack_slot != null:
			weapon.support_gems = _compatible_supports(attack_slot, weapon.tags)
	_refresh_all_skills()  # skills may need (or lose) this weapon
	gear_changed.emit()


func _on_item_unequipped(slot: Equipment.Slot, item: Item) -> void:
	if item.item_type == Item.ItemType.WEAPON:
		_weapons_changed = true
	_apply_item_stats(item, -1)
	if _weapon_nodes.has(slot):
		_remove_weapon(_weapon_nodes[slot])
		_weapon_nodes.erase(slot)
	_refresh_all_skills()
	gear_changed.emit()


## Adds (sign 1) or removes (sign -1) an equipped item's affixes that change
## the character. Weapon damage/speed/crit affixes only change that weapon
## (see Item.create_weapon_node), so they're skipped here.
func _apply_item_stats(item: Item, sign: int) -> void:
	var life := item.get_affix_value("max_life") * sign
	max_health += life
	health = clampf(health + maxf(life, 0.0), minf(health, 1.0), max_health)
	var mana_gain := item.get_affix_value("max_mana") * sign
	max_mana += mana_gain
	mana = clampf(mana + maxf(mana_gain, 0.0), 0.0, max_mana)
	var es := item.get_affix_value("max_energy_shield") * sign
	max_energy_shield += es
	energy_shield = clampf(energy_shield + maxf(es, 0.0), 0.0, max_energy_shield)
	move_speed_bonus += item.get_affix_value("move_speed") / 100.0 * sign
	# Bows: projectile damage, wands and staves: spell damage (for all skills).
	for pair in [["projectile_damage", SkillTags.Tag.PROJECTILE], ["spell_damage", SkillTags.Tag.SPELL]]:
		var bonus := item.get_affix_value(pair[0]) / 100.0 * sign
		if bonus != 0.0:
			tag_damage_bonus[pair[1]] = tag_damage_bonus.get(pair[1], 0.0) + bonus
	for attribute in ["strength", "dexterity", "intelligence"]:
		var amount := roundi(item.get_affix_value(attribute)) * sign
		if amount != 0:
			add_attribute(attribute, amount)
	if item.item_type != Item.ItemType.WEAPON:
		attack_speed_multiplier += item.get_affix_value("attack_speed") / 100.0 * sign
		crit_chance_bonus += item.get_affix_value("crit_chance") / 100.0 * sign


func _spawn_weapon(item: Item) -> Weapon:
	var weapon := item.create_weapon_node()
	weapon.name = item.item_name.to_pascal_case()
	add_child(weapon)
	return weapon


func _remove_weapon(weapon: Weapon) -> void:
	remove_child(weapon)  # removed right away, so it can't attack again this frame
	weapon.queue_free()


# --- Skill slots ---------------------------------------------------------------

## 2 at level 1, +1 every 5 levels (level 5 -> 3, level 10 -> 4), max 4.
func get_skill_slot_count() -> int:
	return mini(BASE_SKILL_SLOTS + level / LEVELS_PER_SKILL_SLOT, MAX_SKILL_SLOTS)


func _update_skill_slots() -> void:
	var count := get_skill_slot_count()
	var normal := get_normal_slot_count()
	if normal < count:
		# Normal slots go before the ones ascendancies added.
		while normal < count:
			skill_slots.insert(normal, SkillSlot.new())
			normal += 1
		skill_slots_changed.emit(skill_slots.size())


## Skill slots from levelling (not the ones ascendancies added).
func get_normal_slot_count() -> int:
	return skill_slots.filter(func(slot): return slot.granted_by == "").size()


## Adds a skill slot holding a skill that can't be removed (ascendancies).
func grant_skill(gem: SkillGem, ascendancy_id: String) -> void:
	gem.locked = true
	var slot := SkillSlot.new()
	slot.granted_by = ascendancy_id
	slot.skill_gem = gem
	skill_slots.append(slot)
	_refresh_skill(skill_slots.size() - 1)
	skill_slots_changed.emit(skill_slots.size())


## Takes away the slots an ascendancy added (gems in them come back to you).
func remove_granted_skills(ascendancy_id: String) -> void:
	for i in range(skill_slots.size() - 1, -1, -1):
		var slot := skill_slots[i]
		if slot.granted_by != ascendancy_id:
			continue
		_unsocket_supports(slot)
		if slot.weapon_node != null:
			_remove_weapon(slot.weapon_node)
			slot.weapon_node = null
		skill_slots.remove_at(i)
	_finish_item_change()
	skill_slots_changed.emit(skill_slots.size())


func _refresh_all_skills() -> void:
	if attack_slot != null:
		for weapon in get_attack_weapons():
			weapon.support_gems = _compatible_supports(attack_slot, weapon.tags)
	for i in skill_slots.size():
		_refresh_skill(i)


## A numbered skill slot, or the Attack slot for ItemLocation.ATTACK_SLOT.
## null if that slot doesn't exist (locked, or an enemy).
func get_skill_slot(index: int) -> SkillSlot:
	if index == ItemLocation.ATTACK_SLOT:
		return attack_slot
	if index >= 0 and index < skill_slots.size():
		return skill_slots[index]
	return null


## Weapons spawned from equipped items (main hand first). These are what the
## basic Attack uses.
func _compatible_supports(slot: SkillSlot, skill_tags: Array) -> Array[SupportGem]:
	var result: Array[SupportGem] = []
	var families := []
	for gem in slot.get_active_supports():
		if gem.can_support(skill_tags) and not families.has(gem.get_family()):
			families.append(gem.get_family())  # one per family
			result.append(gem)
	return result


func get_attack_weapons() -> Array[Weapon]:
	var weapons: Array[Weapon] = []
	for slot in [Equipment.Slot.MAIN_HAND, Equipment.Slot.OFF_HAND]:
		if _weapon_nodes.has(slot):
			weapons.append(_weapon_nodes[slot])
	return weapons


## Makes the skill's Weapon node match the gems in its slot.
func _refresh_skill(index: int) -> void:
	if index == ItemLocation.ATTACK_SLOT:
		# Attack supports go on every equipped weapon.
		# (each weapon only gets the ones that fit it, e.g. dual wield bow + axe).
		for weapon in get_attack_weapons():
			weapon.support_gems = _compatible_supports(attack_slot, weapon.tags)
		gear_changed.emit()
		return
	var slot: SkillSlot = skill_slots[index]
	var usable := is_skill_usable(index)
	if slot.weapon_node != null and (not usable \
			or slot.weapon_node.get_meta("gem") != slot.skill_gem):
		_remove_weapon(slot.weapon_node)
		slot.weapon_node = null
	if usable and slot.weapon_node == null:
		slot.weapon_node = _spawn_weapon(slot.skill_gem)
		slot.weapon_node.set_meta("gem", slot.skill_gem)
		slot.weapon_node.update_palette()
	if slot.weapon_node != null:
		slot.weapon_node.support_gems = _compatible_supports(slot, get_skill_tags(index))
	gear_changed.emit()


## Main loop, runs every physics frame (60 times a second by default).
## delta = seconds since the last frame, so multiply anything time-based by it.
func _physics_process(delta: float) -> void:
	if health <= 0.0:
		if animator != null:
			animator.update(delta, Vector2.ZERO)  # the death animation
		return
	if infinite_mana and mana < max_mana:
		restore_mana(max_mana - mana)  # keeps the orb full for anything that checks it
	elif mana < max_mana and mana_regen > 0.0:
		restore_mana(mana_regen * delta)
	_show_taken_dot(delta)
	_update_energy_shield(delta)

	_update_status_effects(delta)
	untargetable_time = maxf(untargetable_time - delta, 0.0)
	if frozen_time > 0.0:
		# Stuck in the ice: no moving, thinking or attacking, and the
		# animation stops in its pose. Damage over time still ticks.
		frozen_time -= delta
		velocity = Vector2.ZERO
		if frozen_time <= 0.0:
			frozen_time = 0.0
			on_thaw()
		return
	if stun_time > 0.0:
		# Stunned: no walking, thinking or attacking, but a shove still
		# carries it along (Punt, Earth Wall push it, then it's dazed).
		stun_time -= delta
		velocity = _knockback_velocity if _knockback_time > 0.0 else Vector2.ZERO
		move_and_slide()
		if _knockback_time > 0.0:
			_update_knockback(delta)
		if animator != null:
			animator.update(delta, Vector2.ZERO, get_facing_x())
		_animate_sprite(delta)
		return
	if is_leaping():
		_update_leap(delta)
	elif _knockback_time > 0.0:
		velocity = _knockback_velocity
	elif is_player_controlled:
		velocity = _update_player_movement(delta)
	else:
		velocity = apply_separation(get_move_direction() * move_speed * (1.0 - chill_amount))
	if is_casting() and _knockback_time <= 0.0:
		velocity = Vector2.ZERO  # rooted while the cast animation plays
	if not is_leaping():
		move_and_slide()
	if _knockback_time > 0.0:
		_update_knockback(delta)
	if animator != null:
		animator.update(delta, velocity, get_facing_x())
	elif sprite != null and absf(velocity.x) > 0.1:
		sprite.flip_h = velocity.x < 0.0
	_animate_sprite(delta)

	character_update(delta)
	for relic in relics:
		relic.update(self, delta)
	if ascendancy != null:
		ascendancy.update(delta)
	# The character drives its weapons, so if it is stunned/dead later on,
	# skipping this loop stops all of its attacks at once.
	# An animation like the dash can hold attacks until it finishes
	# (auras keep working).
	var attacks_held := animator != null and animator.is_blocking_attacks()
	# A skill playing out in full holds every skill with the same or a lower
	# priority.
	_play_out_left -= delta
	# The player can switch their weapons' own attacks off (skills only).
	var weapons_off := not GameSettings.weapon_attacks and is_in_group("player")
	var equipment_weapons: Array = _weapon_nodes.values() if weapons_off else []
	if _weapons_dirty:
		_weapons_dirty = false
		_weapons.clear()
		for child in get_children():
			if child is Weapon:
				_weapons.append(child)
	for child: Weapon in _weapons:
		if not is_instance_valid(child) or child.get_parent() != self:
			_weapons_dirty = true  # left this frame: the list is rebuilt next frame
			continue
		if child.auto_attack:
			if weapons_off and equipment_weapons.has(child):
				continue
			if attacks_held and not child.tags.has(SkillTags.Tag.AURA):
				continue
			# (checked for each one: a skill used earlier this frame counts)
			if is_playing_out() and child != _playing_out and not child.tags.has(SkillTags.Tag.AURA) \
					and child.skill_priority <= _playing_out.skill_priority:
				continue
			child.tick(delta)


## Adjusts a walking velocity so characters don't stand inside each other
## (Enemy uses it; everyone else walks as asked).
func apply_separation(walk: Vector2) -> Vector2:
	return walk


## Slows movement by amount (0.35 = 35% slower) for duration seconds.
## A stronger chill replaces a weaker one; the same one refreshes its timer.
func apply_chill(amount: float, duration: float) -> void:
	if amount >= chill_amount:
		chill_amount = amount
		chill_time = maxf(chill_time, duration)


func is_frozen() -> bool:
	return frozen_time > 0.0


## Stunned: can't move, think or attack (stars spin over its head).
var stun_time := 0.0


func is_stunned() -> bool:
	return stun_time > 0.0


## Stuns for duration seconds x get_stun_multiplier() (a longer stun
## replaces a shorter one).
func apply_stun(duration: float) -> void:
	duration *= get_stun_multiplier()
	if duration <= 0.0 or health <= 0.0:
		return
	stun_time = maxf(stun_time, duration)
	StunStars.attach(self)


## How long stuns last on this character (Enemy: shorter for tougher ones).
func get_stun_multiplier() -> float:
	return 1.0


## Freezes this character solid for duration seconds (a block of ice that
## cracks as it breaks out, see FreezeShell).
func freeze(duration: float) -> void:
	if duration <= 0.0 or health <= 0.0:
		return
	frozen_time = duration
	frozen_total = duration
	velocity = Vector2.ZERO
	FreezeShell.attach(self)


## Cold hits on a chilled character build up towards a freeze. Only enemies
## freeze (see Enemy); others ignore it.
func add_freeze_buildup(_damage: float) -> void:
	pass


## The freeze ran out: it broke free.
func on_thaw() -> void:
	pass


## Takes dps damage per second for duration seconds. The stronger burn wins.
func apply_ignite(dps: float, duration: float) -> void:
	if dps >= ignite_dps:
		ignite_dps = dps
		ignite_time = maxf(ignite_time, duration)


## Bleeding ("bleed", physical) or poisoned ("poison", chaos): takes dps
## damage per second for duration seconds. The stronger one wins.
func apply_dot(kind: String, dps: float, duration: float) -> void:
	if health <= 0.0:
		return
	if not dots.has(kind) or dps >= dots[kind][0]:
		dots[kind] = [dps, maxf(duration, dots[kind][1] if dots.has(kind) else 0.0)]


## Contagion: tick true damage every Contagion.TICK seconds for
## Contagion.DURATION seconds (refreshed; the stronger tick wins).
## groups: who it can spread to when this character dies.
func apply_contagion(tick: float, source: BaseCharacter, groups: Array) -> void:
	if health <= 0.0:
		return
	if contagion_time <= 0.0:
		_contagion_wait = _contagion_script().TICK
		_contagion_script().attach_mist(self)
	contagion_tick = maxf(contagion_tick, tick)
	contagion_time = _contagion_script().DURATION
	contagion_source = source
	contagion_groups = groups


## The Contagion skill script, loaded once (by path, not class name, so a
## stale editor class cache can't break the character script).
static var _contagion: Script


static func _contagion_script() -> Script:
	if _contagion == null:
		_contagion = load("res://scripts/skills/contagion.gd")
	return _contagion


## True damage: straight off health, ignoring energy shield, shields,
## shock, damage taken modifiers and blocks. Shown like damage over time.
func take_true_damage(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0:
		return
	is_damage_over_time = true
	_on_damage_taken(amount, SkillTags.Tag.CHAOS, false)
	is_damage_over_time = false
	health = maxf(health - amount, 0.0)
	if health <= 0.0 and infinite_life:
		health = max_health
	health_changed.emit(health, max_health)
	if health <= 0.0:
		die()


## Pushes the character distance pixels in direction over KNOCKBACK_TIME.
## Walls stop it (it never ends up inside one). wall_damage: damage taken
## if it slams into a wall. chain: knocks enemies it passes 20 pixels.
const KNOCKBACK_TIME := 0.18
const CHAIN_KNOCKBACK := 20.0

## duration: how long the push takes (a long push over a short time
## would look like a teleport).
func apply_knockback(direction: Vector2, distance: float, wall_damage: float = 0.0, chain: bool = false,
		duration: float = KNOCKBACK_TIME) -> void:
	if distance <= 0.0 or health <= 0.0 or direction == Vector2.ZERO:
		return
	duration = maxf(duration, 0.01)
	_knockback_velocity = direction.normalized() * distance / duration
	_knockback_time = duration
	_knockback_wall_damage = wall_damage
	_knockback_chain = chain
	_knocked_by_this = [self]


## Rolls skill_chance x this character's knockback_chance; knocks it back
## if it succeeds. Returns whether it did.
func try_knockback(skill_chance: float, direction: Vector2, distance: float, wall_damage: float = 0.0) -> bool:
	if is_leaping() or randf() >= skill_chance * knockback_chance:
		return false
	apply_knockback(direction, distance, wall_damage)
	return true


## Jumps through the air to `to` (over enemies and rocks) in duration
## seconds; on_land is called when it lands. The landing spot is moved
## out of walls. Can't be hit while in the air.
func leap_to(to: Vector2, duration: float, height: float, on_land: Callable = Callable()) -> void:
	if Arena.current != null:
		to = Arena.current.find_open_spot(to, 7.0)
	_leap_from = global_position
	_leap_to = to
	_leap_time = 0.0
	_leap_duration = maxf(duration, 0.01)
	_leap_height = height
	_on_land = on_land
	_knockback_time = 0.0
	_knockback_velocity = Vector2.ZERO


func is_leaping() -> bool:
	return _leap_duration > 0.0


## How high the sprite is off the ground right now (0 when not leaping).
func get_leap_offset() -> float:
	if not is_leaping():
		return 0.0
	return sin(PI * clampf(_leap_time / _leap_duration, 0.0, 1.0)) * _leap_height


func _update_leap(delta: float) -> void:
	_leap_time += delta
	var t := clampf(_leap_time / _leap_duration, 0.0, 1.0)
	velocity = (_leap_to - _leap_from) / _leap_duration
	global_position = _leap_from.lerp(_leap_to, t)
	if t >= 1.0:
		_leap_duration = 0.0
		if _on_land.is_valid():
			_on_land.call()
		_on_land = Callable()


func is_knocked_back() -> bool:
	return _knockback_time > 0.0


func _update_knockback(delta: float) -> void:
	_knockback_time -= delta
	# Slammed into a wall or rock: stop, and take the wall damage once.
	if get_slide_collision_count() > 0:
		if _knockback_wall_damage > 0.0:
			take_damage(_knockback_wall_damage, SkillTags.Tag.PHYSICAL)
			if get_parent() != null:
				DamageNumber.spawn_text(get_parent(), global_position, "Slam!", Color(0.8, 0.9, 1.0), 9)
		_knockback_time = 0.0
	# Knocks other enemies it flies into.
	elif _knockback_chain and get_tree() != null:
		for other in find_living(get_tree(), ["enemy"] if is_enemy_type else []):
			# Along the whole step this frame, so fast pushes can't skip over anyone.
			var passed := Geometry2D.get_closest_point_to_segment(other.global_position,
				global_position - get_position_delta(), global_position)
			if not _knocked_by_this.has(other) and passed.distance_to(other.global_position) < 10.0:
				_knocked_by_this.append(other)
				other.apply_knockback(other.global_position - global_position, CHAIN_KNOCKBACK)
	if _knockback_time <= 0.0:
		_knockback_velocity = Vector2.ZERO
		_knockback_chain = false


## Takes amount more damage (0.2 = +20%) for duration seconds. The stronger shock wins.
func apply_shock(amount: float, duration: float) -> void:
	if amount >= shock_amount:
		shock_amount = amount
		shock_time = maxf(shock_time, duration)


func _update_status_effects(delta: float) -> void:
	if chill_time > 0.0:
		chill_time -= delta
		if chill_time <= 0.0:
			chill_amount = 0.0
	if shock_time > 0.0:
		shock_time -= delta
		if shock_time <= 0.0:
			shock_amount = 0.0
	if ignite_time > 0.0:
		ignite_time -= delta
		is_damage_over_time = true
		take_damage(ignite_dps * delta, SkillTags.Tag.FIRE)
		is_damage_over_time = false
		if ignite_time <= 0.0:
			ignite_dps = 0.0
	if contagion_time > 0.0:
		contagion_time -= delta
		_contagion_wait -= delta
		while _contagion_wait <= 0.0 and health > 0.0:
			_contagion_wait += _contagion_script().TICK
			take_true_damage(contagion_tick)
		if contagion_time <= 0.0:
			contagion_tick = 0.0
	if health <= 0.0:
		return
	for kind in dots.keys():
		var dot: Array = dots[kind]
		dot[1] -= delta
		is_damage_over_time = true
		take_damage(dot[0] * delta, SkillTags.Tag.CHAOS if kind == "poison" else SkillTags.Tag.PHYSICAL)
		is_damage_over_time = false
		if dot[1] <= 0.0:
			dots.erase(kind)
	if sprite != null:
		# self_modulate stacks on top of modulate (hero / rarity tint).
		if frozen_time > 0.0:
			sprite.self_modulate = Color(0.75, 1.1, 1.6)
		elif contagion_time > 0.0:
			sprite.self_modulate = Color(0.95, 0.65, 1.35)
		elif ignite_time > 0.0:
			sprite.self_modulate = Color(1.5, 0.8, 0.5)
		elif dots.has("bleed"):
			sprite.self_modulate = Color(1.5, 0.45, 0.45)
		elif dots.has("poison"):
			sprite.self_modulate = Color(0.7, 1.4, 0.5)
		elif chill_time > 0.0:
			sprite.self_modulate = Color(0.6, 0.85, 1.5)
		elif shock_time > 0.0:
			sprite.self_modulate = Color(1.5, 1.5, 0.5)
		else:
			sprite.self_modulate = Color.WHITE


## Called after one of this character's weapons hits target (enemies use it
## for modifiers like Frost). Does nothing by default.
func on_hit(target: BaseCharacter, damage: float) -> void:
	for relic in relics:
		relic.on_hit(self, target, damage)
	if ascendancy != null:
		ascendancy.on_hit(target, damage)


## A projectile fired by this character hit target (after on_hit).
func on_projectile_hit(projectile: Projectile, target: BaseCharacter, damage: float) -> void:
	if ascendancy != null:
		ascendancy.on_projectile_hit(projectile, target, damage)


## Lets ascendancies change projectiles as they're fired (speed, pierce, homing).
func modify_projectile(projectile: Projectile, weapon: Weapon) -> void:
	if ascendancy != null:
		ascendancy.modify_projectile(projectile, weapon)


## After one of this character's skills attacks or casts (spell echoes).
## from_cast: it went off at the end of its own cast animation, so no
## attack animation is played on top.
func on_skill_used(weapon: Weapon, target: BaseCharacter, from_cast: bool = false) -> void:
	if animator != null and not from_cast:
		var interval := 1.0 / maxf(weapon.get_attacks_per_second(), 0.01)
		var speed := weapon.get_animation_speed()
		if weapon is SummonSkill or weapon is CorpseExplosion:
			animator.play_action("summon", interval, speed)
		elif weapon is Cyclone and animator.has_animation("spin"):
			animator.play_action("spin", interval, speed)  # one full turn per hit
		elif animator.has_animation(weapon.attack_animation):
			# A skill playing out in full plays its animation at its own speed,
			# not squeezed into the attack interval.
			var fit := 0.0 if weapon.plays_out_in_full else interval
			animator.play_action(weapon.attack_animation, fit, speed, weapon.plays_out_in_full)
		else:
			animator.play_action("attack", interval, speed)
	if weapon.plays_out_in_full:
		_playing_out = weapon
		var animation_left := animator.get_action_time_left() if animator != null else 0.0
		_play_out_left = maxf(weapon.get_play_out_time(), animation_left)
	# Any slam shatters this character's Earthshatter spikes.
	if weapon.tags.has(SkillTags.Tag.SLAM) and not Earthshatter.spikes.is_empty():
		Earthshatter.shatter_for(self)
	if ascendancy != null:
		ascendancy.on_skill_used(weapon, target)


## The skill playing out in full (Weapon.plays_out_in_full) and how long
## until it has finished.
var _playing_out: Weapon
var _play_out_left := 0.0


## Whether a skill that plays out in full is still going.
func is_playing_out() -> bool:
	return _play_out_left > 0.0 and is_instance_valid(_playing_out)


## --- Cast animations -------------------------------------------------------
## A skill with a cast_animation (Arrow Barrage...) plays it first: the
## character stands still (can't move or dash) and its other attacks wait.
## The skill goes off on the tag's "release" frame; if the animation is cut
## off before that (e.g. death), it never goes off.

var _cast_weapon: Weapon
var _cast_target: WeakRef
var _cast_tag := ""
var _cast_aim := Vector2.ZERO  # where the target was last seen
var _cast_released := false


func has_cast_animation(tag: String) -> bool:
	return animator != null and animator.has_animation(tag)


## Whether a cast could start now (has the animation and isn't busy).
func can_cast(tag: String) -> bool:
	return has_cast_animation(tag) and not is_casting() and not is_dashing() \
		and _slide_time_left <= 0.0 and not is_leaping() and health > 0.0 \
		and (animator.get_action() == "" or animator.get_priority(animator.get_action()) < animator.get_priority(tag))


## True from the start of a cast until its skill goes off; after that she
## can walk away, which cuts the rest of the animation short.
func is_casting() -> bool:
	return _cast_weapon != null and not _cast_released


func begin_cast(weapon: Weapon, target: BaseCharacter) -> void:
	if not animator.action_frame.is_connected(_on_cast_frame):
		animator.action_frame.connect(_on_cast_frame)
		animator.action_ended.connect(_on_cast_ended)
	_cast_weapon = weapon
	_cast_target = weakref(target)
	_cast_aim = target.global_position
	_cast_tag = weapon.cast_animation
	_cast_released = false
	animator.play_action(_cast_tag, 0.0, weapon.get_animation_speed())
	if animator.get_action() != _cast_tag:
		_cast_weapon = null  # couldn't start after all


func _on_cast_frame(tag: String, frame: int) -> void:
	if tag != _cast_tag or _cast_weapon == null or _cast_released:
		return
	var target := _cast_target.get_ref() as BaseCharacter
	if target != null and (not is_instance_valid(target) or target.health <= 0.0):
		target = null
	if target != null:
		_cast_aim = target.global_position
	if frame < int(animator.get_tag_data(tag).get("release", 0)):
		return
	_cast_released = true
	# Mana is paid now, as the skill goes off (not when the cast started).
	if not is_instance_valid(_cast_weapon) or not spend_mana(_cast_weapon.get_mana_cost()):
		return
	var fx: Dictionary = animator.get_tag_data(tag).get("fx", {})
	if not fx.is_empty() and sprite != null:
		VolleyShockwave.spawn(get_parent(), sprite, fx, animator.get_action_fps())
	if is_instance_valid(_cast_weapon):
		_cast_weapon.release_cast(target, _cast_aim)


func _on_cast_ended(tag: String, _completed: bool) -> void:
	if tag == _cast_tag:
		_cast_weapon = null
		_cast_tag = ""


## Multipliers that change from moment to moment (low life, buffs...).
func get_conditional_damage_multiplier(weapon: Weapon) -> float:
	return ascendancy.get_damage_multiplier(weapon) if ascendancy != null else 1.0


func get_conditional_attack_speed_multiplier() -> float:
	return ascendancy.get_attack_speed_multiplier() if ascendancy != null else 1.0


func get_mana_cost_multiplier(weapon: Weapon) -> float:
	return ascendancy.get_mana_cost_multiplier(weapon) if ascendancy != null else 1.0


## Area / projectile size multiplier for skills with these tags.
func get_size_multiplier(skill_tags: Array) -> float:
	return ascendancy.get_size_multiplier(skill_tags) if ascendancy != null else 1.0


func has_ascendancy(id: String) -> bool:
	return ascendancy != null and ascendancy.ids.has(id)


## 1 + the bonus for any of these skill tags (see tag_damage_bonus).
func get_tag_damage_multiplier(skill_tags: Array) -> float:
	var bonus := 0.0
	for tag in tag_damage_bonus:
		if skill_tags.has(tag):
			bonus += tag_damage_bonus[tag]
	return 1.0 + bonus


func has_relic(id: String) -> bool:
	return relics.any(func(relic): return relic.id == id)


func add_relic(relic: Relic) -> void:
	relics.append(relic)
	relic.on_gained(self)
	gear_changed.emit()


## Players: WASD to move, Shift to sprint (uses stamina), Space to dash.
## Returns the velocity for this frame.
func _update_player_movement(delta: float) -> Vector2:
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	# Sliding after a dash: carried along, slowing to a stop as the dash
	# animation ends. WASD can't steer until then.
	if _slide_time_left > 0.0:
		_slide_time_left -= delta
		_dash_time_left = maxf(_dash_time_left - delta, 0.0)
		return get_slide_velocity()
	if is_casting():
		return Vector2.ZERO  # rooted while the cast animation plays
	var direction := get_move_direction()
	if direction != Vector2.ZERO and _cast_released and animator != null \
			and _cast_tag != "" and animator.get_action() == _cast_tag:
		animator.stop_action()  # the shot is away: moving ends the follow-through
	if direction != Vector2.ZERO:
		_facing = direction.normalized()

	# Dash: a short, fast burst in the held direction (or the way you face).
	if Input.is_action_just_pressed("dash") and dash_is_blink and dash_cooldown_left <= 0.0 and not is_leaping():
		blink(_facing)
	elif Input.is_action_just_pressed("dash") and dash_cooldown_left <= 0.0 and _dash_time_left <= 0.0:
		_dash_direction = _facing
		_dash_time_left = dash_duration
		dash_cooldown_left = dash_cooldown
		play_dash_animation()
		if ascendancy != null:
			ascendancy.on_dash()
	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		if dash_is_blink:
			return Vector2.ZERO  # blinked: stands still for that moment
		_spawn_dash_ghost()
		return _dash_direction * dash_distance / dash_duration

	# Sprint: faster while Shift is held and you're moving, draining stamina.
	var sprint_held := Input.is_action_pressed("sprint")
	if not sprint_held:
		exhausted = false
	var sprinting := sprint_held and direction != Vector2.ZERO and not exhausted and stamina > 0.0
	if sprinting:
		stamina = maxf(stamina - sprint_stamina_cost * delta, 0.0)
		_stamina_regen_wait = stamina_regen_delay
		if stamina <= 0.0:
			exhausted = true
	else:
		_stamina_regen_wait -= delta
		if _stamina_regen_wait <= 0.0:
			stamina = minf(stamina + stamina_regen * delta, max_stamina)

	var speed := move_speed * (1.0 + move_speed_bonus) * (sprint_multiplier if sprinting else 1.0)
	if ascendancy != null:
		speed *= ascendancy.get_move_speed_multiplier()
	return direction * speed * (1.0 - chill_amount)


## Teleports up to dash_distance in direction, instantly. It passes over
## rocks and walls but always lands on open ground (the furthest open spot
## along the way). Uses the dash cooldown.
const BLINK_INVULNERABLE := 0.1

func blink(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var start := global_position
	var landing := start
	var arena := Arena.current
	var step := 4.0
	var distance := dash_distance
	while distance > 0.0:
		var spot := start + direction.normalized() * distance
		if arena == null or arena.is_walkable(spot, 6.0):
			landing = spot
			break
		distance -= step
	dash_cooldown_left = dash_cooldown
	_knockback_time = 0.0
	global_position = landing
	untargetable_time = maxf(untargetable_time, BLINK_INVULNERABLE)
	invalidate_living()
	_dash_time_left = BLINK_INVULNERABLE  # a moment of not being hit
	_dash_direction = Vector2.ZERO
	play_dash_animation(direction)
	if get_parent() != null:
		AscFx.flash(get_parent(), start, "implode", Color(0.75, 0.5, 1.0), 14.0, 0.25)
		AscFx.flash(get_parent(), landing, "ring", Color(0.75, 0.5, 1.0), 16.0, 0.3)
		_spawn_dash_ghost_at(start + (sprite.position if sprite != null else Vector2.ZERO))
	if ascendancy != null:
		ascendancy.on_dash()


## The way the player last moved (or is facing).
func get_facing_direction() -> Vector2:
	return _facing


func is_dashing() -> bool:
	return _dash_time_left > 0.0


# --- Look: shadow and movement animation ------------------------------------------

const WALK_SWAY := 0.12      ## radians the sprite rocks each way while walking
const WALK_BOB := 1.5        ## pixels it bobs up
const WALK_CYCLE := 12.0     ## rocking speed
const DASH_TILT := 0.4       ## radians it leans while dashing

var _anim_time := 0.0
var _sprite_base_position = null  # Vector2 once known
var _sprite_base_scale = null  # Vector2 once known
## Thrown through the air (Punt): sprite lifted this many px and scaled up.
var air_lift := 0.0
var air_scale := 1.0
var air_rotation := 0.0  # radians, tipped over while thrown
var _shadow: CharacterShadow


## Walking: the sprite rocks back and forth and bobs. Dashing: it leans into
## the dash (left/right by the dash direction; straight up/down leans the way
## the sprite faces). Standing: it settles back upright. Also keeps a small
## shadow under the character's feet (the shadow itself never moves).
func _animate_sprite(delta: float) -> void:
	if sprite == null:
		return
	if _sprite_base_position == null:
		_sprite_base_position = sprite.position
		_sprite_base_scale = sprite.scale
	if _shadow == null and sprite.texture != null:
		_shadow = CharacterShadow.new()
		# Sized from the visible pixels (hero art has empty space around it).
		var texture_size := sprite.texture.get_size()
		var used := Rect2(Vector2.ZERO, texture_size)
		var image := sprite.texture.get_image()
		if image != null:
			used = Rect2(image.get_used_rect())
		var scale_ := sprite.scale.abs()
		var width := used.size.x * scale_.x * (0.6 if texture_size.x > 32 else 0.92)
		_shadow.radius = Vector2(width * 0.5, width * 0.2)
		var feet := (used.end.y - texture_size.y / 2.0) * scale_.y
		_shadow.position = _sprite_base_position + Vector2(0, feet - 2.0 * scale_.y * (2.0 if texture_size.x > 32 else 1.0) + 1.0)
		add_child(_shadow)
	var target_rotation := 0.0
	var target_offset := 0.0
	var follow := 1.0 - exp(-delta * 18.0)
	sprite.scale = _sprite_base_scale * air_scale
	if air_lift > 0.0:
		sprite.rotation = air_rotation
		sprite.position.y = _sprite_base_position.y - air_lift
		return
	if is_leaping():
		sprite.rotation = lerpf(sprite.rotation, 0.0, follow)
		sprite.position.y = _sprite_base_position.y - get_leap_offset()
		return
	if animator != null:
		pass  # the sprite sheet animates walking and dashing itself
	elif is_dashing() and not dash_is_blink:
		var side := signf(_dash_direction.x) if absf(_dash_direction.x) > 0.1 else (-1.0 if sprite.flip_h else 1.0)
		target_rotation = DASH_TILT * side
		_anim_time = 0.0
	elif velocity.length() > 5.0:
		_anim_time += delta
		target_rotation = sin(_anim_time * WALK_CYCLE) * WALK_SWAY
		target_offset = -absf(sin(_anim_time * WALK_CYCLE)) * WALK_BOB
		follow = 1.0 - exp(-delta * 35.0)  # follow the swing closely
	else:
		_anim_time = 0.0
	sprite.rotation = lerpf(sprite.rotation, target_rotation, follow)
	sprite.position.y = lerpf(sprite.position.y, _sprite_base_position.y + target_offset, follow)


## A fading copy of the sprite left behind while dashing.
func _spawn_dash_ghost() -> void:
	if sprite != null:
		_spawn_dash_ghost_at(sprite.global_position)


func _spawn_dash_ghost_at(at: Vector2) -> void:
	if sprite == null or get_parent() == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.rotation = sprite.rotation
	ghost.modulate = Color(sprite.modulate, 0.5)
	get_parent().add_child(ghost)
	ghost.global_position = at
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ghost.queue_free)


## Which way to move this frame (length 0 to 1). Players use WASD;
## enemies stand still until they get their own AI (override this).
func get_move_direction() -> Vector2:
	if not is_player_controlled:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


## Override in subclasses for extra per-frame logic (AI, regen, ...).
func character_update(_delta: float) -> void:
	pass


## Damage goes to shield first, then energy shield, then health.
## damage_type: a SkillTags.Tag (PHYSICAL, FIRE, COLD, LIGHTNING, CHAOS);
## crit: whether it was a critical strike. Both only change how it's shown.
func take_damage(amount: float, damage_type: int = SkillTags.Tag.PHYSICAL, crit: bool = false) -> void:
	if amount <= 0.0 or health <= 0.0 or is_dashing() or is_leaping():
		return
	# Relics like Aegis Shard (and Wind Dancer) can stop a hit outright.
	if not is_damage_over_time:
		for relic in relics:
			if relic.try_block_hit(self):
				return
		if ascendancy != null and not is_ground_damage and ascendancy.try_block_hit():
			return
		for relic in relics:
			relic.on_damaged(self, amount)
		# "When hit" effects: real hits only, not burning or floor damage.
		if ascendancy != null and not is_ground_damage:
			ascendancy.on_hit_taken(amount)
	amount *= damage_taken_multiplier
	if next_hit_multiplier != 1.0 and not is_damage_over_time:
		amount *= next_hit_multiplier
		next_hit_multiplier = 1.0
	time_since_damage = 0.0  # interrupts energy shield recharge
	amount *= 1.0 + shock_amount
	_on_damage_taken(amount, damage_type, crit)

	if shield > 0.0:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
		shield_changed.emit(shield)

	if amount > 0.0 and energy_shield > 0.0:
		var absorbed := minf(energy_shield, amount)
		energy_shield -= absorbed
		amount -= absorbed
		energy_shield_changed.emit(energy_shield, max_energy_shield)

	if amount > 0.0:
		health = maxf(health - amount, 0.0)
		if health <= 0.0 and infinite_life:
			health = max_health
			if get_parent() != null:
				DamageNumber.spawn_text(get_parent(), global_position + Vector2(0, -22), "Undying!", Color(1.0, 0.85, 0.3), 10)
		health_changed.emit(health, max_health)
		if health <= 0.0:
			die()


## Groups this character attacks (see ENEMY_TARGET_GROUPS).
func get_target_groups() -> Array:
	return ENEMY_TARGET_GROUPS if is_enemy_type else PLAYER_TARGET_GROUPS


## Every living character in these groups. Hundreds of callers ask every
## frame (each enemy for its target, each skill for its), so the answer is
## worked out once per physics frame per group list and shared; deaths,
## spawns and untargetable changes throw it away (invalidate_living).
## The list is read-only: copy it (duplicate()) to change it.
static var _living_cache := {}
static var _living_frame := -1


static func find_living(tree: SceneTree, groups: Array) -> Array[BaseCharacter]:
	var frame := Engine.get_physics_frames()
	if frame != _living_frame:
		_living_frame = frame
		_living_cache.clear()
		_near_grids.clear()
	var cached = _living_cache.get(groups)
	if cached != null:
		return cached
	var result: Array[BaseCharacter] = []
	for group in groups:
		for node in tree.get_nodes_in_group(group):
			var character := node as BaseCharacter
			if character != null and character.health > 0.0 and character.untargetable_time <= 0.0:
				result.append(character)
	result.make_read_only()
	_living_cache[groups] = result
	return result


## Someone died, appeared, left or became untargetable: find_living works
## its lists out again.
static func invalidate_living() -> void:
	_living_cache.clear()
	_near_grids.clear()


## The living characters in groups within radius of at (exact distances),
## found through a grid of find_living's list instead of checking everyone:
## for things asking every frame about a small area (projectiles, traps).
## The grid is built once per frame from where everyone stood then, so
## cells are searched NEAR_MARGIN further than radius to cover moves since.
const NEAR_CELL := 32.0
const NEAR_MARGIN := 24.0
## Past this radius a grid search costs more than checking everyone.
const NEAR_MAX_RADIUS := 96.0
static var _near_grids := {}


static func find_living_near(tree: SceneTree, groups: Array, at: Vector2, radius: float) -> Array[BaseCharacter]:
	var living := find_living(tree, groups)  # (also clears last frame's grids)
	var result: Array[BaseCharacter] = []
	var radius_sq := radius * radius
	if radius > NEAR_MAX_RADIUS or living.size() < 24:
		for c in living:
			if c.global_position.distance_squared_to(at) <= radius_sq:
				result.append(c)
		return result
	var grid = _near_grids.get(groups)
	if grid == null:
		grid = {}
		for c in living:
			var cell := Vector2i((c.global_position / NEAR_CELL).floor())
			var list = grid.get(cell)
			if list == null:
				grid[cell] = [c]
			else:
				list.append(c)
		_near_grids[groups] = grid
	var reach := radius + NEAR_MARGIN
	var low := Vector2i(((at - Vector2(reach, reach)) / NEAR_CELL).floor())
	var high := Vector2i(((at + Vector2(reach, reach)) / NEAR_CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var list = grid.get(Vector2i(x, y))
			if list == null:
				continue
			for c in list:
				if is_instance_valid(c) and c.health > 0.0 and c.global_position.distance_squared_to(at) <= radius_sq:
					result.append(c)
	return result


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_READY:
		invalidate_living()


## Everyone this character fights that is still alive.
func get_opponents() -> Array[BaseCharacter]:
	return find_living(get_tree(), get_target_groups())


## Called with every hit's final amount. The player sees the damage they
## take too: a red number with a minus (bigger for crits). Burning etc. is added up and shown every
## TAKEN_DOT_INTERVAL seconds instead of every frame. Enemies override this.
const TAKEN_COLOUR := Color(1.0, 0.3, 0.3)
const TAKEN_DOT_INTERVAL := 0.5
var _taken_dot := 0.0
var _taken_dot_timer := 0.0

const HURT_COOLDOWN := 0.8
var _last_hurt := -10.0


func _on_damage_taken(amount: float, _damage_type: int, crit: bool) -> void:
	if not is_in_group("player") or get_parent() == null:
		return
	if is_damage_over_time:
		_taken_dot += amount
		return
	DamageNumber.spawn_text(get_parent(), global_position + Vector2(0, -10),
		"-%d%s" % [maxi(roundi(amount), 1), "!" if crit else ""], TAKEN_COLOUR, 13 if crit else 11)
	_play_hurt()


## The hit reaction (a sheet's "hurt" animation), at most every
## HURT_COOLDOWN seconds so a swarm doesn't keep her doubled over.
func _play_hurt() -> void:
	if animator == null or not animator.has_animation("hurt") or is_playing_out():
		return  # (a skill playing out in full isn't cut off)
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_hurt < HURT_COOLDOWN:
		return
	_last_hurt = now
	animator.play_action("hurt")


func _show_taken_dot(delta: float) -> void:
	if _taken_dot <= 0.0:
		return
	_taken_dot_timer += delta
	if _taken_dot_timer < TAKEN_DOT_INTERVAL:
		return
	_taken_dot_timer = 0.0
	if _taken_dot >= 0.5 and get_parent() != null:
		DamageNumber.spawn_text(get_parent(), global_position + Vector2(0, -10),
			"-%d" % roundi(_taken_dot), TAKEN_COLOUR.darkened(0.15), 10)
	_taken_dot = 0.0



## Energy shield recharges once you haven't been hit for a while.
func _update_energy_shield(delta: float) -> void:
	time_since_damage += delta
	if is_recharging_energy_shield():
		energy_shield = minf(energy_shield + max_energy_shield * energy_shield_recharge_rate * delta, max_energy_shield)
		energy_shield_changed.emit(energy_shield, max_energy_shield)


func is_recharging_energy_shield() -> bool:
	return energy_shield < max_energy_shield and time_since_damage >= energy_shield_recharge_delay


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


## Returns false (and spends nothing) if there isn't enough gold.
func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func restore_mana(amount: float) -> void:
	mana = minf(mana + amount, max_mana)
	mana_changed.emit(mana, max_mana)


## True if spend_mana(amount) would succeed (spends nothing).
func has_mana(amount: float) -> bool:
	return infinite_mana or mana >= amount


## Returns false (and spends nothing) if there is not enough mana.
func spend_mana(amount: float) -> bool:
	if infinite_mana:
		return true  # the "mana" code: skills cost nothing
	if mana < amount:
		return false
	mana -= amount
	mana_changed.emit(mana, max_mana)
	return true


func recharge_energy_shield(amount: float) -> void:
	energy_shield = minf(energy_shield + amount, max_energy_shield)
	energy_shield_changed.emit(energy_shield, max_energy_shield)


func add_shield(amount: float) -> void:
	shield += amount
	shield_changed.emit(shield)


func die() -> void:
	invalidate_living()  # out of everyone's target lists from now on
	if contagion_time > 0.0:
		contagion_time = 0.0
		_contagion_script().spread(self)
	if animator != null and not is_enemy_type:
		# Play the death animation; the death screen waits for it.
		death_animation_time = animator.play_death()
	died.emit()
	if is_enemy_type:
		queue_free()
	elif death_animation_time <= 0.0:
		# Keep the player node (and its camera) around for the death screen.
		hide()


## The "mana" code (see MapGenerator.CHEAT_CODES): mana never runs out.
var infinite_mana := false
## The "life" code: hits still land, but at 0 health you're back to full
## instead of dying (for testing bosses).
var infinite_life := false


## How long the death animation runs (0 = none); read by the death screen.
var death_animation_time := 0.0


## Set by a skill that plays out in full (Leap Slam): the way to face until
## it has (so walking can't turn him round mid-slam). 0 = no lock.
var _facing_lock := 0.0


func lock_facing(side: float) -> void:
	_facing_lock = signf(side)


## Which way an animated sprite should face (sign of x); 0 keeps it.
## Default: the way it moves. Enemies face their target when standing.
func get_facing_x() -> float:
	if _facing_lock != 0.0:
		if is_leaping() or is_playing_out():
			return _facing_lock
		_facing_lock = 0.0
	if is_casting():
		return _cast_aim.x - global_position.x  # faces what she's shooting at
	return velocity.x


## After a blink (or stepping out of a portal) she slides on: starts at
## SLIDE_SPEED in the dash direction and slows evenly to a stop exactly when
## the dash animation ends (distance = SLIDE_SPEED x animation time / 2).
## Movement keys can't change the direction until then. Only heroes with a
## dash animation slide.
const SLIDE_SPEED := 320.0
var _slide_direction := Vector2.ZERO
var _slide_duration := 0.0
var _slide_time_left := 0.0


func get_slide_velocity() -> Vector2:
	if _slide_time_left <= 0.0 or _slide_duration <= 0.0:
		return Vector2.ZERO
	return _slide_direction * SLIDE_SPEED * (_slide_time_left / _slide_duration)


func is_sliding() -> bool:
	return _slide_time_left > 0.0


## Coming out of a portal into a room, or dashing: the dash animation.
## slide_direction: which way to skid while it plays (none = no skid).
func play_dash_animation(slide_direction: Vector2 = Vector2.ZERO) -> void:
	if animator == null or not animator.has_animation("dash"):
		return
	animator.play_action("dash")
	if slide_direction != Vector2.ZERO:
		_slide_direction = slide_direction.normalized()
		_slide_duration = animator.get_duration("dash")
		_slide_time_left = _slide_duration


func gain_exp(amount: float) -> void:
	_give_gem_exp(amount)
	exp += amount
	# while-loop so one big XP gain can give several levels, keeping the leftover XP
	while exp >= max_exp:
		exp -= max_exp
		level_up()


## Socketed skill gems (and the gem held in Mirror Arrow) get the same
## experience. A gem that levels up rebuilds its skill at the new level.
func _give_gem_exp(amount: float) -> void:
	for index in skill_slots.size():
		var slot: SkillSlot = skill_slots[index]
		if slot.skill_gem is SkillGem and slot.skill_gem.add_exp(amount):
			gem_ready.emit(slot.skill_gem)
		var inner := get_inner_skill(index)
		if inner != null and inner.add_exp(amount):
			gem_ready.emit(inner)


## Socketed skill gems (and gems held in modifiable skills) with enough
## experience to level up: [[location, gem], ...].
func get_gems_ready_to_level() -> Array:
	var ready := []
	for index in skill_slots.size():
		var slot: SkillSlot = skill_slots[index]
		if slot.skill_gem is SkillGem and slot.skill_gem.is_ready_to_level():
			ready.append([ItemLocation.skill(index), slot.skill_gem])
		var inner := get_inner_skill(index)
		if inner != null and inner.is_ready_to_level():
			ready.append([ItemLocation.support(index, 0), inner])
	return ready


## Levels up the skill gem at a skill (or modifiable skill's first) socket,
## if it has the experience and you have the attribute for the next level.
func level_up_gem(location: ItemLocation) -> bool:
	var gem := get_item_at(location) as SkillGem
	if gem == null or gem.level_up_problem(self) != "":
		return false
	gem.level_up()
	if location.kind == ItemLocation.Kind.SKILL:
		var slot := get_skill_slot(location.index)
		if slot.weapon_node != null:
			_remove_weapon(slot.weapon_node)
			slot.weapon_node = null
		_refresh_skill(location.index)
	gem_levelled.emit(gem)  # a clone/totem uses the new level next time
	gear_changed.emit()
	return true


## Raises (or lowers, with a negative amount) an attribute and its bonus.
## attribute: "strength", "dexterity" or "intelligence".
func add_attribute(attribute: String, amount: int) -> void:
	match attribute:
		"strength":
			strength += amount
			max_health += amount * LIFE_PER_STRENGTH
			health = clampf(health + amount * LIFE_PER_STRENGTH, minf(health, 1.0), max_health)
		"dexterity":
			dexterity += amount
			attack_speed_multiplier += amount * SPEED_PER_DEXTERITY
		"intelligence":
			intelligence += amount
			mana_regen += amount * MANA_REGEN_PER_INTELLIGENCE
	gear_changed.emit()


## Spends one free point (from levelling up) on an attribute.
func spend_attribute_point(attribute: String) -> bool:
	if attribute_points <= 0:
		return false
	attribute_points -= 1
	add_attribute(attribute, 1)
	return true


func level_up() -> void:
	level += 1
	max_exp *= 1.2
	add_attribute("strength", strength_per_level)
	add_attribute("dexterity", dexterity_per_level)
	add_attribute("intelligence", intelligence_per_level)
	if not is_enemy_type:
		attribute_points += ATTRIBUTE_POINTS_PER_LEVEL
		_update_skill_slots()
	leveled_up.emit(level)

