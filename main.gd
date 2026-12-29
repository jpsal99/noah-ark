extends Node3D
# 노아의 방주: 말씀(창세기 6장)을 읽고 그대로 방주를 짓는 블록 게임.

const Kit = preload("res://kit.gd")

const U := 1.5                      # 블록 한 칸 = 10규빗
const ISLAND := 50.0
const SITE := Vector3(10, 0, -14)   # 방주를 짓는 자리
const SPEED := 7.5
const NEED_WOOD := 6
const TREE_NAMES := ["고페르 나무", "참나무", "야자나무", "자작나무"]
const PIT_NAMES := ["진흙", "역청", "꿀"]
const PIT_COLORS := [Color("8b5a2b"), Color("1b1b1f"), Color("e8a917")]
const ANIMAL_NAMES := ["코끼리", "기린", "사자", "양", "얼룩말"]
const DOORS := ["옆", "앞", "지붕"]
const WINDOWS := ["없음", "위쪽", "아래쪽"]
const SKY := Color("9bd4f5")
const SKY_DARK := Color("4a5560")

enum St { TITLE, WOOD, TO_SITE, DESIGN, BUILD, PITCH_GET, PITCH_APPLY, ANIMALS, ENTER, FLOOD, END }

var st: int = St.TITLE
var t := 0.0
var rng := RandomNumberGenerator.new()
var mistakes := 0
var wood := 0
var boarded := 0
var carry := -1
var design_fails := 0

# 설계 값 (길이·너비·높이는 10규빗 단위)
var d_len := 10
var d_wid := 3
var d_hei := 1
var d_decks := 1
var d_door := 1
var d_win := 0

var env: Environment
var sun: DirectionalLight3D
var cam: Camera3D
var cam_target := Vector3.ZERO
var cam_off := Vector3(0, 19, 16)
var water: MeshInstance3D
var rain: CPUParticles3D
var rainbow: Node3D
var marker: Node3D
var player: Node3D
var model: Node3D
var arm: Node3D
var bucket: MeshInstance3D
var trees: Array = []
var pits: Array = []
var animals: Array = []
var followers: Array = []
var obstacles: Array = []
var ark: Node3D
var ark_mm: MultiMesh
var ark_detail: Node3D
var ark_n := 0
var ark_shown := 0
var ark_solid := false
var has_target := false
var target_pos := Vector3.ZERO

# 입력
var joy := Vector2.ZERO
var joy_id := -1
var joy_origin := Vector2.ZERO
var act_id := -1
var action_down := false
var hold_t := 0.0
var act_label := ""
var act_fn: Callable = Callable()

# 화면
var ui: Control
var mission_label: Label
var hint_label: Label
var toast: PanelContainer
var toast_label: Label
var toast_t := 0.0
var joy_base: Panel
var joy_knob: Panel
var act_panel: Panel
var act_text: Label
var arrow: Polygon2D
var hud: Array = []
var title_ov: Control
var script_ov: Control
var design_ov: Control
var paint_ov: Control
var end_ov: Control
var design_vals := {}
var design_feedback: Label
var paint_feedback: Label
var end_box: VBoxContainer
var debug := false


func _ready() -> void:
	rng.seed = 20240614
	if OS.has_feature("web"):
		debug = bool(JavaScriptBridge.eval("location.search.indexOf('debug') >= 0"))
	else:
		debug = OS.get_cmdline_user_args().has("debug")
	_build_env()
	_build_world()
	_build_player()
	_build_ui()
	_set_stage(St.TITLE)


# ---------------------------------------------------------------- 세계

func _build_env() -> void:
	var we = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.5
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.85
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 600
	add_child(cam)
	cam.current = true


func _build_world() -> void:
	Kit.box(self, Vector3(ISLAND * 2, 2, ISLAND * 2), Vector3(0, -1, 0), Color("7cc46a"))
	Kit.box(self, Vector3(ISLAND * 2 + 8, 1.7, ISLAND * 2 + 8), Vector3(0, -1.05, 0), Color("e6d59a"))
	water = Kit.box(self, Vector3(700, 1, 700), Vector3(0, -0.9, 0), Color(0.2, 0.52, 0.85, 0.92))
	Kit.box(self, Vector3(50, 0.1, 13), SITE + Vector3(0, 0.02, 0), Color("d9c48f"))

	# 숲: 네 가지 나무를 섞어 심는다
	var kinds = []
	for i in range(8):
		kinds.append(0)
	for i in range(5):
		kinds.append(1)
	for i in range(4):
		kinds.append(2)
	for i in range(5):
		kinds.append(3)
	var placed = []
	for k in kinds:
		var pos = Vector3.ZERO
		for attempt in range(60):
			pos = Vector3(rng.randf_range(-46, -16), 0, rng.randf_range(-40, 24))
			var ok = true
			for q in placed:
				if q.distance_to(pos) < 6.0:
					ok = false
					break
			if ok:
				break
		placed.append(pos)
		var n = Kit.tree(k)
		n.position = pos
		n.rotation.y = rng.randf_range(0, TAU)
		var sc = rng.randf_range(0.9, 1.15)
		n.scale = Vector3(sc, sc, sc)
		add_child(n)
		var obs = {"c": Vector2(pos.x, pos.z), "r": 0.8}
		obstacles.append(obs)
		trees.append({"n": n, "kind": k, "pos": pos, "hp": 3, "alive": true, "warned": false, "obs": obs})

	# 칠할 재료 세 가지
	var order = [0, 1, 2]
	for i in range(2, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var spots = [Vector3(-10, 0, 26), Vector3(3, 0, 30), Vector3(16, 0, 26)]
	for i in range(3):
		var kind = order[i]
		var n = Node3D.new()
		n.position = spots[i]
		add_child(n)
		Kit.box(n, Vector3(3.4, 0.6, 3.4), Vector3(0, 0.3, 0), Color("9a9a9a"))
		Kit.box(n, Vector3(2.6, 0.62, 2.6), Vector3(0, 0.32, 0), PIT_COLORS[kind])
		obstacles.append({"c": Vector2(spots[i].x, spots[i].z), "r": 2.0})
		pits.append({"n": n, "kind": kind, "pos": spots[i]})

	# 동물: 종류마다 수컷과 암컷 한 마리씩
	for k in range(5):
		for male in [true, false]:
			var n = Kit.animal(k, male)
			var pos = _meadow_point()
			n.position = pos
			n.rotation.y = rng.randf_range(0, TAU)
			add_child(n)
			animals.append({"n": n, "kind": k, "state": 0, "target": pos, "timer": rng.randf_range(0, 3)})

	# 꾸미기: 꽃, 구름
	var flower_colors = [Color("ffd84a"), Color("ff7a9a"), Color("ffffff"), Color("b58cff")]
	for i in range(70):
		var p = Vector3(rng.randf_range(-48, 48), 0.12, rng.randf_range(-48, 48))
		if abs(p.x - SITE.x) < 27 and abs(p.z - SITE.z) < 8:
			continue
		Kit.box(self, Vector3(0.3, 0.25, 0.3), p, flower_colors[i % 4])
	for i in range(9):
		var p = Vector3(rng.randf_range(-70, 70), rng.randf_range(24, 32), rng.randf_range(-90, 10))
		Kit.box(self, Vector3(rng.randf_range(8, 16), 2, rng.randf_range(5, 9)), p, Color(1, 1, 1, 0.9))

	# 가야 할 곳 표시
	marker = Node3D.new()
	add_child(marker)
	var gem = Kit.box(marker, Vector3(0.9, 0.9, 0.9), Vector3(0, 5.5, 0), Color("ffd21f"))
	gem.rotation_degrees = Vector3(45, 0, 45)
	gem.material_override = Kit.mat(Color("ffd21f"), true)
	var beam = Kit.box(marker, Vector3(0.25, 40, 0.25), Vector3(0, 25, 0), Color(1, 0.85, 0.2, 0.35))
	beam.material_override = Kit.mat(Color(1, 0.85, 0.2, 0.35), true)
	marker.visible = false

	# 비
	rain = CPUParticles3D.new()
	rain.amount = 500
	rain.lifetime = 1.3
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(55, 1, 45)
	rain.direction = Vector3(0, -1, 0)
	rain.spread = 3.0
	rain.initial_velocity_min = 34.0
	rain.initial_velocity_max = 40.0
	rain.gravity = Vector3(0, -20, 0)
	var drop = BoxMesh.new()
	drop.size = Vector3(0.08, 1.0, 0.08)
	rain.mesh = drop
	rain.material_override = Kit.mat(Color(0.8, 0.9, 1.0, 0.8), true)
	rain.emitting = false
	add_child(rain)

	# 무지개
	rainbow = Node3D.new()
	var bands = [Color("e5484d"), Color("f5913a"), Color("ffd21f"), Color("3fb950"), Color("2f6fed"), Color("3b3fb5"), Color("8b4fd9")]
	for i in range(bands.size()):
		var tm = TorusMesh.new()
		tm.outer_radius = 46.0 - i * 1.4
		tm.inner_radius = 46.0 - i * 1.4 - 1.4
		tm.rings = 48
		tm.ring_segments = 6
		var mi = MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = Kit.mat(bands[i], true)
		mi.rotation_degrees = Vector3(90, 0, 0)
		rainbow.add_child(mi)
	rainbow.visible = false
	add_child(rainbow)


func _meadow_point() -> Vector3:
	for attempt in range(30):
		var p = Vector3(rng.randf_range(-8, 44), 0, rng.randf_range(2, 44))
		var ok = true
		for o in obstacles:
			if o.r > 1.5 and o.c.distance_to(Vector2(p.x, p.z)) < 5.0:
				ok = false
		if ok:
			return p
	return Vector3(20, 0, 12)


func _build_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0, 0, 2)
	add_child(player)
	var parts = Kit.noah()
	model = parts.root
	arm = parts.arm
	bucket = parts.bucket
	player.add_child(model)
	model.scale = Vector3(1.45, 1.45, 1.45)
	cam_target = player.position


# ---------------------------------------------------------------- 방주

func _ark_half() -> Vector2:
	return Vector2(d_len * U / 2.0, d_wid * U / 2.0)


func _ramp_pos() -> Vector3:
	return SITE + Vector3(0, 0, d_wid * U / 2.0 + 3.6)


func _rebuild_ark(full: bool) -> void:
	if ark != null:
		ark.queue_free()
	ark = Node3D.new()
	ark.position = SITE
	add_child(ark)
	var L = d_len
	var W = d_wid
	var H = d_hei
	var xf: Array = []
	var cols: Array = []
	var base = Color("b98a52")
	for y in range(H):
		for x in range(L):
			for z in range(W):
				if y == 0 or x == 0 or x == L - 1 or z == 0 or z == W - 1:
					var p = Vector3((x - L / 2.0 + 0.5) * U, (y + 0.5) * U, (z - W / 2.0 + 0.5) * U)
					xf.append(Transform3D(Basis(), p))
					var v = float((x * 7 + y * 13 + z * 5) % 5) * 0.035
					cols.append(base.darkened(v))
	var roof_basis = Basis().scaled(Vector3(1.04, 0.3, 1.04))
	for x in range(L):
		for z in range(W):
			var p = Vector3((x - L / 2.0 + 0.5) * U, H * U + 0.22, (z - W / 2.0 + 0.5) * U)
			xf.append(Transform3D(roof_basis, p))
			cols.append(Color("8c6239").darkened(float((x + z) % 2) * 0.06))
	ark_n = xf.size()
	var bm = BoxMesh.new()
	bm.size = Vector3(U, U, U)
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	bm.material = m
	ark_mm = MultiMesh.new()
	ark_mm.transform_format = MultiMesh.TRANSFORM_3D
	ark_mm.use_colors = true
	ark_mm.mesh = bm
	ark_mm.instance_count = ark_n
	for i in range(ark_n):
		ark_mm.set_instance_transform(i, xf[i])
		ark_mm.set_instance_color(i, cols[i])
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = ark_mm
	ark.add_child(mmi)
	ark_shown = ark_n if full else 0
	ark_mm.visible_instance_count = ark_shown

	ark_detail = Node3D.new()
	ark.add_child(ark_detail)
	var lx = L * U
	var wz = W * U
	var hy = H * U
	for i in range(1, d_decks):
		Kit.box(ark_detail, Vector3(lx + 0.14, 0.16, wz + 0.14), Vector3(0, hy * i / float(d_decks), 0), Color("5d3f22"))
	var dh = min(2.6, hy * 0.8)
	var dark = Color("3b2616")
	match d_door:
		0:
			Kit.box(ark_detail, Vector3(2.2, dh, 0.2), Vector3(0, dh / 2.0, wz / 2.0 + 0.06), dark)
			var ramp = Kit.box(ark_detail, Vector3(2.4, 0.2, 3.8), Vector3(0, 0.3, wz / 2.0 + 1.8), Color("8c6239"))
			ramp.rotation_degrees = Vector3(9, 0, 0)
		1:
			Kit.box(ark_detail, Vector3(0.2, dh, 2.2), Vector3(lx / 2.0 + 0.06, dh / 2.0, 0), dark)
		2:
			Kit.box(ark_detail, Vector3(2.2, 0.2, 2.2), Vector3(0, hy + 0.5, 0), dark)
	if d_win > 0:
		var wy = hy - 0.55 if d_win == 1 else 0.6
		var count = max(2, int(L / 3))
		for i in range(count):
			var x = (i + 0.5) / float(count) * lx - lx / 2.0
			if d_door == 0 and d_win == 2 and abs(x) < 1.8:
				continue
			Kit.box(ark_detail, Vector3(1.0, 0.45, 0.12), Vector3(x, wy, wz / 2.0 + 0.05), Color("cfeeff"))
	ark_detail.visible = full


func _tint_ark() -> void:
	for i in range(ark_n):
		ark_mm.set_instance_color(i, ark_mm.get_instance_color(i).darkened(0.42))


# ---------------------------------------------------------------- 진행

func _set_stage(s: int) -> void:
	st = s
	has_target = false
	var hint = ""
	match s:
		St.WOOD:
			hint = "어떤 나무일까요? '말씀'에 답이 있어요."
			_target(Vector3(-30, 0, -8))
		St.TO_SITE:
			hint = "노란 표시가 있는 모래밭으로 가세요."
			_target(SITE + Vector3(0, 0, 9))
		St.DESIGN:
			hint = "크기와 모양을 말씀대로 맞추세요."
		St.BUILD:
			hint = "방주 앞에서 '짓기'를 계속 누르세요."
		St.PITCH_GET:
			hint = "남쪽에 세 가지 재료가 있어요. 무엇을 칠할까요?"
			_target(Vector3(3, 0, 24))
		St.PITCH_APPLY:
			hint = "방주 문 앞으로 가져가서 칠하세요."
			_target(_ramp_pos())
		St.ANIMALS:
			hint = "어떻게 태워야 할까요? '말씀'을 읽어 보세요."
		St.ENTER:
			hint = "방주 문 앞으로 가세요."
			_target(_ramp_pos())
	hint_label.text = hint
	hint_label.visible = hint != ""
	title_ov.visible = s == St.TITLE
	end_ov.visible = s == St.END
	_refresh_mission()


func _refresh_mission() -> void:
	var m = ""
	match st:
		St.WOOD:
			m = "미션 1  방주를 지을 나무를 베어 오세요 (%d/%d)" % [wood, NEED_WOOD]
		St.TO_SITE, St.DESIGN:
			m = "미션 2  방주를 설계하세요"
		St.BUILD:
			m = "미션 3  방주를 지으세요 (%d%%)" % int(100.0 * ark_shown / max(1, ark_n))
		St.PITCH_GET, St.PITCH_APPLY:
			m = "미션 4  물이 새지 않게 방주를 칠하세요"
		St.ANIMALS:
			m = "미션 5  동물들을 방주에 태우세요 (%d/5쌍)" % boarded
		St.ENTER:
			m = "미션 6  방주에 들어가세요"
		St.FLOOD:
			m = "홍수가 시작됐어요"
	mission_label.text = m


func _target(p: Vector3) -> void:
	has_target = true
	target_pos = p


func say(text: String, dur: float = 4.0) -> void:
	toast_label.text = text
	toast.visible = true
	toast_t = dur


func _modal_open() -> bool:
	return title_ov.visible or script_ov.visible or design_ov.visible or paint_ov.visible or end_ov.visible


func _can_move() -> bool:
	return st >= St.WOOD and st <= St.ENTER and not _modal_open()


func _swing() -> void:
	var tw = create_tween()
	tw.tween_property(arm, "rotation:x", -2.2, 0.08)
	tw.tween_property(arm, "rotation:x", 0.0, 0.16)


func _shake(n: Node3D) -> void:
	var tw = create_tween()
	tw.tween_property(n, "rotation:z", 0.09, 0.05)
	tw.tween_property(n, "rotation:z", -0.07, 0.08)
	tw.tween_property(n, "rotation:z", 0.0, 0.07)


func _chop(tr: Dictionary) -> void:
	_swing()
	_shake(tr.n)
	if tr.kind != 0:
		if not tr.warned:
			tr.warned = true
			mistakes += 1
		say("이건 %s예요. 하나님이 말씀하신 나무가 아니에요!" % TREE_NAMES[tr.kind])
		return
	tr.hp -= 1
	if tr.hp > 0:
		return
	tr.alive = false
	obstacles.erase(tr.obs)
	var tw = create_tween()
	tw.tween_property(tr.n, "rotation:x", PI / 2.0, 0.35)
	tw.tween_property(tr.n, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
	tw.tween_callback(tr.n.queue_free)
	wood += 1
	has_target = false
	_refresh_mission()
	if wood >= NEED_WOOD:
		say("고페르 나무를 다 모았어요! 이제 방주를 지을 자리로 가요.")
		_set_stage(St.TO_SITE)
	else:
		say("고페르 나무를 얻었어요! (%d/%d)" % [wood, NEED_WOOD], 2.0)


func _open_design() -> void:
	_set_stage(St.DESIGN)
	design_ov.visible = true
	design_feedback.text = "값을 바꾸면 방주 모양이 바로 바뀌어요."
	design_feedback.add_theme_color_override("font_color", Color("6b5a48"))
	_refresh_design()
	_rebuild_ark(true)


func _refresh_design() -> void:
	design_vals["len"].text = "%d 규빗" % (d_len * 10)
	design_vals["wid"].text = "%d 규빗" % (d_wid * 10)
	design_vals["hei"].text = "%d 규빗" % (d_hei * 10)
	design_vals["decks"].text = "%d 층" % d_decks
	design_vals["door"].text = DOORS[d_door]
	design_vals["win"].text = WINDOWS[d_win]


func _design_change(key: String, dir: int) -> void:
	match key:
		"len":
			d_len = clamp(d_len + dir * 5, 5, 50)
		"wid":
			d_wid = clamp(d_wid + dir, 1, 10)
		"hei":
			d_hei = clamp(d_hei + dir, 1, 6)
		"decks":
			d_decks = clamp(d_decks + dir, 1, 5)
		"door":
			d_door = posmod(d_door + dir, 3)
		"win":
			d_win = posmod(d_win + dir, 3)
	_refresh_design()
	_rebuild_ark(true)


func _design_confirm() -> void:
	var wrong = []
	if d_len != 30:
		wrong.append("길이")
	if d_wid != 5:
		wrong.append("너비")
	if d_hei != 3:
		wrong.append("높이")
	if d_decks != 3:
		wrong.append("층")
	if d_door != 0:
		wrong.append("문")
	if d_win != 1:
		wrong.append("창")
	if wrong.is_empty():
		design_ov.visible = false
		_rebuild_ark(false)
		ark_solid = true
		player.position = _ramp_pos()
		_set_stage(St.BUILD)
		say("말씀과 똑같아요! 이제 망치로 방주를 지어요.")
		return
	mistakes += 1
	design_fails += 1
	design_feedback.add_theme_color_override("font_color", Color("c0392b"))
	if design_fails < 2:
		design_feedback.text = "말씀과 %d군데가 달라요. '말씀'을 다시 읽어 보세요!" % wrong.size()
	else:
		design_feedback.text = "아직 다른 곳: " + ", ".join(wrong)


func _hammer() -> void:
	_swing()
	ark_shown = min(ark_n, ark_shown + int(ceil(ark_n / 18.0)))
	ark_mm.visible_instance_count = ark_shown
	_refresh_mission()
	if ark_shown >= ark_n:
		ark_detail.visible = true
		say("방주가 완성됐어요! 그런데 이대로는 물이 샐 거예요.")
		_set_stage(St.PITCH_GET)


func _take(pit: Dictionary) -> void:
	carry = pit.kind
	bucket.visible = true
	bucket.material_override = Kit.mat(PIT_COLORS[carry])
	say("%s을 통에 담았어요. 방주로 가져가요." % PIT_NAMES[carry], 2.5)
	_set_stage(St.PITCH_APPLY)


func _open_paint() -> void:
	if carry != 1:
		mistakes += 1
		say("이건 %s이에요. 말씀에는 무엇을 칠하라고 했나요?" % PIT_NAMES[carry])
		carry = -1
		bucket.visible = false
		_set_stage(St.PITCH_GET)
		return
	paint_feedback.text = ""
	paint_ov.visible = true


func _paint_choice(i: int) -> void:
	if i != 2:
		mistakes += 1
		paint_feedback.text = "그러면 물이 새요. '말씀'을 다시 읽어 보세요!"
		return
	paint_ov.visible = false
	carry = -1
	bucket.visible = false
	_tint_ark()
	say("안과 밖에 역청을 칠했어요. 이제 물이 새지 않아요!")
	_set_stage(St.ANIMALS)


func _lead(a: Dictionary) -> void:
	if followers.size() >= 2:
		say("한 번에 두 마리만 데려갈 수 있어요. 먼저 방주에 태워요.", 3.0)
		return
	a.state = 1
	followers.append(a)
	say("%s가 따라와요." % ANIMAL_NAMES[a.kind] if a.kind != 3 and a.kind != 4 and a.kind != 1 else "%s이 따라와요." % ANIMAL_NAMES[a.kind], 2.0)


func _board() -> void:
	if followers.size() < 2:
		say("한 쌍이 되어야 태울 수 있어요. 한 마리 더 데려와요.", 3.0)
		return
	if followers[0].kind != followers[1].kind:
		mistakes += 1
		say("짝이 맞지 않아요! 같은 동물끼리 한 쌍씩 태워야 해요.")
		for a in followers:
			a.state = 0
			a.timer = 0.0
		followers.clear()
		return
	var kind = followers[0].kind
	var door = SITE + Vector3(0, 0.6, d_wid * U / 2.0 - 0.5)
	for a in followers:
		a.state = 2
		var tw = create_tween()
		tw.tween_property(a.n, "position", _ramp_pos(), 0.5)
		tw.tween_property(a.n, "position", door, 0.7)
		tw.tween_callback(a.n.hide)
	followers.clear()
	boarded += 1
	_refresh_mission()
	if boarded >= 5:
		say("동물들이 모두 탔어요! 이제 노아도 방주에 들어가요.")
		_set_stage(St.ENTER)
	else:
		say("%s 한 쌍이 방주에 탔어요! (%d/5쌍)" % [ANIMAL_NAMES[kind], boarded], 2.5)


func _enter_ark() -> void:
	_set_stage(St.FLOOD)
	player.visible = false
	marker.visible = false
	say("모두 방주에 들어가자, 하나님이 문을 닫으셨어요.", 4.0)
	await get_tree().create_timer(3.5).timeout
	rain.emitting = true
	var tw = create_tween().set_parallel(true)
	tw.tween_property(env, "background_color", SKY_DARK, 2.5)
	tw.tween_property(sun, "light_energy", 0.35, 2.5)
	say("사십 일 동안 밤낮으로 비가 쏟아졌어요.", 5.0)
	var rise = create_tween()
	rise.tween_property(water, "position:y", 9.0, 10.0).set_trans(Tween.TRANS_SINE)
	await rise.finished
	say("물이 온 땅을 덮었지만, 방주는 물 위에 떠 있었어요.", 5.0)
	await get_tree().create_timer(4.5).timeout
	rain.emitting = false
	var tw2 = create_tween().set_parallel(true)
	tw2.tween_property(env, "background_color", SKY, 3.0)
	tw2.tween_property(sun, "light_energy", 0.85, 3.0)
	rainbow.position = Vector3(SITE.x, water.position.y + 0.5, SITE.z - 40)
	rainbow.scale = Vector3(0.05, 0.05, 0.05)
	rainbow.visible = true
	tw2.tween_property(rainbow, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	say("하나님은 무지개를 보여 주시며, 다시는 홍수로 세상을 멸하지 않겠다고 약속하셨어요.", 6.0)
	await get_tree().create_timer(6.0).timeout
	_show_end()


func _show_end() -> void:
	for c in end_box.get_children():
		c.queue_free()
	var stars = 3
	if mistakes >= 2:
		stars = 2
	if mistakes >= 5:
		stars = 1
	end_box.add_child(_label("방주 완성!", 54, Color("2b2118"), true))
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for i in range(3):
		row.add_child(_star(i < stars))
	end_box.add_child(row)
	var note = "한 번도 틀리지 않았어요!" if mistakes == 0 else "말씀과 다르게 한 횟수: %d번" % mistakes
	end_box.add_child(_label(note, 24, Color("6b5a48"), true))
	end_box.add_child(_label("노아는 하나님이 말씀하신 대로 다 하였어요.\n창세기 6장 22절", 28, Color("2b2118"), true))
	var again = _button("다시 하기")
	again.pressed.connect(func(): get_tree().reload_current_scene())
	end_box.add_child(again)
	_set_stage(St.END)


# ---------------------------------------------------------------- 매 프레임

func _process(dt: float) -> void:
	t += dt
	if _modal_open():
		joy = Vector2.ZERO
		joy_id = -1
		action_down = false
	_update_player(dt)
	_update_animals(dt)
	_update_camera(dt)
	_update_interact(dt)
	_update_hud(dt)
	if st == St.FLOOD or st == St.END:
		var top = water.position.y + 0.5
		ark.position.y = max(0.0, top - 1.3) + sin(t * 1.3) * 0.12
		ark.rotation.z = sin(t * 0.9) * 0.025
		rain.position = cam_target + Vector3(0, 30, 0)


func _move_input() -> Vector2:
	var v = joy
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		v.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		v.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		v.y += 1
	return v.limit_length(1.0)


func _update_player(dt: float) -> void:
	var v = Vector2.ZERO
	if _can_move():
		v = _move_input()
	var p = player.position
	p.x = clamp(p.x + v.x * SPEED * dt, -ISLAND + 1, ISLAND - 1)
	p.z = clamp(p.z + v.y * SPEED * dt, -ISLAND + 1, ISLAND - 1)
	for o in obstacles:
		var d = Vector2(p.x, p.z) - o.c
		var r = o.r + 0.5
		if d.length() < r and d.length() > 0.001:
			d = d.normalized() * r
			p.x = o.c.x + d.x
			p.z = o.c.y + d.y
	if ark_solid:
		var h = _ark_half() + Vector2(0.7, 0.7)
		var dx = p.x - SITE.x
		var dz = p.z - SITE.z
		if abs(dx) < h.x and abs(dz) < h.y:
			if h.x - abs(dx) < h.y - abs(dz):
				p.x = SITE.x + sign(dx) * h.x
			else:
				p.z = SITE.z + (1.0 if dz >= 0 else -1.0) * h.y
	player.position = p
	if v.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(v.x, v.y), min(1.0, dt * 12.0))
		model.position.y = abs(sin(t * 12.0)) * 0.18
	else:
		model.position.y = lerp(model.position.y, 0.0, min(1.0, dt * 10.0))


func _update_animals(dt: float) -> void:
	for a in animals:
		var n: Node3D = a.n
		var goal = n.position
		var speed = 0.0
		if a.state == 0:
			a.timer -= dt
			if a.timer <= 0.0:
				a.target = _meadow_point()
				a.timer = rng.randf_range(3.0, 7.0)
			goal = a.target
			speed = 1.6
		elif a.state == 1:
			var idx = followers.find(a)
			var back = Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
			var side = Vector3(back.z, 0, -back.x) * (1.3 if idx == 0 else -1.3)
			goal = player.position - back * 2.6 + side
			speed = 8.5
		else:
			continue
		var d = goal - n.position
		d.y = 0
		var dist = d.length()
		if dist > 0.4:
			var step = min(dist, speed * dt)
			n.position += d / dist * step
			n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), min(1.0, dt * 8.0))
			n.position.y = abs(sin(t * 9.0 + a.kind)) * 0.12
		else:
			n.position.y = 0.0


func _update_camera(dt: float) -> void:
	var vp = get_viewport().get_visible_rect().size
	var aspect = vp.x / max(1.0, vp.y)
	var target = player.position
	var off = Vector3(0, 19, 16) * clamp(1.75 / max(aspect, 0.4), 1.0, 1.9)
	if st == St.DESIGN or st == St.FLOOD or st == St.END:
		var need = (d_len * U / 2.0 + 6.0) / (0.466 * aspect)
		var dist = clamp(need, 34.0, 150.0)
		off = Vector3(0, 0.55, 0.83) * dist
		target = SITE + Vector3(0, 2, 0)
		if st == St.DESIGN:
			target += Vector3(0, 0, dist * 0.22)
		else:
			target.y = ark.position.y + 3.0
			off = Vector3(0, 0.38, 0.92) * dist * 1.25
	var k = min(1.0, dt * 4.0)
	cam_target = cam_target.lerp(target, k)
	cam_off = cam_off.lerp(off, k)
	cam.position = cam_target + cam_off
	cam.look_at(cam_target, Vector3.UP)


func _near_ark(extra: float) -> bool:
	var h = _ark_half()
	var dx = max(abs(player.position.x - SITE.x) - h.x, 0.0)
	var dz = max(abs(player.position.z - SITE.z) - h.y, 0.0)
	return sqrt(dx * dx + dz * dz) < extra


func _update_interact(dt: float) -> void:
	act_label = ""
	act_fn = Callable()
	if not _can_move():
		return
	var p = player.position
	match st:
		St.WOOD:
			var best = null
			var bd = 3.4
			for tr in trees:
				if tr.alive and tr.pos.distance_to(p) < bd:
					bd = tr.pos.distance_to(p)
					best = tr
			if best != null:
				act_label = "베기\n" + TREE_NAMES[best.kind]
				act_fn = _chop.bind(best)
		St.TO_SITE:
			if abs(p.x - SITE.x) < 26 and abs(p.z - SITE.z) < 12:
				act_label = "설계하기"
				act_fn = _open_design
		St.BUILD:
			if _near_ark(5.0):
				act_label = "짓기"
				act_fn = _hammer
		St.PITCH_GET, St.PITCH_APPLY:
			for pit in pits:
				if pit.pos.distance_to(p) < 4.2:
					act_label = "담기\n" + PIT_NAMES[pit.kind]
					act_fn = _take.bind(pit)
			if st == St.PITCH_APPLY and act_label == "" and _near_ark(4.5):
				act_label = "칠하기"
				act_fn = _open_paint
		St.ANIMALS:
			if followers.size() > 0 and p.distance_to(_ramp_pos()) < 5.0:
				act_label = "태우기"
				act_fn = _board
			else:
				var best = null
				var bd = 4.2
				for a in animals:
					if a.state == 0 and a.n.position.distance_to(p) < bd:
						bd = a.n.position.distance_to(p)
						best = a
				if best != null:
					act_label = "데려가기\n" + ANIMAL_NAMES[best.kind]
					act_fn = _lead.bind(best)
			# 화살표: 두 마리를 데리고 있으면 방주, 아니면 가장 가까운 동물
			if followers.size() >= 2:
				_target(_ramp_pos())
			else:
				var near = null
				var nd = 9999.0
				for a in animals:
					if a.state == 0:
						if followers.size() == 1 and a.kind != followers[0].kind:
							continue
						var dd = a.n.position.distance_to(p)
						if dd < nd:
							nd = dd
							near = a
				if near != null:
					_target(near.n.position)
		St.ENTER:
			if p.distance_to(_ramp_pos()) < 5.0:
				act_label = "들어가기"
				act_fn = _enter_ark
	# 누르고 있으면 반복 (베기, 짓기)
	var held = action_down or Input.is_key_pressed(KEY_SPACE)
	if held and (st == St.WOOD or st == St.BUILD):
		hold_t += dt
		if hold_t > 0.3:
			hold_t = 0.0
			_trigger()
	else:
		hold_t = 0.0


func _trigger() -> void:
	if act_fn.is_valid() and _can_move():
		act_fn.call()


func _update_hud(dt: float) -> void:
	var playing = _can_move()
	for c in hud:
		c.visible = playing
	hint_label.visible = hint_label.text != "" and (playing or st == St.DESIGN)
	act_panel.visible = playing and act_label != ""
	act_text.text = act_label
	if toast_t > 0.0:
		toast_t -= dt
		if toast_t <= 0.0:
			toast.visible = false
	# 조이스틱
	if joy_id != -1:
		joy_base.global_position = joy_origin - joy_base.size / 2.0
	else:
		joy_base.position = Vector2(34, ui.size.y - 204)
	joy_knob.position = joy_base.size / 2.0 - joy_knob.size / 2.0 + joy * 52.0
	# 가야 할 곳
	var show = has_target and playing
	marker.visible = show
	arrow.visible = false
	if show:
		marker.position = target_pos
		marker.rotation.y = t * 2.0
		var d = Vector2(target_pos.x - player.position.x, target_pos.z - player.position.z)
		if d.length() > 13.0:
			var vp = ui.size
			var dir = d.normalized()
			arrow.visible = true
			arrow.position = vp / 2.0 + Vector2(0, -40) + dir * min(vp.x, vp.y) * 0.3
			arrow.rotation = dir.angle() + PI / 2.0


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if not _can_move():
				return
			var vp = get_viewport().get_visible_rect().size
			if act_panel.visible and act_panel.get_global_rect().grow(24).has_point(e.position):
				act_id = e.index
				action_down = true
				hold_t = 0.0
				_trigger()
			elif joy_id == -1 and e.position.x < vp.x * 0.6 and e.position.y > vp.y * 0.3:
				joy_id = e.index
				joy_origin = e.position
				joy = Vector2.ZERO
		else:
			if e.index == joy_id:
				joy_id = -1
				joy = Vector2.ZERO
			if e.index == act_id:
				act_id = -1
				action_down = false
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			joy = ((e.position - joy_origin) / 60.0).limit_length(1.0)
	elif e is InputEventKey:
		if e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_E or e.keycode == KEY_ENTER):
			_trigger()
		elif e.pressed and not e.echo and e.keycode == KEY_F9 and debug:
			_debug_skip()
		elif e.pressed and not e.echo and e.keycode == KEY_F8 and debug:
			_debug_goto()
		elif e.pressed and not e.echo and e.keycode == KEY_F7 and debug:
			player.position = _ramp_pos()


var dbg_i := 0

# 점검용: F8 로 다음 대상(나무, 재료, 동물) 옆으로 이동, F7 로 방주 문 앞으로 이동
func _debug_goto() -> void:
	var list = []
	match st:
		St.WOOD:
			for tr in trees:
				if tr.alive:
					list.append([tr.pos, TREE_NAMES[tr.kind]])
		St.PITCH_GET, St.PITCH_APPLY:
			for pit in pits:
				list.append([pit.pos, PIT_NAMES[pit.kind]])
		St.ANIMALS:
			for a in animals:
				if a.state == 0:
					list.append([a.n.position, ANIMAL_NAMES[a.kind]])
	if list.is_empty():
		return
	var it = list[dbg_i % list.size()]
	dbg_i += 1
	player.position = it[0] + Vector3(0, 0, 3.0)
	print("DBG goto ", it[1], " mistakes=", mistakes, " wood=", wood, " boarded=", boarded, " followers=", followers.size())


# 주소에 ?debug 를 붙였을 때만: F9 로 현재 미션을 건너뛴다 (점검용)
func _debug_skip() -> void:
	script_ov.visible = false
	match st:
		St.TITLE:
			_set_stage(St.WOOD)
		St.WOOD:
			wood = NEED_WOOD
			player.position = SITE + Vector3(0, 0, 9)
			_set_stage(St.TO_SITE)
		St.TO_SITE:
			_open_design()
		St.DESIGN:
			d_len = 30
			d_wid = 5
			d_hei = 3
			d_decks = 3
			d_door = 0
			d_win = 1
			_design_confirm()
		St.BUILD:
			ark_shown = ark_n - 1
			_hammer()
		St.PITCH_GET, St.PITCH_APPLY:
			carry = 1
			_paint_choice(2)
		St.ANIMALS:
			for a in animals:
				a.state = 3
				a.n.hide()
			followers.clear()
			boarded = 5
			player.position = _ramp_pos()
			_set_stage(St.ENTER)
		St.ENTER:
			_enter_ark()


# ---------------------------------------------------------------- 화면 만들기

func _sb(c: Color, r: int = 18, margin: int = 14) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(margin)
	return s


func _label(text: String, size: int, color: Color = Color.WHITE, center: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, size: int = 28, color: Color = Color("2f6fed")) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(56, 60)
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	b.add_theme_stylebox_override("normal", _sb(color, 16, 10))
	b.add_theme_stylebox_override("hover", _sb(color.lightened(0.08), 16, 10))
	b.add_theme_stylebox_override("pressed", _sb(color.darkened(0.15), 16, 10))
	return b


func _star(on: bool) -> Control:
	var c = Control.new()
	c.custom_minimum_size = Vector2(76, 76)
	var poly = Polygon2D.new()
	var pts = PackedVector2Array()
	for i in range(10):
		var r = 36.0 if i % 2 == 0 else 15.0
		var ang = -PI / 2.0 + i * PI / 5.0
		pts.append(Vector2(38, 40) + Vector2(cos(ang), sin(ang)) * r)
	poly.polygon = pts
	poly.color = Color("ffc21f") if on else Color("d8d2c4")
	c.add_child(poly)
	return c


func _overlay(dim: float, min_width: float) -> Array:
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, dim)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _sb(Color("fff8ea"), 26, 26))
	center.add_child(panel)
	var box = VBoxContainer.new()
	box.custom_minimum_size = Vector2(min_width, 0)
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	ui.add_child(root)
	root.visible = false
	return [root, box]


func _build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	# 미션
	var mp = PanelContainer.new()
	mp.add_theme_stylebox_override("panel", _sb(Color(0.1, 0.12, 0.16, 0.82), 18, 14))
	mp.position = Vector2(14, 14)
	mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mv = VBoxContainer.new()
	mv.custom_minimum_size = Vector2(470, 0)
	mv.add_theme_constant_override("separation", 2)
	mp.add_child(mv)
	mission_label = _label("", 25)
	mv.add_child(mission_label)
	hint_label = _label("", 19, Color("ffe08a"))
	mv.add_child(hint_label)
	ui.add_child(mp)
	hud.append(mp)

	# 말씀 버튼
	var sbtn = _button("말씀", 28, Color("b5651d"))
	sbtn.anchor_left = 1.0
	sbtn.anchor_right = 1.0
	sbtn.offset_left = -150
	sbtn.offset_right = -14
	sbtn.offset_top = 14
	sbtn.offset_bottom = 84
	sbtn.pressed.connect(func(): script_ov.visible = true)
	ui.add_child(sbtn)

	# 알림
	toast = PanelContainer.new()
	toast.add_theme_stylebox_override("panel", _sb(Color(1, 0.97, 0.9, 0.96), 18, 14))
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.offset_top = 118
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = _label("", 24, Color("2b2118"), true)
	toast_label.custom_minimum_size = Vector2(560, 0)
	toast.add_child(toast_label)
	toast.visible = false
	ui.add_child(toast)

	# 조이스틱
	joy_base = Panel.new()
	joy_base.size = Vector2(170, 170)
	joy_base.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.28), 85, 0))
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.size = Vector2(76, 76)
	joy_knob.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.8), 38, 0))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)
	hud.append(joy_base)

	# 행동 버튼
	act_panel = Panel.new()
	act_panel.add_theme_stylebox_override("panel", _sb(Color("ff8a1f"), 82, 0))
	act_panel.anchor_left = 1.0
	act_panel.anchor_right = 1.0
	act_panel.anchor_top = 1.0
	act_panel.anchor_bottom = 1.0
	act_panel.offset_left = -198
	act_panel.offset_right = -34
	act_panel.offset_top = -204
	act_panel.offset_bottom = -40
	act_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_text = _label("", 26, Color.WHITE, true)
	act_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	act_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	act_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_panel.add_child(act_text)
	ui.add_child(act_panel)

	# 방향 화살표
	arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(0, -26), Vector2(20, 16), Vector2(0, 6), Vector2(-20, 16)])
	arrow.color = Color("ffd21f")
	arrow.visible = false
	ui.add_child(arrow)

	# 시작 화면
	var o = _overlay(0.35, 560)
	title_ov = o[0]
	var tb: VBoxContainer = o[1]
	tb.add_child(_label("노아의 방주", 72, Color("2b2118"), true))
	tb.add_child(_label("하나님의 말씀대로 방주를 지어라!", 30, Color("b5651d"), true))
	tb.add_child(_label("움직이기  화면 왼쪽을 누른 채 끌기 (키보드: 방향키)\n행동하기  오른쪽 아래 주황 버튼 (키보드: 스페이스)\n막히면  오른쪽 위 '말씀'을 읽어 보세요\n휴대폰은 가로로 돌리면 더 잘 보여요", 22, Color("6b5a48"), true))
	var start = _button("시작하기", 34)
	start.custom_minimum_size = Vector2(0, 76)
	start.pressed.connect(func():
		_set_stage(St.WOOD)
		say("하나님이 노아에게 방주를 지으라고 하셨어요. 먼저 나무가 필요해요!", 5.0))
	tb.add_child(start)

	# 설계 (화면 아래쪽에 붙는다)
	design_ov = Control.new()
	design_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	design_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	design_ov.visible = false
	ui.add_child(design_ov)
	var dp = PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _sb(Color("fff8ea"), 24, 16))
	dp.anchor_left = 0.5
	dp.anchor_right = 0.5
	dp.anchor_top = 1.0
	dp.anchor_bottom = 1.0
	dp.offset_bottom = -12
	dp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	design_ov.add_child(dp)
	var dv = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	dp.add_child(dv)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 8)
	dv.add_child(grid)
	for item in [["len", "길이"], ["decks", "층"], ["wid", "너비"], ["door", "문"], ["hei", "높이"], ["win", "창"]]:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name_l = _label(item[1], 24, Color("6b5a48"))
		name_l.custom_minimum_size = Vector2(62, 0)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(name_l)
		var minus = _button("-", 32, Color("8a7a66"))
		minus.pressed.connect(_design_change.bind(item[0], -1))
		row.add_child(minus)
		var val = _label("", 25, Color("2b2118"), true)
		val.custom_minimum_size = Vector2(128, 0)
		val.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(val)
		design_vals[item[0]] = val
		var plus = _button("+", 32, Color("8a7a66"))
		plus.pressed.connect(_design_change.bind(item[0], 1))
		row.add_child(plus)
		grid.add_child(row)
	design_feedback = _label("", 21, Color("c0392b"), true)
	dv.add_child(design_feedback)
	var ok = _button("이대로 짓기", 28)
	ok.pressed.connect(_design_confirm)
	dv.add_child(ok)

	# 칠하기
	o = _overlay(0.35, 520)
	paint_ov = o[0]
	var pb: VBoxContainer = o[1]
	pb.add_child(_label("역청을 어디에 칠할까요?", 34, Color("2b2118"), true))
	var choices = ["안쪽에만", "바깥쪽에만", "안과 밖 모두"]
	for i in range(3):
		var b = _button(choices[i], 28, Color("5b4636"))
		b.pressed.connect(_paint_choice.bind(i))
		pb.add_child(b)
	paint_feedback = _label("", 22, Color("c0392b"), true)
	pb.add_child(paint_feedback)

	# 끝
	o = _overlay(0.2, 560)
	end_ov = o[0]
	end_box = o[1]

	# 말씀 (가장 위)
	o = _overlay(0.5, 600)
	script_ov = o[0]
	var sv: VBoxContainer = o[1]
	sv.add_child(_label("하나님이 노아에게 하신 말씀", 32, Color("b5651d"), true))
	var verses = "14절  너는 고페르 나무로 방주를 만들어라. 그 안에 칸들을 만들고, 안과 밖에 역청을 칠하여라.\n\n15절  방주는 길이가 삼백 규빗, 너비가 오십 규빗, 높이가 삼십 규빗이 되게 하여라.\n\n16절  창은 위쪽에 내고, 문은 옆으로 내어라. 아래층과 가운데층과 위층, 삼 층으로 만들어라.\n\n19절  모든 생물을 암컷과 수컷 한 쌍씩 방주로 데리고 들어가, 너와 함께 살아남게 하여라."
	sv.add_child(_label(verses, 25, Color("2b2118")))
	sv.add_child(_label("창세기 6장 (어린이가 읽기 쉬운 말로 옮겼어요)", 18, Color("8a7a66"), true))
	var close = _button("닫기", 28, Color("b5651d"))
	close.pressed.connect(func(): script_ov.visible = false)
	sv.add_child(close)
