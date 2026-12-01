## Проба «вид как на капсуле» (docs/plan-demo/CAPSULE_LOOK.md, 01.12.2026). Капсулы Steam (docs/steam/capsules/) обещают
## глянцевых роботов с лицом-экраном, снятых снизу и сбоку, с контровым светом; игра показывает деревянных манекенов в лоб.
## Три пункта панели «ВИД» (Э), группа «Капсула», с 01.12 по умолчанию ВКЛЮЧЕНЫ (галочкой или Shift+Э — вид как был):
##   cap_cam   — камера боя: снизу (PITCH_DEG) и сбоку (YAW_DEG), лёгкий крен, кадр ближе (CLOSE); у пола наклон уходит, чтобы камера
##               не ныряла под арену (camera_xf). Физика по-прежнему в плоскости XY — меняется только точка съёмки;
##   cap_robot — манекен в «робота»: дерево → глянцевый пластик (крупные части — цвет игрока, кисти/предплечья/голени/стопы — белые),
##               обмотки цвета игрока светятся, шары суставов — тёмный металл, лицо-наклейка → LED-экран атласа выражений
##               во всё лицо (FaceExpr.set_screen). Только материалы на инстансе, формы и массы те же. Тела кита (KitBodies) не трогаются;
##   cap_light — два контровых света за спиной кукол (дети камеры: всегда «из-за кадра»), глубина резкости по дальнему плану,
##               сильнее свечение и контраст окружения. Выкл — всё как было.
## Переключение на лету: узлы слушают Look.changed. Shift+Э (общий рубильник «ВИД») тоже выключает всё.
class_name CapsuleLook
extends Node

const CAM := &"cap_cam"
const ROBOT := &"cap_robot"
const LIGHT := &"cap_light"
const NODE_NAME := "CapsuleLook"

## Камера: наклон вверх (камера ниже цели), поворот вбок, крен — градусы; CLOSE — множитель полувысоты кадра (< 1 — ближе).
const PITCH_DEG := 9.0
const YAW_DEG := 16.0
const ROLL_DEG := 2.5
const CLOSE := 0.7
## Камера не опускается ниже пола арены + этого запаса (м): там наклон плавно уменьшается, вплоть до взгляда сверху.
const CAM_FLOOR_PAD := 1.2

## Цвета пластика.
const WHITE := Color(0.88, 0.9, 0.93)
const JOINT := Color(0.06, 0.065, 0.08)
## Крупные части в цвет игрока; остальные — белые.
const TEAM_PARTS := ["Torso", "Head", "UpperArm", "UpperLeg"]
const GLOW_ENERGY := 2.2

static var _registered := false
static var _robot_cache := {}   # ключ «цвет|роль» → материал (общий у кукол одного цвета)

## Только для узла куклы.
var doll: Node3D
## Прежние override поверхностей хранятся в meta самого меша (ORIG_META), не в узле: перекрашенная копия Shirt живёт, пока жив
## меш, и освобождается после него (если её держит узел, dummy-рендер headless пишет «Parameter "material" is null» при сносе
## куклы — та же ловушка, что в ModularDoll._recolor).
const ORIG_META := &"capsule_orig"
var _touched: Array = []   # меши с ORIG_META
var _own := {}    # материалы только этой куклы (свечение обмоток: BoostFx меняет его на лету)
var _applied := false


static func look() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("Look") if ml != null else null


static func register() -> void:
	var lk := look()
	if lk == null or _registered:
		return
	_registered = true
	lk.call("add", CAM, TranslationServer.translate("Камера снизу и сбоку, ближе"), TranslationServer.translate("Капсула"), true)
	lk.call("add", ROBOT, TranslationServer.translate("Куклы-роботы: глянец, цвет игрока, лицо-экран"), TranslationServer.translate("Капсула"), true)
	lk.call("add", LIGHT, TranslationServer.translate("Контровой свет и глубина резкости"), TranslationServer.translate("Капсула"), true)


## Пункт включён. Без автозагрузки Look — выключен (пробы без дерева).
static func is_on(id: StringName) -> bool:
	var lk := look()
	if lk == null:
		return false
	register()
	return bool(lk.call("on", id))


## Doll._ready: узел-ребёнок куклы (материалы робота, переключение на лету).
static func attach(d: Node3D) -> void:
	register()
	if d.get_node_or_null(NODE_NAME) != null:
		return
	var n := CapsuleLook.new()
	n.name = NODE_NAME
	n.doll = d
	d.add_child(n)


## DynamicCamera._ready: контровой свет и глубина резкости — дети камеры.
static func attach_camera(cam: Camera3D) -> void:
	register()
	if cam.get_node_or_null(NODE_NAME) != null:
		return
	var n := CapsuleLight.new()
	n.name = NODE_NAME
	n.cam = cam
	cam.add_child(n)


func _ready() -> void:
	var lk := look()
	if lk != null:
		lk.connect("changed", _on_changed)
	# после MannequinLook, _recolor и сборки лица (FaceExpr настраивается отложенно)
	_sync.call_deferred()


func _on_changed(id: StringName, _on: bool) -> void:
	if id == ROBOT:
		_sync()


func _sync() -> void:
	if not is_instance_valid(doll):
		return
	var want := is_on(ROBOT)
	if want != _applied:
		_apply(want)
	var fe := doll.get_node_or_null("FaceExpr")
	if fe != null and fe.has_method("set_screen"):
		fe.call("set_screen", want)


func _apply(on: bool) -> void:
	_applied = on
	if not on:
		for mi in _touched:
			if not is_instance_valid(mi) or not (mi as Node).has_meta(ORIG_META):
				continue
			var m := mi as MeshInstance3D
			var list: Array = m.get_meta(ORIG_META)
			for s in list.size():
				m.set_surface_override_material(s, list[s])
			m.remove_meta(ORIG_META)
		_touched.clear()
		return
	var team := _team_colour()
	for mi in _meshes(doll):
		var m := mi as MeshInstance3D
		var part := _part_of(m)
		var saved: Array = []
		var changed := false
		for s in m.mesh.get_surface_count():
			saved.append(m.get_surface_override_material(s))
			var rep := _robot_material(m.get_active_material(s), part, team, _own)
			if rep != null:
				m.set_surface_override_material(s, rep)
				changed = true
		if changed:
			m.set_meta(ORIG_META, saved)
			_touched.append(m)


## Цвет игрока — с перекрашенных обмоток (Shirt*): так же и у команд стычки.
func _team_colour() -> Color:
	for mi in _meshes(doll):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as BaseMaterial3D
			if mat != null and String(mat.resource_name).begins_with("Shirt"):
				return mat.albedo_color
	return Color(0.2, 0.5, 1.0)


## own — материалы только этой куклы: свечение обмоток своё у каждой (BoostFx подсвечивает Shirt* своей куклы на лету).
static func _robot_material(cur: Material, part: String, team: Color, own: Dictionary) -> Material:
	if cur == null:
		return null
	var nm := String(cur.resource_name)
	var role := ""
	if nm.begins_with("Wood_"):
		role = "team" if TEAM_PARTS.any(func(p: String) -> bool: return part.begins_with(p)) else "white"
	elif nm.begins_with("Shirt"):
		role = "glow"
	elif nm.begins_with("Joint") or nm.begins_with("Pin") or nm.begins_with("Steel"):
		role = "joint"
	if role == "":
		return null
	var key := "%s|%s" % [team.to_html(), role]
	var cache := own if role == "glow" else _robot_cache
	if cache.has(key):
		return cache[key]
	var m := StandardMaterial3D.new()
	# свечение остаётся «цветом игрока» (префикс Shirt): краска мастерской его не трогает, BoostFx и _team_colour узнают
	m.resource_name = (Doll.SHIRT_MATERIAL + "_Capsule") if role == "glow" else ("Capsule_" + role)
	match role:
		"team":
			m.albedo_color = team.lerp(Color.WHITE, 0.08)
			m.roughness = 0.22
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.clearcoat_roughness = 0.15
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.6
		"white":
			m.albedo_color = WHITE
			m.roughness = 0.28
			m.clearcoat_enabled = true
			m.clearcoat = 0.5
			m.clearcoat_roughness = 0.2
			m.rim_enabled = true
			m.rim = 0.3
			m.rim_tint = 0.4
		"glow":
			m.albedo_color = team
			m.emission_enabled = true
			m.emission = team
			m.emission_energy_multiplier = GLOW_ENERGY
			m.roughness = 0.4
		"joint":
			m.albedo_color = JOINT
			m.metallic = 0.85
			m.roughness = 0.3
	cache[key] = m
	return m


## Имя части тела меша: ближайший предок-RigidBody3D (Torso, UpperArm_L, …).
static func _part_of(n: Node) -> String:
	var p := n.get_parent()
	while p != null:
		if p is RigidBody3D:
			return String(p.name)
		p = p.get_parent()
	return ""


static func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and String(n.name) != "Face_Expr":
		out.append(n)
	for c in n.get_children():
		if c is CapsuleLook:
			continue
		out.append_array(_meshes(c))
	return out


## Камера пункта cap_cam: базис и позиция по центру кадра на плоскости, расстоянию и нижней границе (пол арены).
## Позиция — центр + ось Z базиса × расстояние, как фронтальная камера, только по дуге вокруг центра.
static func camera_xf(centre: Vector3, dist: float, floor_y: float, roll_basis: Basis) -> Transform3D:
	var pitch := deg_to_rad(PITCH_DEG)
	# камера ниже центра на dist·sin(pitch); у пола — уменьшить наклон (до взгляда сверху, если центр сам у пола)
	var room := centre.y - (floor_y + CAM_FLOOR_PAD)
	var max_pitch := asin(clampf(room / maxf(dist, 0.01), -0.5, 1.0))
	pitch = minf(pitch, max_pitch)
	var b := Basis.from_euler(Vector3(pitch, deg_to_rad(YAW_DEG), deg_to_rad(ROLL_DEG))) * roll_basis
	return Transform3D(b, centre + b.z * dist)
