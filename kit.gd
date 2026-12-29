extends RefCounted
# 블록으로 모양을 만드는 도구 모음. 모든 모델은 색 상자를 조합해 코드로 만든다.

static var _mats := {}


static func mat(c: Color, unshaded: bool = false) -> StandardMaterial3D:
	var key = c.to_html() + ("u" if unshaded else "")
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


static func box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


# kind: 0 고페르 나무, 1 참나무, 2 야자나무, 3 자작나무
static func tree(kind: int) -> Node3D:
	var n = Node3D.new()
	match kind:
		0:
			box(n, Vector3(0.8, 3.0, 0.8), Vector3(0, 1.5, 0), Color("8a4b2a"))
			box(n, Vector3(2.6, 1.2, 2.6), Vector3(0, 3.4, 0), Color("1f6b4a"))
			box(n, Vector3(2.0, 1.2, 2.0), Vector3(0, 4.6, 0), Color("237a54"))
			box(n, Vector3(1.3, 1.2, 1.3), Vector3(0, 5.8, 0), Color("2a8a5f"))
			box(n, Vector3(0.6, 0.9, 0.6), Vector3(0, 6.8, 0), Color("2f9668"))
		1:
			box(n, Vector3(1.0, 2.4, 1.0), Vector3(0, 1.2, 0), Color("6b4a2b"))
			box(n, Vector3(3.8, 2.2, 3.8), Vector3(0, 3.4, 0), Color("4f9a3a"))
			box(n, Vector3(2.6, 1.1, 2.6), Vector3(0, 5.0, 0), Color("5aa844"))
		2:
			box(n, Vector3(0.5, 4.4, 0.5), Vector3(0, 2.2, 0), Color("b08a5a"))
			box(n, Vector3(3.4, 0.25, 0.8), Vector3(0, 4.5, 0), Color("3fa04a"))
			box(n, Vector3(0.8, 0.25, 3.4), Vector3(0, 4.6, 0), Color("47ad52"))
			box(n, Vector3(0.9, 0.5, 0.9), Vector3(0, 4.9, 0), Color("3fa04a"))
			box(n, Vector3(0.35, 0.35, 0.35), Vector3(0.3, 4.15, 0.3), Color("5b3a1e"))
			box(n, Vector3(0.35, 0.35, 0.35), Vector3(-0.3, 4.15, -0.2), Color("5b3a1e"))
		3:
			box(n, Vector3(0.6, 3.4, 0.6), Vector3(0, 1.7, 0), Color("ece7dc"))
			box(n, Vector3(0.62, 0.16, 0.62), Vector3(0, 0.9, 0), Color("3a3a3a"))
			box(n, Vector3(0.62, 0.16, 0.62), Vector3(0, 1.8, 0), Color("3a3a3a"))
			box(n, Vector3(0.62, 0.16, 0.62), Vector3(0, 2.6, 0), Color("3a3a3a"))
			box(n, Vector3(2.4, 1.8, 2.4), Vector3(0, 4.0, 0), Color("c3cf4e"))
			box(n, Vector3(1.5, 0.9, 1.5), Vector3(0, 5.3, 0), Color("d0da62"))
	return n


static func _quad(n: Node3D, body: Vector3, leg_h: float, leg_w: float, c: Color, leg_c: Color) -> void:
	box(n, body, Vector3(0, leg_h + body.y / 2.0, 0), c)
	var lx = body.x / 2.0 - leg_w / 2.0
	var lz = body.z / 2.0 - leg_w / 2.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(n, Vector3(leg_w, leg_h, leg_w), Vector3(lx * sx, leg_h / 2.0, lz * sz), leg_c)


# kind: 0 코끼리, 1 기린, 2 사자, 3 양, 4 얼룩말. 머리는 +z 쪽.
static func animal(kind: int, male: bool) -> Node3D:
	var n = Node3D.new()
	match kind:
		0:
			var g = Color("8f98a3")
			var gd = Color("7a838e")
			_quad(n, Vector3(1.5, 1.4, 2.2), 0.9, 0.5, g, gd)
			box(n, Vector3(1.1, 1.1, 1.0), Vector3(0, 1.9, 1.5), g)
			box(n, Vector3(0.32, 1.2, 0.32), Vector3(0, 1.1, 2.1), gd)
			box(n, Vector3(0.15, 0.9, 0.7), Vector3(0.65, 2.0, 1.2), gd)
			box(n, Vector3(0.15, 0.9, 0.7), Vector3(-0.65, 2.0, 1.2), gd)
			if male:
				box(n, Vector3(0.12, 0.12, 0.6), Vector3(0.32, 1.5, 2.15), Color("f7f3e8"))
				box(n, Vector3(0.12, 0.12, 0.6), Vector3(-0.32, 1.5, 2.15), Color("f7f3e8"))
		1:
			var y = Color("e8b84a")
			var br = Color("a8702a")
			_quad(n, Vector3(0.8, 0.9, 1.6), 1.7, 0.28, y, Color("d9a53a"))
			box(n, Vector3(0.4, 2.2, 0.4), Vector3(0, 3.6, 0.7), y)
			box(n, Vector3(0.5, 0.5, 0.9), Vector3(0, 4.8, 1.0), y)
			box(n, Vector3(0.82, 0.3, 0.3), Vector3(0, 2.3, -0.3), br)
			box(n, Vector3(0.82, 0.3, 0.3), Vector3(0, 2.0, 0.35), br)
			box(n, Vector3(0.42, 0.3, 0.42), Vector3(0, 3.3, 0.7), br)
			box(n, Vector3(0.42, 0.3, 0.42), Vector3(0, 4.0, 0.7), br)
			if male:
				box(n, Vector3(0.1, 0.3, 0.1), Vector3(0.15, 5.15, 0.8), br)
				box(n, Vector3(0.1, 0.3, 0.1), Vector3(-0.15, 5.15, 0.8), br)
		2:
			var t = Color("d9a441")
			_quad(n, Vector3(0.9, 0.8, 1.7), 0.6, 0.28, t, Color("c8943a"))
			box(n, Vector3(0.8, 0.8, 0.7), Vector3(0, 1.5, 1.1), t)
			box(n, Vector3(0.3, 0.2, 0.2), Vector3(0, 1.35, 1.5), Color("5b3a1e"))
			box(n, Vector3(0.16, 0.16, 0.9), Vector3(0, 1.3, -1.2), t)
			if male:
				box(n, Vector3(1.25, 1.25, 0.5), Vector3(0, 1.5, 0.75), Color("8a5a2b"))
		3:
			var w = Color("f4f1ea")
			var d = Color("3a3a3a")
			_quad(n, Vector3(1.0, 0.9, 1.3), 0.45, 0.22, w, d)
			box(n, Vector3(0.5, 0.5, 0.5), Vector3(0, 1.15, 0.85), d)
			if male:
				box(n, Vector3(0.18, 0.3, 0.3), Vector3(0.32, 1.3, 0.75), Color("c9b38a"))
				box(n, Vector3(0.18, 0.3, 0.3), Vector3(-0.32, 1.3, 0.75), Color("c9b38a"))
		4:
			var wh = Color("f7f7f4")
			var bk = Color("26262a")
			_quad(n, Vector3(0.8, 0.9, 1.7), 0.9, 0.24, wh, bk)
			for i in range(4):
				box(n, Vector3(0.83, 0.93, 0.16), Vector3(0, 1.35, -0.6 + i * 0.4), bk)
			box(n, Vector3(0.4, 0.9, 0.4), Vector3(0, 2.0, 0.8), wh)
			box(n, Vector3(0.42, 0.14, 0.42), Vector3(0, 1.9, 0.8), bk)
			box(n, Vector3(0.42, 0.14, 0.42), Vector3(0, 2.2, 0.8), bk)
			box(n, Vector3(0.5, 0.5, 0.9), Vector3(0, 2.5, 1.1), wh)
			box(n, Vector3(0.52, 0.2, 0.3), Vector3(0, 2.4, 1.45), bk)
			if male:
				box(n, Vector3(0.12, 0.9, 0.5), Vector3(0, 2.4, 0.5), bk)
	if not male:
		n.scale = Vector3(0.88, 0.88, 0.88)
	return n


# 주인공. 팔(arm)은 도구를 휘두를 때 돌린다.
static func noah() -> Dictionary:
	var n = Node3D.new()
	var robe = Color("c9a46a")
	box(n, Vector3(0.9, 1.2, 0.6), Vector3(0, 0.6, 0), robe)
	box(n, Vector3(0.92, 0.14, 0.62), Vector3(0, 0.75, 0), Color("7a4b2a"))
	box(n, Vector3(0.72, 0.72, 0.72), Vector3(0, 1.56, 0), Color("f0c8a0"))
	box(n, Vector3(0.78, 0.3, 0.78), Vector3(0, 1.88, 0), Color("e9e4d8"))
	box(n, Vector3(0.78, 0.8, 0.14), Vector3(0, 1.5, -0.4), Color("e9e4d8"))
	box(n, Vector3(0.6, 0.45, 0.16), Vector3(0, 1.26, 0.38), Color("f7f7f2"))
	box(n, Vector3(0.1, 0.1, 0.05), Vector3(0.17, 1.62, 0.37), Color("2a2a2a"))
	box(n, Vector3(0.1, 0.1, 0.05), Vector3(-0.17, 1.62, 0.37), Color("2a2a2a"))
	box(n, Vector3(0.24, 0.8, 0.24), Vector3(-0.58, 0.8, 0), robe)
	var arm = Node3D.new()
	arm.position = Vector3(0.58, 1.15, 0)
	n.add_child(arm)
	box(arm, Vector3(0.24, 0.8, 0.24), Vector3(0, -0.4, 0), robe)
	box(arm, Vector3(0.1, 0.1, 0.9), Vector3(0, -0.75, 0.4), Color("6b4a2b"))
	box(arm, Vector3(0.14, 0.4, 0.3), Vector3(0, -0.75, 0.85), Color("9aa0a6"))
	var bucket = box(n, Vector3(0.45, 0.4, 0.45), Vector3(-0.58, 0.3, 0.2), Color("1b1b1f"))
	bucket.visible = false
	return {"root": n, "arm": arm, "bucket": bucket}
