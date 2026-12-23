extends SceneTree
## Drives the stage-one sim and captures the moments that matter.
## xvfb-run godot --rendering-driver opengl3 --resolution 720x1280 --fixed-fps 60 \
##   --script tools/capture.gd -- --out=/downloads/zahma

var game: Node
var frame := 0
var out := "/downloads/zahma"
var shots := {18: "00-title", 60: "01-firing", 200: "02-through-gate", 330: "03-at-door",
	470: "04-after-gate-b", 640: "05-at-blot", 780: "06-end",
	820: "07-m2-start", 980: "08-m2-gate5", 1120: "09-m2-div", 1300: "10-m2-door", 1460: "11-m2-end"}
var done := {}

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(game)
		return false
	if frame == 25:
		game.state = "aim"
	if frame > 26:
		game.firing = game.ink_left > 0.0
	if shots.has(frame) and not done.has(frame):
		done[frame] = true
		var img := root.get_texture().get_image()
		var path: String = out.path_join(shots[frame] + ".png")
		print("SHOT ", path, " err=", img.save_png(path), " mass=", game.mass(),
			" ink=", game.ink_left, " hp=", game.monster_hp, " state=", game.state)
	if frame == 800:
		game.start_mission(1)
		game.state = "aim"
	if frame > 800 and frame < 1500:
		game.firing = game.ink_left > 0.0
	if frame > 1500:
		return true
	return false
