## Пункт «ВИД» cap_arena (группа «Капсула», docs/plan-demo/ARENA_BACKDROPS.md, 01.12.2026): фон стадиона как на капсуле Steam
## (docs/steam/capsules/) — ночной стадион под куполом NULL вместо ровно освещённой стены трибун. Ставит арена в своём _ready:
## ArenaNight.attach(self, layout). Всё строится при первом включении и прячется при выключении (выкл — кадр как был).
##   • небо: тёмно-синий градиент, звёзды, туманность, шестиугольная сетка купола-мембраны и тёплое зарево у горизонта
##     (night_dome_sky.gdshader, без TIME — считается один раз); фон окружения «цвет» → «небо», источник ambient прежний;
##   • воздух: туман по глубине (FOG_MODE_DEPTH) только за плоскостью боя — трибуны уходят в синюю дымку, бойцы чистые;
##   • иерархия света: лампы трибун (OmniLight Warm_*) и толпа приглушены, сверху по кругу — батареи прожекторов (flood_bank)
##     с лучами в дымке (light_beam); над головами зрителей — огоньки телефонов и вспышки камер (crowd_lights): в DOF — боке;
##   • LAYOUT_SPORT (спорт-зал): задняя стена коробки убрана, за полем — чаша трибун зала NULL со зрителями (из null_hall.tscn:
##     только Stands / Crowd / Structure / Banners и лампы трибун; физика, поле, табло и скрипт зала выкинуты).
class_name ArenaNight
extends Node3D

const ID := &"cap_arena"
const LAYOUT_DOME := "dome"
const LAYOUT_SPORT := "sport"
const NODE_NAME := "ArenaNight"

const NULL_HALL := "res://scenes/arena/null_hall.tscn"
const SKY_SHADER := "res://assets/shaders/night_dome_sky.gdshader"
const LIGHTS_SHADER := "res://assets/shaders/crowd_lights.gdshader"
const BANK_SHADER := "res://assets/shaders/flood_bank.gdshader"
const BEAM_SHADER := "res://assets/shaders/light_beam.gdshader"
## Что берём из зала NULL в чашу спорт-зала.
const BOWL_KEEP := ["Stands", "Crowd", "Structure", "Banners", "Lights"]
## Задняя стена коробки спорт-зала и то, что на ней висело (только вид — физика у зала своя).
const SPORT_HIDE := ["Walls/Back_0", "Walls/Back_1", "Walls/Back_2", "Walls/Back_3", "Walls/BackTop_0", "Walls/BackTop_1",
	"Walls/BackTop_2", "Walls/BackTop_3", "Structure/Banner_L", "Structure/Banner_R", "Structure/Cables_L", "Structure/Cables_R"]

## Туман по глубине: начинается за плоскостью боя (м), полный — дальше; FOG_MAX — сколько дымки у дальнего плана.
const FOG_AFTER := 3.0
const FOG_SPAN := 34.0
const FOG_MAX := 0.72
const FOG_CURVE := 1.3
const FOG_COLOR := Color(0.06, 0.1, 0.22)
## Приглушение: лампы трибун, толпа, общий ambient.
const DIM_WARM := 0.4
const DIM_CROWD := 0.5
const DIM_AMBIENT := 0.8
## Прожекторы: кольцо над верхним ярусом (как трибуны зала NULL — центр в нуле, дуга позади поля).
const BANK_R := 28.5
const BANK_Y := 24.0
const BANK_ARC := [200.0, 340.0]
const BANKS := 7
const BANK_SIZE := Vector2(4.4, 1.5)
const BEAM_INTENSITY := 0.1
## Огоньки: доля зрителей с огоньком, из них доля вспышек камер.
const LIGHTS_SHARE := 0.34
const FLASH_SHARE := 0.12
const LIGHT_COLORS := [Color(1.0, 0.86, 0.62), Color(1.0, 0.78, 0.5), Color(0.95, 0.95, 1.0), Color(0.45, 0.8, 1.0),
	Color(1.0, 0.45, 0.75), Color(1.0, 0.62, 0.3)]

static var _registered := false

var arena: Node3D
var layout := LAYOUT_DOME
var built: Node3D           # всё своё — под этим узлом
var bowl: Node3D            # LAYOUT_SPORT: чаша трибун
var lights_mmi: MultiMeshInstance3D
var banks: Array[MeshInstance3D] = []
var _on := false
var _env: Environment
var _env_prev := {}
var _sky: Sky
var _hidden: Array[Node3D] = []
var _dimmed := {}           # Light3D → исходная энергия
var _crowd_prev := {}       # ShaderMaterial → исходная brightness
var _lights_mat: ShaderMaterial


static func look() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Look") if ml != null else null


static func register() -> void:
	var lk := look()
	if lk == null or _registered:
		return
	_registered = true
	lk.call("add", ID, TranslationServer.translate("Стадион ночью: небо, купол, прожекторы, огни трибун"),
		TranslationServer.translate("Капсула"), true)


static func is_on() -> bool:
	var lk := look()
	if lk == null:
		return false
	register()
	return bool(lk.call("on", ID))


## Арена в _ready: узел-ребёнок арены.
static func attach(host: Node3D, l: String) -> ArenaNight:
	register()
	var n := host.get_node_or_null(NODE_NAME) as ArenaNight
	if n != null:
		return n
	n = ArenaNight.new()
	n.name = NODE_NAME
	n.layout = l
	n.arena = host
	host.add_child(n)
	return n


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var lk := look()
	if lk != null:
		lk.connect("changed", _on_changed)
	_switch.call_deferred(is_on())


func _on_changed(id: StringName, on: bool) -> void:
	if id == ID:
		_switch(on)


func _switch(on: bool) -> void:
	if on == _on or not is_instance_valid(arena):
		return
	_on = on
	if on:
		if built == null:
			_build()
		built.visible = true
		for n in _hidden:
			n.visible = false
		_apply_env()
		_apply_dim()
	else:
		if built != null:
			built.visible = false
		for n in _hidden:
			n.visible = true
		_restore()
	set_process(on)


# ------------------------------------------------------------------ постройка

func _build() -> void:
	built = Node3D.new()
	built.name = "Night"
	add_child(built)
	if layout == LAYOUT_SPORT:
		for p in SPORT_HIDE:
			var n := arena.get_node_or_null(p) as Node3D
			if n != null and n.visible:
				_hidden.append(n)
		_build_bowl()
	# стена за верхним ярусом (панели Structure/Wall_*) закрывала небо: под ночным небом её нет — над трибунами купол
	for root in ([arena] if bowl == null else [bowl]):
		var st := (root as Node).get_node_or_null("Structure")
		if st == null:
			continue
		for c in st.get_children():
			if c is Node3D and String(c.name).begins_with("Wall_") and (c as Node3D).visible:
				_hidden.append(c)
	_build_banks()
	_build_lights()


## Чаша трибун из зала NULL: только вид, без физики и скриптов зала.
func _build_bowl() -> void:
	var ps := load(NULL_HALL) as PackedScene
	if ps == null:
		return
	var hall := ps.instantiate() as Node3D
	hall.set_script(null)
	hall.name = "Bowl"
	for c in hall.get_children():
		if not BOWL_KEEP.has(String(c.name)):
			hall.remove_child(c)
			c.free()
	var lights := hall.get_node_or_null("Lights")
	if lights != null:
		for l in lights.get_children():
			if not (l is OmniLight3D and String(l.name).begins_with("Warm_")):
				lights.remove_child(l)
				l.free()
	for co in hall.find_children("*", "CollisionObject3D", true, false):
		co.get_parent().remove_child(co)
		co.free()
	for mmi in hall.find_children("*", "MultiMeshInstance3D", true, false):
		for g in mmi.get_groups():
			mmi.remove_from_group(g)   # не путать пробы и шоу зала NULL (группа null_hall_crowd)
	bowl = hall
	built.add_child(hall)


func _ring(r: float, deg: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, y, sin(a) * r)


func _build_banks() -> void:
	var qm := QuadMesh.new()
	qm.size = BANK_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load(BANK_SHADER)
	mat.set_shader_parameter("grid", Vector2(6.0, 2.0))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.9
	cone.bottom_radius = 4.2
	cone.height = 1.0
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = load(BEAM_SHADER)
	beam_mat.set_shader_parameter("intensity", BEAM_INTENSITY)
	beam_mat.set_shader_parameter("colour", Color(1.0, 0.88, 0.7))
	var g := Node3D.new()
	g.name = "Banks"
	built.add_child(g)
	for i in range(BANKS):
		var deg: float = lerpf(BANK_ARC[0], BANK_ARC[1], (i + 0.5) / BANKS)
		var p := _ring(BANK_R, deg, BANK_Y)
		var target := Vector3(p.x * 0.25, 2.0, 0.0)
		var mi := MeshInstance3D.new()
		mi.name = "Bank_%d" % i
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
		mi.look_at_from_position(p, target, Vector3.UP)
		mi.rotate_object_local(Vector3.UP, PI)   # квад смотрит своей +Z — к полю
		banks.append(mi)
		# луч: CylinderMesh по оси Y, верх (узкий) у батареи, низ — у поля
		var dir := target - p
		var len := dir.length()
		var beam := MeshInstance3D.new()
		beam.name = "Beam_%d" % i
		beam.mesh = cone
		beam.material_override = beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var y_axis := -dir.normalized()
		var x_axis := y_axis.cross(Vector3.FORWARD).normalized()
		if x_axis.length() < 0.1:
			x_axis = Vector3.RIGHT
		var z_axis := x_axis.cross(y_axis).normalized()
		beam.transform = Transform3D(Basis(x_axis, y_axis * len, z_axis), p + dir * 0.5)
		g.add_child(beam)


## Огоньки над головами части зрителей (все MultiMesh толпы арены или чаши).
func _build_lights() -> void:
	var src: Node = bowl if bowl != null else arena
	var rng := RandomNumberGenerator.new()
	rng.seed = 1201
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var cus: Array[Color] = []
	for n in src.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not mmi.has_method("count"):
			continue
		var base: Transform3D = global_transform.affine_inverse() * mmi.global_transform
		for i in range(mmi.multimesh.instance_count):
			if rng.randf() > LIGHTS_SHARE:
				continue
			var t := mmi.multimesh.get_instance_transform(i)
			var sc := t.basis.get_scale().y
			var p := base * (t.origin + Vector3(rng.randf_range(-0.25, 0.25), (1.05 + rng.randf_range(0.0, 0.45)) * sc * 1.4, 0.0))
			var s := rng.randf_range(0.22, 0.42)
			xfs.append(Transform3D(Basis.from_scale(Vector3.ONE * s), p))
			var flash := rng.randf() < FLASH_SHARE
			cols.append(Color(1.0, 1.0, 1.0) if flash else LIGHT_COLORS[rng.randi() % LIGHT_COLORS.size()])
			cus.append(Color(rng.randf(), rng.randf_range(1.0, 3.5), 0.9 if flash else 0.2, rng.randf_range(0.55, 1.0)))
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
		mm.set_instance_custom_data(i, cus[i])
	_lights_mat = ShaderMaterial.new()
	_lights_mat.shader = load(LIGHTS_SHADER)
	lights_mmi = MultiMeshInstance3D.new()
	lights_mmi.name = "CrowdLights"
	lights_mmi.multimesh = mm
	lights_mmi.material_override = _lights_mat
	lights_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	built.add_child(lights_mmi)


# ------------------------------------------------------------------ окружение и свет

func _find_env() -> Environment:
	for n in arena.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment != null:
			return we.environment
	return null


const ENV_KEYS := ["background_mode", "sky", "ambient_light_source", "fog_enabled", "fog_mode", "fog_density", "fog_light_color",
	"fog_depth_begin", "fog_depth_end", "fog_depth_curve", "fog_sky_affect", "ambient_light_energy"]

func _apply_env() -> void:
	_env = _find_env()
	if _env == null:
		return
	_env_prev.clear()
	for k in ENV_KEYS:
		_env_prev[k] = _env.get(k)
	if _sky == null:
		var sm := ShaderMaterial.new()
		sm.shader = load(SKY_SHADER)
		_sky = Sky.new()
		_sky.sky_material = sm
		_sky.radiance_size = Sky.RADIANCE_SIZE_64
	# ambient: если был «фон» — оставляем цвет фона, чтобы небо не меняло свет кукол
	if _env.ambient_light_source == Environment.AMBIENT_SOURCE_BG:
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.background_mode = Environment.BG_SKY
	_env.sky = _sky
	_env.ambient_light_energy = float(_env_prev["ambient_light_energy"]) * DIM_AMBIENT
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_density = FOG_MAX
	_env.fog_light_color = FOG_COLOR
	_env.fog_depth_curve = FOG_CURVE
	_env.fog_sky_affect = 0.0
	_update_fog()


func _apply_dim() -> void:
	_dimmed.clear()
	var lights := arena.get_node_or_null("Lights")
	if lights != null:
		for l in lights.get_children():
			if l is OmniLight3D and String(l.name).begins_with("Warm_"):
				_dimmed[l] = (l as Light3D).light_energy
				(l as Light3D).light_energy *= DIM_WARM
	if bowl != null:
		var bl := bowl.get_node_or_null("Lights")
		if bl != null:
			for l in bl.get_children():
				_dimmed[l] = (l as Light3D).light_energy
				(l as Light3D).light_energy *= DIM_WARM
	_crowd_prev.clear()
	var src: Array = [arena] if bowl == null else [arena, bowl]
	for root in src:
		for n in (root as Node).find_children("*", "MultiMeshInstance3D", true, false):
			var sm := (n as MultiMeshInstance3D).material_override as ShaderMaterial
			if sm != null and n.has_method("count") and not _crowd_prev.has(sm):
				var b: Variant = sm.get_shader_parameter("brightness")
				var bv := 0.55 if b == null else float(b)
				_crowd_prev[sm] = b
				sm.set_shader_parameter("brightness", bv * DIM_CROWD)


func _restore() -> void:
	if _env != null:
		for k in _env_prev:
			_env.set(k, _env_prev[k])
	_env = null
	_env_prev.clear()
	for l in _dimmed:
		if is_instance_valid(l):
			(l as Light3D).light_energy = float(_dimmed[l])
	_dimmed.clear()
	for sm in _crowd_prev:
		(sm as ShaderMaterial).set_shader_parameter("brightness", _crowd_prev[sm])
	_crowd_prev.clear()


func _update_fog() -> void:
	if _env == null:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var d := 20.0
	if cam != null:
		var fwd := -cam.global_transform.basis.z
		d = cam.global_position.length() if absf(fwd.z) < 0.05 else -cam.global_position.z / fwd.z
		d = maxf(d, 1.0)
	_env.fog_depth_begin = d + FOG_AFTER
	_env.fog_depth_end = d + FOG_AFTER + FOG_SPAN


func _process(_delta: float) -> void:
	if not _on:
		return
	_update_fog()
	if _lights_mat != null and "excitement" in arena:
		_lights_mat.set_shader_parameter("excite", float(arena.get("excitement")))


func _exit_tree() -> void:
	if _on:
		_restore()
