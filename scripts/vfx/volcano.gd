extends Node2D
class_name Volcano
## Volcano Eruption support: a little crater opens in the ground under an
## enemy a slam hit, glows, and spits BALLS molten fireballs, one after
## another, to random spots within RADIUS. Each lands with a small fire
## explosion that hits every opponent within BLAST_RADIUS for `damage`
## (fire). Then the crater cools and closes.

const BALLS := 3
const RADIUS := 50.0
const BLAST_RADIUS := 12.0
const OPEN_TIME := 0.15
const SPIT_TIMES := [0.2, 0.34, 0.48]
const CLOSE_START := 0.75
const LIFE := 1.15
## The crater is drawn this far below the enemy's centre, on the ground.
const GROUND_DROP := 9.0
const EXPLOSIONS := ["res://assets/vfx/explosion_a.json", "res://assets/vfx/explosion_b.json", "res://assets/vfx/explosion_c.json"]

const ROCK_DARK := Color8(46, 30, 26)
const ROCK := Color8(84, 56, 44)
const ROCK_LIGHT := Color8(120, 82, 60)
const LAVA_DARK := Color8(160, 34, 12)
const LAVA := Color8(242, 102, 26)
const LAVA_HOT := Color8(255, 214, 110)

var damage := 0.0
var target_groups: Array = []
var _time := 0.0
var _spat := 0
var _bumps: Array[Vector3] = []  # rocks round the rim: angle, distance, size


static func spawn(world: Node, at: Vector2, wielder: BaseCharacter, damage_: float) -> void:
	var volcano := Volcano.new()
	volcano.position = at + Vector2(0, GROUND_DROP)
	volcano.damage = damage_
	volcano.target_groups = wielder.get_target_groups()
	world.add_child(volcano)


func _ready() -> void:
	z_index = -1  # in the floor, under the characters
	for i in 9:
		_bumps.append(Vector3(TAU * i / 9.0 + randf_range(-0.2, 0.2), randf_range(0.95, 1.1), randf_range(1.2, 2.2)))


func _process(delta: float) -> void:
	_time += delta
	while _spat < BALLS and _time >= SPIT_TIMES[_spat]:
		_spat += 1
		_spit()
	if _time >= LIFE:
		queue_free()
		return
	queue_redraw()


func _spit() -> void:
	var ball := LavaGlob.new()
	var offset := Vector2.RIGHT.rotated(randf() * TAU) * RADIUS * sqrt(randf())  # anywhere in the circle
	ball.from = global_position - Vector2(0, GROUND_DROP)
	ball.to = ball.from + offset
	ball.damage = damage
	ball.target_groups = target_groups
	ball.position = ball.from
	get_parent().add_child(ball)


func _draw() -> void:
	var open := clampf(_time / OPEN_TIME, 0.0, 1.0)
	open = 1.0 - pow(1.0 - open, 3.0)
	var close := clampf((_time - CLOSE_START) / (LIFE - CLOSE_START), 0.0, 1.0)
	var size := Vector2(9.0, 3.6) * open * (1.0 - 0.5 * close)
	var alpha := 1.0 - close * close
	# The rim of broken rock.
	_ellipse(Vector2.ZERO, size + Vector2(2.5, 1.5), Color(ROCK_DARK, alpha))
	for bump in _bumps:
		var at := Vector2(cos(bump.x) * size.x, sin(bump.x) * size.y) * bump.y
		_ellipse(at + Vector2(0, -0.5), Vector2(bump.z, bump.z * 0.6) * open, Color(ROCK if sin(bump.x) > 0.0 else ROCK_LIGHT, alpha))
	# The lava inside: it flares as each fireball leaves, and cools to dark
	# red as the crater closes.
	var flare := 0.0
	for t in SPIT_TIMES:
		flare = maxf(flare, 1.0 - absf(_time - t) / 0.08)
	var glow := (0.8 + 0.2 * sin(_time * 30.0) + 0.6 * flare) * (1.0 - close)
	_ellipse(Vector2.ZERO, size, Color(LAVA_DARK, alpha))
	_ellipse(Vector2(0, 0.3), size * 0.75, Color(LAVA.lerp(LAVA_DARK, close), alpha))
	_ellipse(Vector2(0, 0.4), size * 0.4 * (0.8 + 0.4 * flare), Color(LAVA_HOT, alpha * clampf(glow, 0.0, 1.0)))
	# A warm glow on the ground round it.
	_ellipse(Vector2.ZERO, size * 2.2, Color(LAVA, 0.12 * glow * alpha))


func _ellipse(centre: Vector2, radius: Vector2, color: Color) -> void:
	if radius.x < 0.5 or radius.y < 0.3 or color.a <= 0.0:
		return
	var points := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		points.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)


## A blob of molten rock thrown out of a Volcano: arcs through the air
## (its shadow runs along the ground), trailing embers, and bursts into a
## small fire explosion where it lands.
class LavaGlob extends Node2D:
	const FLIGHT := 0.45
	const ARC := 26.0
	const TAIL_TIME := 0.16  # how much of its flight the tail covers
	const TAIL_STEPS := 16
	const SPARK_RATE := 0.025
	const TAIL_COLOURS := [Color(1.0, 0.98, 0.88), Color(1.0, 0.84, 0.4), Color(1.0, 0.55, 0.16),
		Color(0.9, 0.24, 0.08), Color(0.5, 0.07, 0.05)]
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var damage := 0.0
	var target_groups: Array = []
	var _time := 0.0
	var _landed := false
	var _spark_in := 0.0
	var _sparks: Array[Dictionary] = []

	func _process(delta: float) -> void:
		_time += delta
		var t := _time / FLIGHT
		if not _landed:
			position = from.lerp(to, minf(t, 1.0))  # on the ground: the world y-sorts it there
			if t >= 1.0:
				_land()
		# Sparks shed from the ball while it flies; they drift down and die.
		if not _landed:
			_spark_in -= delta
			while _spark_in <= 0.0:
				_spark_in += SPARK_RATE
				_sparks.append({"at": _point(t), "vel": Vector2(randf_range(-12, 12), randf_range(-14, 4)),
					"age": 0.0, "life": randf_range(0.2, 0.4)})
		for sp in _sparks:
			sp["age"] += delta
			sp["vel"].y += 60.0 * delta
			sp["at"] += sp["vel"] * delta
		_sparks = _sparks.filter(func(sp): return sp["age"] < sp["life"])
		# Gone once the end of the tail has caught up with where it landed.
		if _landed and (_time - TAIL_TIME) / FLIGHT >= 1.0 and _sparks.is_empty():
			queue_free()
			return
		queue_redraw()

	func _height(t: float) -> float:
		return ARC * 4.0 * t * (1.0 - t) + 6.0 * (1.0 - t)  # leaves the crater a little up

	## Where the ball is (in the air, in world space) at flight fraction t.
	func _point(t: float) -> Vector2:
		t = clampf(t, 0.0, 1.0)
		return from.lerp(to, t) - Vector2(0, _height(t))

	func _land() -> void:
		_landed = true
		position = to
		var world := get_parent()
		var fx := IceFx.burst(world, Volcano.EXPLOSIONS.pick_random(), position, 0.32)
		if fx != null:
			fx.z_index = 5
		for other in BaseCharacter.find_living(get_tree(), target_groups):
			if other.global_position.distance_to(position) <= Volcano.BLAST_RADIUS:
				other.take_damage(damage, SkillTags.Tag.FIRE, false)

	func _draw() -> void:
		var t := _time / FLIGHT
		var head := minf(t, 1.0)
		var tail := clampf((_time - TAIL_TIME) / FLIGHT, 0.0, 1.0)
		# How much of the tail is left: it shrinks into the landing spot.
		var left := (head - tail) / (TAIL_TIME / FLIGHT)
		if not _landed:
			var h := _height(head)
			draw_circle(Vector2(0, 1), 2.0 * (1.0 - h / (ARC * 1.6)), Color(0, 0, 0, 0.35))
		if head > tail:
			# The tail is the path itself, sampled smoothly; k = 0 at the ball.
			var pts := PackedVector2Array()
			for i in TAIL_STEPS + 1:
				pts.append(_point(lerpf(head, tail, float(i) / TAIL_STEPS)) - position)
			for layer in 3:
				for i in TAIL_STEPS:
					var k := (i + 0.5) / TAIL_STEPS
					var fade := (1.0 - k) * clampf(left * 1.5, 0.0, 1.0)
					var flicker := 0.85 + 0.15 * sin(_time * 70.0 + i * 1.3)
					match layer:
						0:  # wide soft glow
							draw_line(pts[i], pts[i + 1], Color(1.0, 0.35, 0.08, 0.22 * fade),
								lerpf(7.0, 2.0, k) * flicker)
						1:  # the coloured flame
							draw_line(pts[i], pts[i + 1], Color(_tail_colour(k), 0.95 * minf(1.0, fade * 1.6)),
								lerpf(3.8, 1.0, k) * flicker)
						2:  # white-hot core near the ball
							if k < 0.45:
								draw_line(pts[i], pts[i + 1], Color(TAIL_COLOURS[0], 1.0 - k / 0.45),
									lerpf(1.8, 0.6, k / 0.45))
		for sp in _sparks:
			var k: float = sp["age"] / sp["life"]
			var c := (TAIL_COLOURS[1] as Color).lerp(TAIL_COLOURS[3], k)
			draw_rect(Rect2((sp["at"] - position).round(), Vector2.ONE), Color(c, 1.0 - k * k))
		if _landed:
			return
		# The blob: glow, dark crust, molten middle, white-hot core.
		var at := _point(head) - position
		draw_circle(at, 5.0, Color(Volcano.LAVA, 0.2))
		draw_circle(at, 3.4, Color(Volcano.LAVA, 0.35))
		draw_circle(at, 2.6, Volcano.LAVA_DARK)
		draw_circle(at, 1.9, Volcano.LAVA)
		draw_circle(at + Vector2(-0.4, -0.5), 0.9, Volcano.LAVA_HOT)

	static func _tail_colour(k: float) -> Color:
		var f := k * (TAIL_COLOURS.size() - 1)
		var i := mini(int(f), TAIL_COLOURS.size() - 2)
		return (TAIL_COLOURS[i] as Color).lerp(TAIL_COLOURS[i + 1], f - i)
