## Пункт «ВИД» cap_vista (группа «Капсула»): настоящая 3D-долина NULL вместо рисованного параллакса (docs/plan-demo/ARENA_BACKDROPS.md).
## Рисованные слои (4096 px на 113–220 м) у камеры «как на капсуле» видны кусками и мылом — автор 01.12.2026: «на фоне те же картинки
## растянуты непонятные». Здесь всё геометрия, со своим параллаксом и светом от солнца арены:
##   • небо — сфера вокруг камеры (vista_sky: градиент из цветов неба арены, облака, солнце/луна, ночью звёзды, сетка купола NULL);
##   • четыре гряды гор (поле высот, лес → скалы → снег) уходят в дымку цвета горизонта (vista_terrain, своя воздушная перспектива);
##   • дно долины с озером (vista_water), сосны (MultiMesh);
##   • парящие острова NULL — земля оторвалась и висит: трава, сосны, башни, водопады, которые рассыпаются в дымку;
##   • облако обломков в невесомости и скалы-останцы с руинами (колонны, арки) прямо за ареной — вместо среднего слоя.
## Подключает ParallaxBackground3D в своём _ready, если у него долинные текстуры (Полигон день/ночь, Руины). Свалка и гонка — свои
## рисованные слои (пока как были). Выключение пункта — кадр как был: рисованные слои снова видны.
class_name ArenaVista
extends Node3D

const ID := &"cap_vista"
const NODE_NAME := "ArenaVista"
const VALLEY_TEX := "parallax/layer3_far.png"
const LAYERS := ["Layer4Sky", "Layer3Far", "Layer2Mid", "Layer1Fore"]

const SKY_SHADER := "res://assets/shaders/vista_sky.gdshader"
const TERRAIN_SHADER := "res://assets/shaders/vista_terrain.gdshader"
const WATER_SHADER := "res://assets/shaders/vista_water.gdshader"
const FALL_SHADER := "res://assets/shaders/vista_fall.gdshader"
const STONE_ALBEDO := "res://assets/textures/pbr/stone/albedo.png"
const STONE_NORMAL := "res://assets/textures/pbr/stone/normal.png"

const SEED := 7177
const FLOOR_Y := -9.0
const SKY_R := 1500.0
## Гряды: z центра, глубина, полуширина, высота, частота шума, снег (доля высоты, с которой белеет; > 1 — без снега).
const HAZE_K_DAY := 0.0019
const HAZE_K_NIGHT := 0.004
const RIDGES := [
	{"z": -95.0, "d": 60.0, "w": 340.0, "h": 16.0, "f": 0.018, "snow": 2.0},
	{"z": -175.0, "d": 90.0, "w": 480.0, "h": 38.0, "f": 0.011, "snow": 2.0},
	{"z": -290.0, "d": 130.0, "w": 680.0, "h": 78.0, "f": 0.0075, "snow": 0.62},
	{"z": -470.0, "d": 180.0, "w": 980.0, "h": 135.0, "f": 0.0048, "snow": 0.5},
]
## Парящие острова: центр, радиус, что на верхушке (pines, tower, ruin, fall — водопад).
const ISLANDS := [
	{"p": Vector3(-62.0, 20.0, -80.0), "r": 11.0, "pines": 7, "tower": true, "fall": true},
	{"p": Vector3(48.0, 30.0, -125.0), "r": 16.0, "pines": 12, "ruin": true, "fall": true},
	{"p": Vector3(-14.0, 46.0, -210.0), "r": 24.0, "pines": 16, "tower": true},
	{"p": Vector3(130.0, 44.0, -190.0), "r": 15.0, "pines": 9},
	{"p": Vector3(-150.0, 34.0, -170.0), "r": 19.0, "pines": 10, "ruin": true, "fall": true},
	{"p": Vector3(14.0, 15.0, -58.0), "r": 5.0, "pines": 2},
	{"p": Vector3(92.0, 13.0, -70.0), "r": 7.0, "pines": 3},
	{"p": Vector3(-105.0, 11.0, -55.0), "r": 6.0, "pines": 3},
	{"p": Vector3(230.0, 60.0, -300.0), "r": 30.0, "pines": 14, "tower": true},
	{"p": Vector3(-260.0, 52.0, -280.0), "r": 26.0, "pines": 12},
]
## Останцы с руинами прямо за ареной (вместо рисованного среднего слоя): x, z, высота верха, радиус, что сверху.
const OUTCROPS := [
	{"x": -46.0, "z": -24.0, "top": -1.5, "r": 6.0, "ruin": "arch"},
	{"x": -18.0, "z": -34.0, "top": -2.5, "r": 7.5, "ruin": "cols"},
	{"x": 14.0, "z": -27.0, "top": -2.0, "r": 6.5, "ruin": "wall"},
	{"x": 42.0, "z": -36.0, "top": -1.0, "r": 8.0, "ruin": "arch"},
	{"x": 74.0, "z": -26.0, "top": -2.8, "r": 6.0, "ruin": "cols"},
	{"x": -82.0, "z": -38.0, "top": -1.8, "r": 8.0, "ruin": "wall"},
	{"x": 110.0, "z": -42.0, "top": -2.0, "r": 7.0, "ruin": "tower"},
	{"x": -120.0, "z": -30.0, "top": -2.5, "r": 6.0, "ruin": "cols"},
]

static var _registered := false

var parallax: Node3D
var built: Node3D
var night := false
var _on := false
var _sky: MeshInstance3D
var _islands: Array[Node3D] = []
var _island_base: Array[Vector3] = []
var _noise: FastNoiseLite
var _ridge_noise: FastNoiseLite
var _rng := RandomNumberGenerator.new()
var _terrain_mat: ShaderMaterial
var _pine_mesh: ArrayMesh
var _stone_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _haze := Color(0.72, 0.74, 0.78)
var _sky_top := Color(0.4, 0.53, 0.76)
var _sun_col := Color(1.0, 0.93, 0.82)
var _sun_dir := Vector3(-0.53, 0.73, 0.44)
var _t := 0.0


static func look() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Look") if ml != null else null


static func register() -> void:
	var lk := look()
	if lk == null or _registered:
		return
	_registered = true
	lk.call("add", ID, TranslationServer.translate("Долина NULL: 3D-горы, парящие острова и руины вместо рисованного фона"),
		TranslationServer.translate("Капсула"), true)


static func is_on() -> bool:
	var lk := look()
	if lk == null:
		return false
	register()
	return bool(lk.call("on", ID))


## Долинный ли это параллакс (по текстуре дальнего слоя).
static func wants(pb: Node3D) -> bool:
	var far := pb.get_node_or_null("Layer3Far") as MeshInstance3D
	if far == null:
		return false
	var m := far.material_override as StandardMaterial3D
	if m == null or m.albedo_texture == null:
		return false
	return m.albedo_texture.resource_path.ends_with(VALLEY_TEX)


## ParallaxBackground3D в _ready: узел-ребёнок параллакса (top_level — в мировых координатах).
static func attach(pb: Node3D) -> ArenaVista:
	register()
	var n := pb.get_node_or_null(NODE_NAME) as ArenaVista
	if n != null:
		return n
	n = ArenaVista.new()
	n.name = NODE_NAME
	n.parallax = pb
	pb.add_child(n)
	return n


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	var lk := look()
	if lk != null:
		lk.connect("changed", _on_changed)
	_switch.call_deferred(is_on())


func _on_changed(id: StringName, on: bool) -> void:
	if id == ID:
		_switch(on)


func _switch(on: bool) -> void:
	if on == _on or not is_instance_valid(parallax):
		return
	_on = on
	if on and built == null:
		_build()
	if built != null:
		built.visible = on
	for n in LAYERS:
		var l := parallax.get_node_or_null(n) as Node3D
		if l != null:
			l.visible = not on
	set_process(on)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if cam != null and _sky != null:
		_sky.global_position = cam.global_position
	for i in _islands.size():
		var b := _island_base[i]
		var ph := float(i) * 1.37
		_islands[i].position = b + Vector3(0.0, sin(_t * 0.35 + ph) * 0.6, 0.0)
		_islands[i].rotation.y = sin(_t * 0.07 + ph) * 0.05 + ph


# ---------------------------------------------------------------- построение

func _build() -> void:
	built = Node3D.new()
	built.name = "Vista"
	add_child(built)
	_rng.seed = SEED
	_noise = FastNoiseLite.new()
	_noise.seed = SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.frequency = 1.0
	_ridge_noise = FastNoiseLite.new()
	_ridge_noise.seed = SEED + 1
	_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge_noise.fractal_octaves = 5
	_ridge_noise.frequency = 1.0
	_read_arena()
	_make_materials()
	_build_sky()
	for i in RIDGES.size():
		_build_ridge(i, RIDGES[i])
	_build_floor()
	_build_lake()
	_build_forest()
	for o in OUTCROPS:
		_build_outcrop(o)
	for d in ISLANDS:
		_build_island(d)
	_build_debris()


## Цвета неба и солнце — из окружения и DirectionalLight арены: долина в тон дню, ночи и Руинам.
func _read_arena() -> void:
	var arena := parallax.get_parent()
	var we: WorldEnvironment = null
	var sun: DirectionalLight3D = null
	if arena != null:
		for c in arena.get_children():
			if c is WorldEnvironment and we == null:
				we = c
			elif c is DirectionalLight3D and sun == null:
				sun = c
	if we != null and we.environment != null and we.environment.sky != null:
		var psm := we.environment.sky.sky_material as ProceduralSkyMaterial
		if psm != null:
			_sky_top = psm.sky_top_color
			_haze = psm.sky_horizon_color
	if sun != null:
		_sun_col = sun.light_color
		_sun_dir = sun.global_transform.basis.z.normalized()
		night = sun.light_energy < 0.8 or sun.light_color.b > sun.light_color.r + 0.15
	if night:
		_sky_top = Color(0.012, 0.02, 0.06)
		_haze = Color(0.07, 0.1, 0.2)
		_sun_col = Color(0.75, 0.82, 1.0)
	else:
		# горизонт арены почти серый — воздух делаем голубее, иначе дальние горы выцветают в белое молоко
		_haze = _haze.lerp(_sky_top, 0.45)


func _make_materials() -> void:
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = load(TERRAIN_SHADER)
	_terrain_mat.set_shader_parameter("haze_col", _haze)
	_terrain_mat.set_shader_parameter("haze_k", HAZE_K_NIGHT if night else HAZE_K_DAY)
	_terrain_mat.set_shader_parameter("haze_max", 0.92 if night else 0.76)
	_terrain_mat.set_shader_parameter("sun_dir", _sun_dir)
	_terrain_mat.set_shader_parameter("sun_col", _sun_col)
	_terrain_mat.set_shader_parameter("sun_e", 0.55 if night else 1.15)
	_terrain_mat.set_shader_parameter("amb_sky", _sky_top.lerp(_haze, 0.5) if not night else Color(0.18, 0.24, 0.42))
	_terrain_mat.set_shader_parameter("amb_e", 0.45 if night else 0.62)
	_pine_mesh = _make_pine()
	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_color = Color(0.84, 0.79, 0.72) if not night else Color(0.55, 0.55, 0.62)
	var alb := load(STONE_ALBEDO) as Texture2D
	if alb != null:
		_stone_mat.albedo_texture = alb
		_stone_mat.uv1_triplanar = true
		_stone_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	var nrm := load(STONE_NORMAL) as Texture2D
	if nrm != null:
		_stone_mat.normal_enabled = true
		_stone_mat.normal_texture = nrm
	_stone_mat.roughness = 0.92
	_roof_mat = StandardMaterial3D.new()
	_roof_mat.albedo_color = Color(0.24, 0.3, 0.42)
	_roof_mat.roughness = 0.8
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.albedo_color = Color(1.0, 0.72, 0.38) * (2.2 if night else 1.0)
	_glow_mat.disable_fog = true


func _build_sky() -> void:
	var sm := SphereMesh.new()
	sm.radius = SKY_R
	sm.height = SKY_R * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	var mat := ShaderMaterial.new()
	mat.shader = load(SKY_SHADER)
	mat.set_shader_parameter("top_col", _sky_top)
	mat.set_shader_parameter("hor_col", _haze)
	mat.set_shader_parameter("sun_col", _sun_col)
	mat.set_shader_parameter("sun_dir", _sun_dir)
	mat.set_shader_parameter("night", 1.0 if night else 0.0)
	_sky = _mi(sm, mat, "Sky")
	_sky.extra_cull_margin = 16384.0
	_sky.sorting_offset = -1000.0


## Гряда гор: поле высот nx × nz. Гребень — ridged-шум, огибающая по глубине (sin), цвет по высоте и шуму (лес → скалы → снег).
func _build_ridge(idx: int, r: Dictionary) -> void:
	var zc: float = r["z"]
	var dep: float = r["d"]
	var w: float = r["w"]
	var hmax: float = r["h"]
	var f: float = r["f"]
	var snow: float = r["snow"]
	var nx := 220
	var nz := 18
	var off := float(idx) * 311.0
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for j in nz:
		var t := float(j) / float(nz - 1)   # 0 — сзади, 1 — спереди
		var z := zc - dep * 0.5 + dep * t
		var env := pow(maxf(sin(PI * clampf(t * 1.08, 0.0, 1.0)), 0.0), 0.65)
		for i in nx:
			var x := -w + 2.0 * w * float(i) / float(nx - 1)
			var rn := (_ridge_noise.get_noise_2d((x + off) * f, z * f * 1.6) + 1.0) * 0.5
			var big := (_noise.get_noise_2d((x - off) * f * 0.35, 3.0 + float(idx)) + 1.0) * 0.5
			var hn := clampf(rn * 0.75 + big * 0.55 - 0.15, 0.0, 1.2)
			var y := FLOOR_Y - 1.5 + hmax * env * hn
			pos.append(Vector3(x, y, z))
			var hr := (y - FLOOR_Y) / hmax
			var n2 := _noise.get_noise_2d(x * 0.08, z * 0.08)
			var c := Color(0.17, 0.29, 0.16).lerp(Color(0.24, 0.33, 0.18), clampf(n2 + 0.5, 0.0, 1.0))
			c = c.lerp(Color(0.44, 0.41, 0.38), smoothstep(0.28, 0.55, hr + n2 * 0.12))
			if hr > snow + n2 * 0.08:
				c = c.lerp(Color(0.93, 0.95, 1.0), smoothstep(snow, snow + 0.12, hr + n2 * 0.08))
			col.append(c)
	_add_grid("Ridge%d" % idx, pos, col, nx, nz)


## Дно долины: мягкие холмы, луга и пятна леса; от останцев за ареной до самых дальних гор.
func _build_floor() -> void:
	var nx := 90
	var nz := 40
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for j in nz:
		var t := float(j) / float(nz - 1)
		var z := -620.0 + 600.0 * pow(t, 0.8)
		for i in nx:
			var x := -1100.0 + 2200.0 * float(i) / float(nx - 1)
			var n := _noise.get_noise_2d(x * 0.02, z * 0.02)
			var y := FLOOR_Y + n * 1.6
			pos.append(Vector3(x, y, z))
			var c := Color(0.36, 0.48, 0.22).lerp(Color(0.2, 0.32, 0.17), smoothstep(-0.1, 0.3, n))
			c = c.lerp(Color(0.46, 0.44, 0.3), smoothstep(0.35, 0.6, _noise.get_noise_2d(x * 0.05 + 40.0, z * 0.05)))
			col.append(c)
	_add_grid("Floor", pos, col, nx, nz)


func _build_lake() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(240.0, 90.0)
	var mat := ShaderMaterial.new()
	mat.shader = load(WATER_SHADER)
	mat.set_shader_parameter("haze_col", _haze)
	mat.set_shader_parameter("haze_k", HAZE_K_NIGHT if night else HAZE_K_DAY)
	mat.set_shader_parameter("sky_col", _haze.lerp(_sky_top, 0.3))
	mat.set_shader_parameter("deep", Color(0.02, 0.04, 0.08) if night else Color(0.09, 0.2, 0.26))
	mat.set_shader_parameter("sun_col", _sun_col)
	mat.set_shader_parameter("sun_dir", _sun_dir)
	var lake := _mi(pm, mat, "Lake")
	lake.position = Vector3(25.0, FLOOR_Y + 0.6, -120.0)


## Сосны на дне долины и у подножий: один MultiMesh.
func _build_forest() -> void:
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var tries := 0
	while xf.size() < 1400 and tries < 6000:
		tries += 1
		var z := _rng.randf_range(-260.0, -42.0)
		var x := _rng.randf_range(-420.0, 420.0)
		var lx := (x - 25.0) / 120.0
		var lz := (z + 120.0) / 45.0
		if lx * lx + lz * lz < 1.15:
			continue   # озеро
		var dens := _noise.get_noise_2d(x * 0.025 + 90.0, z * 0.025)
		if dens < -0.05:
			continue   # поляны
		var y := FLOOR_Y + _noise.get_noise_2d(x * 0.02, z * 0.02) * 1.6 - 0.3
		var s := _rng.randf_range(4.0, 9.0) * (1.0 + clampf(-z / 300.0, 0.0, 1.0) * 0.6)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * 0.8, s, s * 0.8)), Vector3(x, y, z)))
		cols.append(Color(1, 1, 1).lerp(Color(0.75, 0.85, 0.7), _rng.randf()))
	_multimesh("Forest", _pine_mesh, xf, cols, _terrain_mat)


## Останец: скала со дна долины до уровня арены, наверху — руина.
func _build_outcrop(o: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Outcrop"
	built.add_child(root)
	var top: float = o["top"]
	var r: float = o["r"]
	root.position = Vector3(o["x"], top, o["z"])
	var m := _rock_column(r, top - FLOOR_Y + 2.0, 0.55)
	var mi := _mi(m, _terrain_mat, "Rock", root)
	mi.position = Vector3.ZERO
	match String(o["ruin"]):
		"arch":
			_arch(root, Vector3(0, 0, 0), r * 0.9)
		"cols":
			_colonnade(root, r * 1.2)
		"wall":
			_wall(root, r * 1.3)
		"tower":
			_tower(root, Vector3.ZERO, 2.2, 11.0, true)
	var n := 2 + _rng.randi() % 3
	var xf: Array[Transform3D] = []
	for k in n:
		var a := _rng.randf() * TAU
		var s := _rng.randf_range(2.2, 4.5)
		xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s * 0.8, s, s * 0.8)),
			Vector3(cos(a), 0.0, sin(a)) * r * _rng.randf_range(0.5, 0.8) + Vector3(0, 0.1, 0)))
	_multimesh("Pines", _pine_mesh, xf, [], _terrain_mat, root)


## Парящий остров NULL: трава сверху, скала снизу конусом, на нём сосны, башня или руина, водопад с кромки.
func _build_island(d: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Island"
	built.add_child(root)
	var p: Vector3 = d["p"]
	var r: float = d["r"]
	root.position = p
	_islands.append(root)
	_island_base.append(p)
	_mi(_island_mesh(r), _terrain_mat, "Rock", root)
	var n: int = d.get("pines", 0)
	var xf: Array[Transform3D] = []
	for k in n:
		var a := _rng.randf() * TAU
		var rr := sqrt(_rng.randf()) * r * 0.78
		var s := _rng.randf_range(0.18, 0.32) * r
		s = minf(s, 7.0)
		var q := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		q.y = _island_top(q.x, q.z, r) - 0.2
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * 0.75, s, s * 0.75)), q))
	if not xf.is_empty():
		_multimesh("Pines", _pine_mesh, xf, [], _terrain_mat, root)
	if d.get("tower", false):
		_tower(root, Vector3(r * 0.25, _island_top(r * 0.25, -r * 0.1, r) - 0.3, -r * 0.1), r * 0.13, r * 0.55, false)
	if d.get("ruin", false):
		_arch(root, Vector3(-r * 0.3, _island_top(-r * 0.3, 0.0, r) - 0.2, 0.0), r * 0.45)
	if d.get("fall", false):
		var qm := QuadMesh.new()
		var fw := r * 0.28
		var fh := r * 2.6
		qm.size = Vector2(fw, fh)
		var mat := ShaderMaterial.new()
		mat.shader = load(FALL_SHADER)
		mat.set_shader_parameter("haze_col", _haze)
		mat.set_shader_parameter("haze_k", HAZE_K_NIGHT if night else HAZE_K_DAY)
		mat.set_shader_parameter("water", Color(0.5, 0.6, 0.8) if night else Color(0.86, 0.93, 1.0))
		var fall := _mi(qm, mat, "Fall", root)
		var ex := r * 0.35
		fall.position = Vector3(ex, -fh * 0.5 + 0.2, r * 0.9)
		mat.render_priority = 1


## Облако обломков между ареной и долиной: камни медленно покачиваются (шейдер, bob).
func _build_debris() -> void:
	var sm := _rock_blob()
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for k in 90:
		var z := _rng.randf_range(-170.0, -30.0)
		var x := _rng.randf_range(-200.0, 200.0)
		var y := _rng.randf_range(4.0, 40.0) + (-z - 30.0) * 0.12
		var s := _rng.randf_range(0.5, 2.6) * (1.0 + (-z) / 120.0)
		var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU))
		xf.append(Transform3D(b.scaled(Vector3(s, s * 0.7, s)), Vector3(x, y, z)))
		cols.append(Color(1, 1, 1).lerp(Color(0.7, 0.65, 0.6), _rng.randf()))
	var mat := _terrain_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter("bob", 0.8)
	_multimesh("Debris", sm, xf, cols, mat)


# ---------------------------------------------------------------- руины

func _tower(parent: Node3D, at: Vector3, radius: float, h: float, broken: bool) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.9
	cm.bottom_radius = radius
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	var body := _mi(cm, _stone_mat, "Tower", parent)
	body.position = at + Vector3(0, h * 0.5, 0)
	if not broken:
		var roof := CylinderMesh.new()
		roof.top_radius = 0.0
		roof.bottom_radius = radius * 1.35
		roof.height = radius * 2.2
		roof.radial_segments = 10
		var rf := _mi(roof, _roof_mat, "Roof", parent)
		rf.position = at + Vector3(0, h + radius * 1.1, 0)
	# окна: днём тёмные, ночью светятся
	var win := QuadMesh.new()
	win.size = Vector2(radius * 0.35, radius * 0.6)
	var wm := _glow_mat if night else _roof_mat
	for k in 3:
		var wy := h * (0.45 + 0.18 * float(k))
		var a := 0.5 - 0.5 * float(k)
		var wi := _mi(win, wm, "Window", parent)
		wi.position = at + Vector3(sin(a) * radius * 0.93, wy, cos(a) * radius * 0.93)
		wi.rotation.y = a


func _arch(parent: Node3D, at: Vector3, span: float) -> void:
	var ph := span * 1.1
	var pw := span * 0.22
	for sx in [-1.0, 1.0]:
		var bm := BoxMesh.new()
		bm.size = Vector3(pw, ph * _rng.randf_range(0.8, 1.0), pw)
		var p := _mi(bm, _stone_mat, "Pier", parent)
		p.position = at + Vector3(sx * span * 0.5, bm.size.y * 0.5, 0)
	var top := BoxMesh.new()
	top.size = Vector3(span * 0.8, pw * 0.6, pw * 0.9)
	var t := _mi(top, _stone_mat, "Lintel", parent)
	t.position = at + Vector3(-span * 0.1, ph * 0.82, 0)
	t.rotation.z = 0.08


func _colonnade(parent: Node3D, span_len: float) -> void:
	var n := 5
	for k in n:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.65
		cm.height = _rng.randf_range(2.0, 7.5) if k % 2 == 0 else _rng.randf_range(1.0, 4.0)
		cm.radial_segments = 8
		var c := _mi(cm, _stone_mat, "Column", parent)
		c.position = Vector3(-span_len * 0.5 + span_len * float(k) / float(n - 1), cm.height * 0.5, _rng.randf_range(-0.6, 0.6))
		c.rotation.z = _rng.randf_range(-0.08, 0.08)
		# база и капитель: без них обломки колонн издали читаются как пни
		var base := BoxMesh.new()
		base.size = Vector3(1.7, 0.45, 1.7)
		_mi(base, _stone_mat, "Base", c).position = Vector3(0, -cm.height * 0.5 + 0.22, 0)
		if k % 2 == 0:
			var cap := BoxMesh.new()
			cap.size = Vector3(1.6, 0.4, 1.6)
			_mi(cap, _stone_mat, "Capital", c).position = Vector3(0, cm.height * 0.5 + 0.2, 0)


func _wall(parent: Node3D, span_len: float) -> void:
	var x := -span_len * 0.5
	while x < span_len * 0.5:
		var w := _rng.randf_range(1.6, 3.2)
		var bm := BoxMesh.new()
		bm.size = Vector3(w, _rng.randf_range(1.5, 5.5), 1.2)
		var b := _mi(bm, _stone_mat, "Wall", parent)
		b.position = Vector3(x + w * 0.5, bm.size.y * 0.5, 0)
		x += w + _rng.randf_range(0.0, 0.8)


# ---------------------------------------------------------------- меши

## Сосна высотой 1: ствол и три яруса хвои (конусы), цвет — в вершинах.
func _make_pine() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cone(st, 0.0, 0.25, 0.05, 0.04, Color(0.3, 0.2, 0.13), 5)
	var tiers := [[0.18, 0.6, 0.34], [0.42, 0.82, 0.26], [0.64, 1.0, 0.17]]
	for t in tiers:
		_cone(st, t[0], t[1], t[2], 0.0, Color(0.13, 0.25, 0.15), 7)
	st.generate_normals()
	return st.commit()


func _cone(st: SurfaceTool, y0: float, y1: float, r0: float, r1: float, c: Color, seg: int) -> void:
	for k in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
		var ct := c.lightened(0.12)
		st.set_color(c)
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.set_color(ct)
		st.add_vertex(t0)
		if r1 > 0.0:
			st.set_color(c)
			st.add_vertex(b1)
			st.set_color(ct)
			st.add_vertex(t1)
			st.add_vertex(t0)
		# донце (снизу ярус не просвечивает)
		var cu := c.darkened(0.35)
		st.set_color(cu)
		st.add_vertex(Vector3(0.0, y0, 0.0))
		st.add_vertex(b1)
		st.add_vertex(b0)


func _island_top(x: float, z: float, r: float) -> float:
	var rho := clampf(Vector2(x, z).length() / r, 0.0, 1.0)
	return r * 0.1 * (1.0 - rho * rho) + _noise.get_noise_2d(x * 0.3, z * 0.3) * r * 0.03


## Меш острова: верх — диск с травой, низ — неровный конус скалы до острия.
func _island_mesh(r: float) -> ArrayMesh:
	var seg := 28
	var rings_top := 5
	var rings_bot := 9
	var depth := r * 1.5
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var rad := PackedFloat32Array()
	var ph := _rng.randf() * 100.0
	for k in seg:
		var a := TAU * float(k) / float(seg)
		rad.append(r * (1.0 + 0.2 * _noise.get_noise_2d(cos(a) * 1.3 + ph, sin(a) * 1.3)))
	# кольца сверху вниз: верх (rings_top), кромка, низ (rings_bot), остриё
	var rows: Array = []
	for j in rings_top + 1:
		var f := float(j) / float(rings_top)
		rows.append({"f": f, "bottom": false})
	for j in range(1, rings_bot + 1):
		rows.append({"f": float(j) / float(rings_bot), "bottom": true})
	var nrow := rows.size()
	for j in nrow:
		var row: Dictionary = rows[j]
		var f: float = row["f"]
		for k in seg:
			var a := TAU * float(k) / float(seg)
			var R: float = rad[k]
			var v: Vector3
			var c: Color
			if not row["bottom"]:
				var rr := R * f
				v = Vector3(cos(a) * rr, 0.0, sin(a) * rr)
				v.y = _island_top(v.x, v.z, r)
				c = Color(0.3, 0.47, 0.2).lerp(Color(0.38, 0.5, 0.24), clampf(_noise.get_noise_2d(v.x * 0.2, v.z * 0.2) + 0.5, 0.0, 1.0))
				if f > 0.85:
					c = c.lerp(Color(0.36, 0.28, 0.19), (f - 0.85) / 0.15)
			else:
				var jag := 1.0 + 0.28 * _noise.get_noise_2d(cos(a) * 2.5 + ph, f * 4.0)
				var rr := R * pow(1.0 - f, 1.25) * jag
				v = Vector3(cos(a) * rr, -depth * pow(f, 0.85) - r * 0.04, sin(a) * rr)
				c = Color(0.47, 0.41, 0.34).lerp(Color(0.27, 0.24, 0.22), f)
				c = c.lerp(Color(0.36, 0.3, 0.22), 0.3 * clampf(_noise.get_noise_2d(v.x * 0.5, v.y * 0.5) + 0.5, 0.0, 1.0))
			pos.append(v)
			col.append(c)
	var idx := PackedInt32Array()
	# центр верха (кольцо f=0 — вырождено, уже точки в центре) и полосы
	for j in nrow - 1:
		for k in seg:
			var k1 := (k + 1) % seg
			var a := j * seg + k
			var b := j * seg + k1
			var c2 := (j + 1) * seg + k
			var d := (j + 1) * seg + k1
			idx.append_array([a, c2, b, b, c2, d])
	# остриё
	var tip := pos.size()
	pos.append(Vector3(0, -depth - r * 0.15, 0))
	col.append(Color(0.24, 0.22, 0.2))
	for k in seg:
		var a := (nrow - 1) * seg + k
		var b := (nrow - 1) * seg + (k + 1) % seg
		idx.append_array([a, tip, b])
	return _mesh(pos, col, idx)


## Скала-столб: неровный цилиндр, сужается кверху, верх — плоская площадка.
func _rock_column(r: float, h: float, taper: float) -> ArrayMesh:
	var seg := 14
	var rows := 10
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var ph := _rng.randf() * 100.0
	for j in rows + 1:
		var f := float(j) / float(rows)   # 0 — низ, 1 — верх
		for k in seg:
			var a := TAU * float(k) / float(seg)
			var jag := 1.0 + 0.22 * _noise.get_noise_2d(cos(a) * 2.0 + ph, f * 5.0 + ph)
			var rr := r * lerpf(1.0 + taper, 1.0, f) * jag
			pos.append(Vector3(cos(a) * rr, -h + h * f, sin(a) * rr))
			var c := Color(0.36, 0.32, 0.28).lerp(Color(0.52, 0.46, 0.38), f)
			if f > 0.92:
				c = Color(0.34, 0.46, 0.22)
			col.append(c)
	var idx := PackedInt32Array()
	for j in rows:
		for k in seg:
			var k1 := (k + 1) % seg
			var a := j * seg + k
			var b := j * seg + k1
			var c2 := (j + 1) * seg + k
			var d := (j + 1) * seg + k1
			idx.append_array([a, b, c2, b, d, c2])
	var cen := pos.size()
	pos.append(Vector3(0, 0.15, 0))
	col.append(Color(0.34, 0.46, 0.22))
	for k in seg:
		idx.append_array([rows * seg + k, rows * seg + (k + 1) % seg, cen])
	return _mesh(pos, col, idx)


## Камень для облака обломков: сплюснутая неровная сфера.
func _rock_blob() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 7
	sm.rings = 4
	sm.radius = 1.0
	sm.height = 2.0
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var col := PackedColorArray()
	for i in v.size():
		var p := v[i]
		v[i] = p * (1.0 + 0.3 * _noise.get_noise_3d(p.x * 1.7, p.y * 1.7, p.z * 1.7))
		col.append(Color(0.5, 0.45, 0.38).lerp(Color(0.33, 0.45, 0.22), smoothstep(0.4, 0.9, p.y)))
	return _mesh(v, col, arr[Mesh.ARRAY_INDEX])


func _add_grid(nm: String, pos: PackedVector3Array, col: PackedColorArray, nx: int, nz: int) -> void:
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	_mi(_mesh(pos, col, idx), _terrain_mat, nm)


## Меш из вершин, цветов и индексов; нормали — сумма нормалей граней (гладко).
func _mesh(pos: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var fnorm := (pos[c] - pos[a]).cross(pos[b] - pos[a])
		nrm[a] += fnorm
		nrm[b] += fnorm
		nrm[c] += fnorm
	for i in nrm.size():
		nrm[i] = nrm[i].normalized() if nrm[i].length_squared() > 0.0 else Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _mi(mesh: Mesh, mat: Material, nm: String, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(parent if parent != null else built).add_child(mi)
	return mi


func _multimesh(nm: String, mesh: Mesh, xf: Array[Transform3D], cols: Array, mat: Material, parent: Node3D = null) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(parent if parent != null else built).add_child(mmi)
	return mmi
