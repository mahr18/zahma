extends Node2D
## زحمة - stage one.
## One lane, one mission: the crowd is ink, gates multiply it, the doorway only
## passes a thin crowd, and the blot at the top only breaks under a fat one.

# ---------------------------------------------------------------- mission ---
## Every mission is the same rule with different numbers: the crowd grows at
## the stamps, the door only passes a thin one, the blot needs a fat one.
var missions := [
	{"name": "المهمة الأولى", "ink": 20.0, "gap": 248.0, "blot": 120.0,
		"gates": [{"y": 880.0, "kind": "mul", "v": 3.0, "tilt": -0.05},
			{"y": 430.0, "kind": "mul", "v": 3.0, "tilt": 0.04}]},
	{"name": "المهمة الثانية", "ink": 24.0, "gap": 340.0, "blot": 150.0,
		"gates": [{"y": 930.0, "kind": "mul", "v": 5.0, "tilt": 0.04},
			{"y": 690.0, "kind": "div", "v": 2.0, "tilt": -0.04},
			{"y": 400.0, "kind": "mul", "v": 3.0, "tilt": -0.03}]},
]
var mission := 0
var ink_budget := 20.0
var door_gap := 250.0
var blot_mass := 120.0
var gate_used: Array[bool] = []
const DOOR_Y := 620.0
const MONSTER_Y := 205.0

# ------------------------------------------------------------------ crowd ---
const CX := 360.0
const LANE_W := 460.0
const DOT := 30.0            # ink drop diameter, columns overlap slightly
const SPACING := 22.0
const WIDTH_K := 32.0           # crowd width = WIDTH_K * sqrt(mass)
const BASE_SPEED := 210.0
const SPEED_FALLOFF := 300.0
const FIRE_RATE := 9.0          # units per second

# ------------------------------------------------------------------- look ---
const ART := "res://assets/"
var tex_bg: Texture2D = preload("res://assets/ch1_bg.png")
var tex_gate_x3: Texture2D = preload("res://assets/gate_x3.png")
var tex_gate_x5: Texture2D = preload("res://assets/gate_x5.png")
var tex_gate_div2: Texture2D = preload("res://assets/gate_div2.png")
var tex_gate_div4: Texture2D = preload("res://assets/gate_div4.png")
var tex_gate_x100: Texture2D = preload("res://assets/gate_x100.png")
var tex_monster: Texture2D = preload("res://assets/card_wax.png")
var tex_cannon: Texture2D = preload("res://assets/cannon.png")
var tex_drops: Array[Texture2D] = [preload("res://assets/drop_1.png"), preload("res://assets/drop_2.png"), preload("res://assets/drop_3.png"), preload("res://assets/drop_4.png"), preload("res://assets/drop_5.png")]
var tex_paper: Texture2D = preload("res://assets/paper_tile.png")
var tex_logo_frame: Texture2D = preload("res://assets/logo_frame.png")
var tex_logo_slab: Texture2D = preload("res://assets/logo_slab.png")
var ui_font: Font = preload("res://assets/ui_font.ttf")

# ink boxes measured from the alpha channel of each file
const LOGO_FRAME_BOX := Rect2(187, 105.5, 644, 363.5)
const LOGO_SLAB_BOX := Rect2(223, 48.5, 573, 289.5)

const PAPER := Color("F4EDE0")
const PAPER_SHADE := Color("E7DCC8")
const INK := Color("151515")
const ENEMY := Color("B3261E")
const ACCENT := Color("1F6FB2")

class Ink:
	var p: Vector2
	var id: int = 0         # fixed identity: its column follows from this
	var gates: int = 0      # one bit per gate already stamped
	var dead := false
	func _init(pos: Vector2, g: int = 0) -> void:
		p = pos
		gates = g


var units: Array[Ink] = []
var spilling: Array = []        # {p: Vector2, v: Vector2, life: float}
var ink_left := ink_budget
var firing := false
var fire_acc := 0.0
var monster_hp := blot_mass
var state := "title"            # title | aim | run | win | lose
var shake := 0.0
var t := 0.0
var message := ""
var spare := 0
var _col_next := 0
var best_margin := 0.0
var _grain: Array = []


func _ready() -> void:
	randomize()
	_seed_grain()
	start_mission(0)
	state = "title"


func _fit_to_window() -> void:
	## The design is 720x1280. In a wider or taller window the lane stays the
	## same size and sits in the middle instead of hugging a corner.
	var vp := get_viewport_rect().size
	var want := Vector2((vp.x - 720.0) * 0.5, (vp.y - 1280.0) * 0.5)
	if not position.is_equal_approx(want):
		position = want
		queue_redraw()


func _seed_grain() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 20260101
	for i in 220:
		_grain.append([r.randf() * 720.0, r.randf() * 1280.0, r.randf_range(0.6, 1.6)])


func mass() -> int:
	return units.size()


func _bury_dead() -> void:
	var alive: Array[Ink] = []
	for u in units:
		if not u.dead:
			alive.append(u)
	units = alive


func crowd_width() -> float:
	return clampf(WIDTH_K * sqrt(maxf(float(mass()), 1.0)), 40.0, LANE_W)


func speed() -> float:
	return BASE_SPEED / (1.0 + crowd_width() / SPEED_FALLOFF)


# ------------------------------------------------------------------ input ---
func _unhandled_input(event: InputEvent) -> void:
	var down := false
	if event is InputEventScreenTouch:
		down = event.pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		down = event.pressed
	if state == "title":
		if down:
			state = "aim"
			firing = false
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		_restart()
		return
	firing = down

func start_mission(i: int) -> void:
	mission = clampi(i, 0, missions.size() - 1)
	var m: Dictionary = missions[mission]
	ink_budget = m["ink"]
	door_gap = m["gap"]
	blot_mass = m["blot"]
	gate_used = []
	for g in m["gates"]:
		gate_used.append(false)
	_restart()


func _restart() -> void:
	units.clear()
	spilling.clear()
	ink_left = ink_budget
	firing = false
	fire_acc = 0.0
	monster_hp = blot_mass
	state = "aim"
	message = ""


# ------------------------------------------------------------------- loop ---
func _process(delta: float) -> void:
	t += delta
	_fit_to_window()
	if state == "win" or state == "lose":
		if firing:
			if state == "win" and mission + 1 < missions.size():
				start_mission(mission + 1)
			else:
				_restart()
			firing = false
		_step_spills(delta)
		queue_redraw()
		return

	if state == "aim" and firing and ink_left > 0.0:
		state = "run"

	if firing and ink_left > 0.0:
		fire_acc += delta * FIRE_RATE
		while fire_acc >= 1.0 and ink_left > 0.0:
			fire_acc -= 1.0
			ink_left -= 1.0
			_spawn_one()

	_advance(delta)
	_apply_gates()
	_bury_dead()
	_apply_door()
	_grind_monster(delta)
	_step_spills(delta)
	_check_end()
	queue_redraw()


func _spawn_one() -> void:
	var cols := maxi(1, int(crowd_width() / SPACING))
	var u := Ink.new(Vector2(CX, 1180.0))
	u.id = _col_next
	_col_next += 1
	units.append(u)


func _advance(delta: float) -> void:
	var v := speed()
	var cols := maxi(1, int(crowd_width() / SPACING))
	for u in units:
		u.p.y -= v * delta
		# a wider crowd is a wider crowd: columns pack into one ink mass
		var col := u.id % cols
		u.p.x = CX + (float(col) - float(cols - 1) * 0.5) * SPACING


func _apply_gates() -> void:
	# every drop that touches a stamp is stamped once, on the spot
	var gs: Array = missions[mission]["gates"]
	for i in gs.size():
		var g: Dictionary = gs[i]
		_pass_gate(g["y"], g["v"], g["kind"], i)


func _pass_gate(at_y: float, val: float, kind: String, bit: int) -> void:
	var mask := 1 << bit
	if gate_used.size() > bit:
		gate_used[bit] = true
	var crossed: Array[Ink] = []
	for u in units:
		if (u.gates & mask) != 0 or u.p.y >= at_y:
			continue
		u.gates |= mask
		crossed.append(u)
	if crossed.is_empty():
		return
	if kind == "mul":
		var born: Array[Ink] = []
		for u in crossed:
			for k in int(val) - 1:
				var extra := Ink.new(u.p + Vector2(randf_range(-8, 8), randf_range(-10, 10)), u.gates)
				extra.id = _col_next
				_col_next += 1
				born.append(extra)
		for b in born:
			units.append(b)
	else:
		# a dividing gate eats its share: every other drop, so the crowd thins
		# evenly instead of losing a block from one side
		# one drop in `val` survives, decided by identity so the thinning is even
		# however the crowd arrives at the gate
		var keep := int(val)
		for u in crossed:
			if u.id % keep != 0:
				u.dead = true


func _front() -> float:
	var f := 9999.0
	for u in units:
		f = minf(f, u.p.y)
	return f


func _apply_door() -> void:
	# the narrow door: anything wider than the gap is squeezed off the edge
	var keep: Array[Ink] = []
	for u in units:
		if u.p.y < DOOR_Y and absf(u.p.x - CX) > door_gap * 0.5:
			_spill(u.p)
		else:
			keep.append(u)
	units = keep


func _spill(u: Vector2) -> void:
	var dir := signf(u.x - CX)
	spilling.append({"p": u, "v": Vector2(dir * 220.0, 40.0), "life": 0.9})


func _step_spills(delta: float) -> void:
	var alive: Array = []
	for s in spilling:
		s.life -= delta
		if s.life > 0.0:
			s.p += s.v * delta
			s.v *= 0.94
			alive.append(s)
	spilling = alive


func _grind_monster(delta: float) -> void:
	if monster_hp <= 0.0:
		return
	var r := _monster_radius()
	var keep: Array[Ink] = []
	for u in units:
		if u.p.y < MONSTER_Y + r:
			monster_hp -= 1.0
			shake = 0.16
		else:
			keep.append(u)
	units = keep
	shake = maxf(0.0, shake - delta)


func _monster_size() -> float:
	## The card is printed art, so it keeps its proportions and only shrinks a
	## little as the wax is ground down.
	var frac: float = clampf(monster_hp / blot_mass, 0.0, 1.0)
	return lerpf(215.0, 280.0, frac)


func _monster_radius() -> float:
	return _monster_size() * 0.42


func _check_end() -> void:
	if monster_hp <= 0.0 and state != "win":
		state = "win"
		spare = mass()
	elif mass() == 0 and ink_left <= 0.0 and spilling.is_empty() and monster_hp > 0.0:
		state = "lose"


# ------------------------------------------------------------------- draw ---
func _draw() -> void:
	_draw_paper()
	if state == "title":
		_draw_title()
		return
	_draw_lane()
	_draw_door()
	_draw_monster()
	_draw_crowd()
	_draw_spills()
	# stamps are pressed on top of the ink, the way a rubber stamp would be
	var gs: Array = missions[mission]["gates"]
	for i in gs.size():
		var g: Dictionary = gs[i]
		var used: bool = gate_used.size() > i and gate_used[i]
		_draw_gate(g["y"], g["v"], g["kind"], used, g["tilt"])
	_draw_cannon()
	_draw_header()
	_draw_numbers()


func _draw_title() -> void:
	## Start screen: the framed logo at the top, one line of instruction, and
	## nothing else. The lane is not shown until he taps.
	var src := LOGO_FRAME_BOX
	var w := 520.0
	var h := w * src.size.y / src.size.x
	draw_texture_rect_region(tex_logo_frame, Rect2(CX - w * 0.5, 300.0, w, h), src)
	var font := ui_font
	var line := "اضغط للعب"
	var lw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2(CX - lw * 0.5, 720.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, INK)
	var hint := "اضغط مطوّلاً لتطلق الحشد"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(CX - hw * 0.5, 768.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color(0, 0, 0, 0.55))
	# his ink bottle anchors the bottom, so the screen is composed rather than top-heavy
	_draw_cannon()
	var rule := Rect2(CX - 56.0, 652.0, 112.0, 3.0)
	draw_rect(rule, Color(ENEMY.r, ENEMY.g, ENEMY.b, 0.75), true)


func _draw_header() -> void:
	## The compact logo, top left, where the header has no room for the frame.
	var src := LOGO_SLAB_BOX
	var w := 120.0
	var h := w * src.size.y / src.size.x
	# inside the quiet column and above the blot card, never over the shelf
	draw_texture_rect_region(tex_logo_slab, Rect2(128.0, 6.0, w, h), src)


func _draw_end_panel() -> void:
	var font := ui_font
	draw_rect(Rect2(-position, get_viewport_rect().size), Color(0.95, 0.93, 0.89, 0.66), true)
	var panel := Rect2(96, 520, 528, 210)
	draw_rect(Rect2(panel.position + Vector2(8, 10), panel.size), Color(0, 0, 0, 0.10), true)
	draw_texture_rect(tex_paper, panel, true, Color(1, 1, 1, 1))
	_stamp_frame(panel, ENEMY, 4.0)
	var title := "انكسرت البقعة" if state == "win" else "صمدت البقعة"
	var sub := ("الفائض " + str(spare)) if state == "win" else ("ينقصها " + str(int(ceil(monster_hp))))
	var t1 := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var t2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2(360 - t1 * 0.5, 596), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, INK)
	draw_string(font, Vector2(360 - t2 * 0.5, 648), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, ENEMY)
	var hint := "اضغط لإعادة المحاولة"
	var t3 := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(360 - t3 * 0.5, 698), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
		Color(0, 0, 0, 0.55))


func _draw_paper() -> void:
	# 1080x2400 art, cover-fitted to 720x1280: scaled by width, cropped top and
	# bottom evenly, so nothing is stretched and the quiet column stays centred
	# beyond the design column the seamless paper carries on, so a wide window
	# shows more paper instead of a stretched print shop
	draw_texture_rect(tex_paper, Rect2(-position, get_viewport_rect().size), true)
	var k := 720.0 / tex_bg.get_width()
	var h := tex_bg.get_height() * k
	var y := (1280.0 - h) * 0.5
	draw_texture_rect(tex_bg, Rect2(0, y, 720, h), false)


func _draw_lane() -> void:
	for side in [-1.0, 1.0]:
		var x: float = CX + side * LANE_W * 0.5
		var pts := PackedVector2Array()
		var y := 1210.0
		var i := 0
		while y > 40.0:
			pts.append(Vector2(x + sin(float(i) * 0.7) * 1.6, y))
			y -= 26.0
			i += 1
		draw_polyline(pts, Color(INK.r, INK.g, INK.b, 0.10), 3.0)


func _draw_gate(y: float, val: float, kind: String, used: bool, tilt: float) -> void:
	var tex: Texture2D = tex_gate_x3
	if kind == "div":
		tex = tex_gate_div2 if is_equal_approx(val, 2.0) else tex_gate_div4
	elif is_equal_approx(val, 5.0):
		tex = tex_gate_x5
	elif is_equal_approx(val, 100.0):
		tex = tex_gate_x100
	# his stamps share one ink box: x 7.5..92.5 %, y 30..70 % of the 512 file.
	# Place by the ink box, never by the file edge.
	var ink_w := 300.0
	var side := tex.get_width() * (ink_w / (tex.get_width() * 0.85))
	var ink_top := side * 0.30
	var ink_h := side * 0.40
	var pos := Vector2(CX - side * 0.5, y - ink_top - ink_h * 0.5)
	var mod := Color(1, 1, 1, 1.0) if not used else Color(1, 1, 1, 0.45)
	draw_set_transform(Vector2(CX, y), tilt, Vector2.ONE)
	var local := Rect2(-side * 0.5, -ink_top - ink_h * 0.5, side, side)
	draw_texture_rect(tex, local, false, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_door() -> void:
	var half := door_gap * 0.5
	var h := 42.0
	var left := Rect2(CX - LANE_W * 0.5, DOOR_Y - h * 0.5, LANE_W * 0.5 - half - 7.0, h)
	var right := Rect2(CX + half + 7.0, DOOR_Y - h * 0.5, LANE_W * 0.5 - half - 7.0, h)
	_stacked_wall(left, 1.0)
	_stacked_wall(right, -1.0)
	# the two jambs: the wall is thick, the opening is not
	var jw := 14.0
	_ink_slab(Rect2(CX - half - jw, DOOR_Y - h * 0.5 - 12.0, jw, h + 24.0))
	_ink_slab(Rect2(CX + half, DOOR_Y - h * 0.5 - 12.0, jw, h + 24.0))
	# ink bleeding off the gap edge, so the wall is drawn rather than filled
	var bleed := RandomNumberGenerator.new()
	bleed.seed = 12
	for side in [-1.0, 1.0]:
		var edge: float = CX + side * half
		for i in 6:
			var by := DOOR_Y - h * 0.5 + 3.0 + float(i) * (h - 6.0) / 5.0
			var reach := bleed.randf_range(3.0, 11.0)
			var tri := PackedVector2Array([
				Vector2(edge, by), Vector2(edge + side * reach, by + bleed.randf_range(2.0, 5.0)),
				Vector2(edge, by + bleed.randf_range(4.0, 7.0))])
			draw_colored_polygon(tri, INK)
	# the walls are built of stacked sheets, not poured: two seams of paper
	for side in [-1.0, 1.0]:
		var wx: float = CX + side * (half + 26.0)
		var ww: float = LANE_W * 0.5 - half - 33.0
		var seam := Color(PAPER.r, PAPER.g, PAPER.b, 0.22)
		draw_line(Vector2(wx - ww * 0.5, DOOR_Y - 7.0), Vector2(wx + ww * 0.5, DOOR_Y - 7.0), seam, 2.0)
		draw_line(Vector2(wx - ww * 0.5, DOOR_Y + 8.0), Vector2(wx + ww * 0.5, DOOR_Y + 8.0), seam, 2.0)
	# the pass limit, stamped on a paper label on each wall, so the pair reads even
	var font := ui_font
	# the pass limit is the mass whose crowd width just fits the gap
	var pass_mass := int(pow(door_gap / WIDTH_K, 2.0))
	var dl := str(pass_mass)
	var dw := font.get_string_size(dl, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	for side in [-1.0, 1.0]:
		var cx: float = CX + side * (half + 42.0)
		draw_set_transform(Vector2(cx, DOOR_Y), -0.04 * side, Vector2.ONE)
		draw_texture_rect(tex_paper, Rect2(-27.0, -19.0, 54.0, 38.0), true)
		draw_polyline(PackedVector2Array([Vector2(-26, -18), Vector2(26, -18), Vector2(26, 18), Vector2(-26, 18), Vector2(-26, -18)]),
			Color(ENEMY.r, ENEMY.g, ENEMY.b, 0.9), 2.5, true)
		draw_string(font, Vector2(-dw * 0.5, 9), dl, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _stamp_frame(r: Rect2, col: Color, w: float) -> void:
	## A border that looks pressed, not drawn: each edge wobbles a little.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x * 31.0 + r.position.y * 17.0 + r.size.x)
	var jitter := 1.6
	var corners := PackedVector2Array([
		r.position + Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter)),
		Vector2(r.end.x, r.position.y) + Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter)),
		r.end + Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter)),
		Vector2(r.position.x, r.end.y) + Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))])
	draw_polyline(corners + PackedVector2Array([corners[0]]), col, w, true)


func _stacked_wall(r: Rect2, dir: float) -> void:
	## A wall built of stacked sheets rather than one poured block: five bands
	## of ink with paper showing between them, each band a little out of line.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x) + 5
	var bands := 3
	var bh: float = r.size.y / float(bands)
	for i in bands:
		var jx := rng.randf_range(-2.5, 2.5)
		var band := Rect2(r.position.x + jx, r.position.y + float(i) * bh,
			r.size.x - absf(jx), bh - 3.0)
		_ink_slab(band)
	# the ends nearest the gap are torn, the way a stack of sheets frays
	for i in 6:
		var by := r.position.y + 2.0 + float(i) * (r.size.y - 4.0) / 5.0
		var reach := rng.randf_range(2.0, 7.0)
		var edge: float = r.position.x + (0.0 if dir > 0.0 else r.size.x)
		var tri := PackedVector2Array([
			Vector2(edge, by), Vector2(edge - dir * reach, by + rng.randf_range(1.5, 4.0)),
			Vector2(edge, by + rng.randf_range(3.0, 6.0))])
		draw_colored_polygon(tri, INK)


func _ink_slab(r: Rect2) -> void:
	## A printed ink bar: straight enough to read as a wall, rough enough to
	## belong on paper.
	var pts := PackedVector2Array()
	var steps := 14
	for i in steps + 1:
		var t := float(i) / float(steps)
		pts.append(Vector2(r.position.x + r.size.x * t, r.position.y + randf_range(-1.2, 1.2)))
	for i in steps + 1:
		var t := float(i) / float(steps)
		pts.append(Vector2(r.position.x + r.size.x * (1.0 - t), r.position.y + r.size.y + randf_range(-1.2, 1.2)))
	draw_colored_polygon(pts, INK)


func _draw_monster() -> void:
	var size := _monster_size()
	var c := Vector2(CX, MONSTER_Y + randf_range(-1, 1) * shake * 18.0)
	var rect := Rect2(c.x - size * 0.5, c.y - size * 0.5, size, size)
	draw_texture_rect(tex_monster, rect, false)


func _draw_crowd() -> void:
	for u in units:
		var tex: Texture2D = tex_drops[u.id % tex_drops.size()]
		var s := DOT * 1.08
		var ang := float(u.id % 360) * 0.01745
		draw_set_transform(u.p, ang, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-s * 0.5, -s * 0.5, s, s), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_spills() -> void:
	for s in spilling:
		var a: float = clampf(s.life, 0.0, 1.0)
		draw_circle(s.p, DOT * 0.5, Color(INK.r, INK.g, INK.b, a * 0.55))


func _draw_cannon() -> void:
	## His ink bottle, firing. Anchored bottom centre and placed by its ink box.
	var src := Rect2(0, 0, tex_cannon.get_width(), tex_cannon.get_height())
	var w := 170.0
	var h := w * src.size.y / src.size.x
	var base := 1244.0
	draw_texture_rect_region(tex_cannon, Rect2(CX - w * 0.5, base - h, w, h), src)

func _draw_numbers() -> void:
	var font := ui_font
	# mass, in the world, above the crowd
	var top := 1300.0
	for u in units:
		top = minf(top, u.p.y)
	# crowd mass: a fixed tag in the top corner, so it never collides with a gate
	# the crowd's number, stamped straight onto the paper: ink numeral inside a
	# rough ring, tilted a couple of degrees like a hand stamp
	var tag_label := str(mass())
	var tag_w := font.get_string_size(tag_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_set_transform(Vector2(534.0, 66.0), -0.05, Vector2.ONE)
	var ring := PackedVector2Array()
	var rr := RandomNumberGenerator.new()
	rr.seed = 31
	for i in 29:
		var a := TAU * float(i) / 28.0
		var r := 40.0 + rr.randf_range(-1.6, 1.6)
		ring.append(Vector2(cos(a) * r, sin(a) * r * 0.94))
	draw_polyline(ring, Color(ENEMY.r, ENEMY.g, ENEMY.b, 0.92), 3.5, true)
	draw_string(font, Vector2(-tag_w * 0.5, 15), tag_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 40,
		Color(INK.r, INK.g, INK.b, 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# monster mass, inside the blot
	if monster_hp > 0.0:
		var label := str(int(ceil(monster_hp)))
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(font, Vector2(CX - tw * 0.5, MONSTER_Y + 14), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.92))
	# ink left, at the cannon
	var dsz := 32.0
	draw_texture_rect(tex_drops[1], Rect2(CX + 84, 1188, dsz, dsz), false)
	draw_string(font, Vector2(CX + 124, 1204), str(int(ink_left)), HORIZONTAL_ALIGNMENT_LEFT,
		-1, 38, INK)
	draw_string(font, Vector2(CX + 124, 1238), "حبر", HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
		Color(0, 0, 0, 0.8))
	if state == "win" or state == "lose":
		_draw_end_panel()
