## Параллакс-фон арены из четырёх слоёв листа R18 (docs/refs/R18-a-parallax-layers.jpg, ART_DIRECTION.md §4).
## Текстуры режет tools/parallax_cut.py → assets/textures/parallax/; он же печатает размеры и позиции квадов,
## которые лежат в parallax_background.tscn: Layer4Sky (z −90, непрозрачный, закрывает весь кадр камеры fov 45),
## Layer3Far (z −45), Layer2Mid (z −18, за 3D-постройками арены, линия земли чуть ниже плит), Layer1Fore (z +2.5,
## перед плоскостью боя вдоль нижнего края). Перспективная камера даёт параллакс сама.
##
## Здесь только поведение:
##   • y-смещения слоёв (экспорт) — интегратор совмещает линию земли слоя 2 с плитами арены, не трогая сцену;
##   • необязательный множитель параллакса на слой: 1.0 = чистая перспектива (квад неподвижен в мире),
##     < 1 — слой частично едет за активной камерой и уплывает медленнее, 0 — приклеен к камере.
##     Смещение считается от camera_origin (по умолчанию — позиция камеры в первый кадр).
class_name ParallaxBackground3D
extends Node3D

const LAYER_NAMES := ["Layer4Sky", "Layer3Far", "Layer2Mid", "Layer1Fore"]

@export_group("Смещение слоёв по y, м")
@export var layer4_y_offset := 0.0
@export var layer3_y_offset := 0.0
@export var layer2_y_offset := 0.0
@export var layer1_y_offset := 0.0

@export_group("Множитель параллакса (1 = перспектива)")
@export_range(0.0, 1.5, 0.01) var layer4_scroll := 1.0
@export_range(0.0, 1.5, 0.01) var layer3_scroll := 1.0
@export_range(0.0, 1.5, 0.01) var layer2_scroll := 1.0
@export_range(0.0, 1.5, 0.01) var layer1_scroll := 1.0
## Применять множитель и по вертикали (иначе — только по x).
@export var scroll_vertical := true
## Точка отсчёта камеры для множителей; при нулевом значении берётся позиция камеры в первый кадр.
@export var camera_origin := Vector3.ZERO

var _base: Dictionary = {}   # имя слоя → базовая позиция (из сцены + y-смещение)
var _base_scale: Dictionary = {}   # имя слоя → масштаб из сцены
var _origin_set := false
var _shifted := false   # слои сдвинуты за взглядом наклонной камеры


func _ready() -> void:
	add_to_group(&"parallax_bg")   # CapsuleLight: на рисованном фоне глубина резкости мягче
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # двигается в _process (не в физическом тике) — своя интерполяция физики дала бы запаздывание / дрожь
	for n in LAYER_NAMES:
		var l := get_node_or_null(n) as MeshInstance3D
		if l == null:
			push_warning("ParallaxBackground3D: нет слоя %s" % n)
			continue
		_base[n] = l.position + Vector3(0.0, _y_offset(n), 0.0)
		_base_scale[n] = l.scale
		l.position = _base[n]
	_origin_set = camera_origin != Vector3.ZERO
	if ArenaVista.wants(self):   # долинные слои → пункт «ВИД» cap_vista: настоящая 3D-долина вместо картинок
		ArenaVista.attach(self)


## Слой по имени (Layer4Sky … Layer1Fore) или null.
func layer(n: String) -> MeshInstance3D:
	return get_node_or_null(n) as MeshInstance3D


## Мировая позиция слоя без учёта множителя параллакса.
func base_position(n: String) -> Vector3:
	return _base.get(n, Vector3.ZERO)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var view := _view_tilt(cam)
	if view == Vector2.ZERO and is_equal_approx(layer4_scroll, 1.0) and is_equal_approx(layer3_scroll, 1.0) \
			and is_equal_approx(layer2_scroll, 1.0) and is_equal_approx(layer1_scroll, 1.0):
		if _shifted:   # камера вернулась в лоб — слои на место
			_shifted = false
			for n in _base:
				(get_node(n) as Node3D).position = _base[n]
				(get_node(n) as Node3D).scale = _base_scale[n]
		return
	_shifted = view != Vector2.ZERO
	if not _origin_set:
		camera_origin = cam.global_position
		_origin_set = true
	var d := cam.global_position - camera_origin
	if not scroll_vertical:
		d.y = 0.0
	d.z = 0.0
	for n in LAYER_NAMES:
		var l := get_node_or_null(n) as MeshInstance3D
		if l == null or not _base.has(n):
			continue
		l.position = _base[n] + d * (1.0 - _scroll(n))
		if _shifted:
			_fit_view(n, l, cam)


## Камера не в лоб (пункт «ВИД» cap_cam: снизу и сбоку): взгляд уходит вбок/вверх, и на глубине дальних слоёв кадр уезжает на десятки
## метров и шире кадра в лоб — виден край квада. Возвращает наклон взгляда (dx/dz, dy/dz); у камеры в лоб — ноль (слои не трогаются).
func _view_tilt(cam: Camera3D) -> Vector2:
	var f := -cam.global_transform.basis.z
	if f.z > -0.2:
		return Vector2.ZERO
	var t := Vector2(f.x / -f.z, f.y / -f.z)
	return Vector2.ZERO if t.length() < 0.01 else t


## Слой под наклонную камеру: прямоугольник кадра на глубине слоя (лучи из углов экрана). По x все слои встают по центру этого
## прямоугольника (как у камеры в лоб) и растягиваются только вширь, если кадр шире слоя (с запасом FIT_PAD):
##   • небо — по центру кадра и по y, растяжение равномерное (непрозрачное, закрывает всё);
##   • дальний слой (горы, озеро; полупрозрачный сверху) — нижним краем к низу кадра: горизонт остаётся в нижней части кадра, над
##     ним — небо (раньше слой растягивался на всю высоту кадра, озеро вставало в середину, а неба не было видно; 01.12.2026);
##   • средний слой (руины, башни) — поднимается за взглядом, но линия его земли не выше луча из камеры через край плит
##     (floor_y на z = 0): земля слоя прячется за плитами, руины не тонут в низу кадра.
const FIT_PAD := 1.04
## Средний слой: верх плит арены (мир, м) — линия земли слоя прячется за ними; запас ниже луча, м.
@export var floor_y := 0.0
const MID_TUCK := 0.35

func _fit_view(n: String, l: MeshInstance3D, cam: Camera3D) -> void:
	var z := (global_transform * l.position).z
	var r: Variant = _view_rect(cam, z)
	if r == null:
		return
	var rect := r as Rect2
	var ctr := rect.get_center()
	var sc: Vector3 = _base_scale[n]
	var qm := l.mesh as QuadMesh
	var gs := global_transform.basis.get_scale()
	var w := 0.0
	var h := 0.0
	var k := 1.0
	if qm != null:
		w = qm.size.x * sc.x * gs.x
		h = qm.size.y * sc.y * gs.y
		k = maxf(1.0, rect.size.x * FIT_PAD / maxf(w, 0.01))
	var dy := 0.0
	match n:
		"Layer4Sky":
			if qm != null:
				k = maxf(k, rect.size.y * FIT_PAD / maxf(h, 0.01))
			dy = ctr.y - cam.global_position.y
		"Layer3Far":
			# низ слоя — чуть ниже низа кадра (после растяжения вширь слой растёт от центра)
			var hk := h * k
			var bottom := (global_transform * l.position).y - hk * 0.5
			dy = (rect.position.y - hk * (FIT_PAD - 1.0)) - bottom
		"Layer2Mid":
			var gy: Variant = l.get_meta("ground_y", null)
			var cz := cam.global_position.z
			if gy != null and cz > 0.5 and qm != null:
				var c0: float = _base[n].y - _y_offset(n)   # центр слоя в сцене (в нём записана ground_y)
				var ground := (global_transform * Vector3(0.0, l.position.y + (float(gy) - c0) * sc.y, 0.0)).y
				var cy := cam.global_position.y
				var y_lim := cy + (floor_y - cy) * (cz - z) / cz - MID_TUCK
				dy = clampf(y_lim - ground, 0.0, maxf(ctr.y - cy, 0.0))
	var shift := Vector3(ctr.x - cam.global_position.x, dy, 0.0)
	l.position += global_transform.basis.inverse() * shift
	if qm != null:
		# небо и дальний — растяжение равномерное; у слоёв по плитам — только вширь (линия земли остаётся на месте)
		var uni := n == "Layer4Sky" or n == "Layer3Far"
		sc = Vector3(sc.x * k, sc.y * k if uni else sc.y, sc.z)
	l.scale = sc


## Прямоугольник кадра (мировые x, y) на плоскости z: пересечение лучей из углов экрана. null — луч не доходит до плоскости.
func _view_rect(cam: Camera3D, z: float) -> Variant:
	var vp := get_viewport().get_visible_rect().size
	var o := cam.global_position
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in [Vector2.ZERO, Vector2(vp.x, 0.0), Vector2(0.0, vp.y), vp]:
		var ray := cam.project_ray_normal(p)
		if ray.z > -0.05:
			return null
		var h := o + ray * ((z - o.z) / ray.z)
		lo = lo.min(Vector2(h.x, h.y))
		hi = hi.max(Vector2(h.x, h.y))
	return Rect2(lo, hi - lo)


func _y_offset(n: String) -> float:
	match n:
		"Layer4Sky": return layer4_y_offset
		"Layer3Far": return layer3_y_offset
		"Layer2Mid": return layer2_y_offset
		_: return layer1_y_offset


func _scroll(n: String) -> float:
	match n:
		"Layer4Sky": return layer4_scroll
		"Layer3Far": return layer3_scroll
		"Layer2Mid": return layer2_scroll
		_: return layer1_scroll
