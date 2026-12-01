## Пункт «ВИД» cap_light (группа «Капсула», scripts/look/capsule_look.gd): узел-ребёнок камеры боя.
##   • два контровых DirectionalLight3D (дети узла, значит камеры): светят из-за кукол навстречу камере сверху-слева тёплым и
##     сверху-справа холодным — по силуэту кукол идёт светлый край, как на капсуле; без теней;
##   • глубина резкости: дальний план (трибуны, стены) размыт, плоскость боя резкая — дистанция по текущему положению камеры;
##   • окружение: свечение и контраст сильнее, насыщенность чуть выше. Исходные значения возвращаются при выключении.
class_name CapsuleLight
extends Node3D

const RIM_WARM := Color(1.0, 0.72, 0.42)
const RIM_COOL := Color(0.5, 0.72, 1.0)
const RIM_ENERGY := 2.6
## Глубина резкости: размытие начинается на столько метров дальше плоскости боя, переход и сила.
const DOF_AFTER := 4.0
const DOF_TRANSITION := 10.0
const DOF_AMOUNT := 0.09
## Рисованный фон (ParallaxBackground3D, группа parallax_bg: Полигон, Руины, Свалка): картина и так мягкая, полное размытие
## превращало её в мыло — размытие слабее и начинается дальше (ARENA_BACKDROPS.md, 01.12.2026).
const DOF_PAINTED_AFTER := 10.0
const DOF_PAINTED_TRANSITION := 22.0
const DOF_PAINTED_AMOUNT := 0.05
const GLOW_INTENSITY := 1.1
const GLOW_BLOOM := 0.12
const CONTRAST := 1.12
const SATURATION := 1.15

var cam: Camera3D
var _rims: Array[DirectionalLight3D] = []
var _attr: CameraAttributesPractical
var _attr_prev: CameraAttributes
var _env: Environment
var _env_prev := {}
var _on := false


func _ready() -> void:
	var lk := CapsuleLook.look()
	if lk != null:
		lk.connect("changed", _on_changed)
	_switch.call_deferred(CapsuleLook.is_on(CapsuleLook.LIGHT))


func _on_changed(id: StringName, on: bool) -> void:
	if id == CapsuleLook.LIGHT:
		_switch(on)


func _switch(on: bool) -> void:
	if on == _on or not is_instance_valid(cam):
		return
	_on = on
	if on:
		_rims = [_rim("RimWarm", Vector3(-48.0, 160.0, 0.0), RIM_WARM), _rim("RimCool", Vector3(-40.0, 205.0, 0.0), RIM_COOL)]
		_attr_prev = cam.attributes
		_attr = CameraAttributesPractical.new()
		_attr.dof_blur_far_enabled = true
		_attr.dof_blur_far_transition = DOF_TRANSITION
		_attr.dof_blur_amount = DOF_AMOUNT
		cam.attributes = _attr
		_env = _find_env()
		if _env != null:
			_env_prev = {"glow_enabled": _env.glow_enabled, "glow_intensity": _env.glow_intensity, "glow_bloom": _env.glow_bloom,
				"adjustment_enabled": _env.adjustment_enabled, "adjustment_contrast": _env.adjustment_contrast,
				"adjustment_saturation": _env.adjustment_saturation}
			_env.glow_enabled = true
			_env.glow_intensity = GLOW_INTENSITY
			_env.glow_bloom = GLOW_BLOOM
			_env.adjustment_enabled = true
			_env.adjustment_contrast = CONTRAST
			_env.adjustment_saturation = SATURATION
	else:
		for r in _rims:
			if is_instance_valid(r):
				r.queue_free()
		_rims.clear()
		if cam.attributes == _attr:
			cam.attributes = _attr_prev
		_attr = null
		if _env != null:
			for k in _env_prev:
				_env.set(k, _env_prev[k])
		_env = null
		_env_prev.clear()


## Свет в кадре камеры: rotation_degrees.y ≈ 180 — светит в сторону камеры (+Z камеры), x < 0 — сверху вниз.
func _rim(nm: String, rot: Vector3, col: Color) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = nm
	l.rotation_degrees = rot
	l.light_color = col
	l.light_energy = RIM_ENERGY
	l.light_specular = 1.5
	l.shadow_enabled = false
	add_child(l)
	return l


func _find_env() -> Environment:
	var tree := get_tree()
	if tree == null:
		return null
	for n in tree.root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment != null and we.is_inside_tree():
			return we.environment
	return cam.environment


func _process(_delta: float) -> void:
	if not _on or _attr == null or not is_instance_valid(cam):
		return
	# расстояние вдоль взгляда до плоскости боя z = 0
	var fwd := -cam.global_transform.basis.z
	var d := cam.global_position.length() if absf(fwd.z) < 0.05 else -cam.global_position.z / fwd.z
	var painted := get_tree().get_first_node_in_group(&"parallax_bg") != null
	_attr.dof_blur_far_distance = maxf(d, 1.0) + (DOF_PAINTED_AFTER if painted else DOF_AFTER)
	_attr.dof_blur_far_transition = DOF_PAINTED_TRANSITION if painted else DOF_TRANSITION
	_attr.dof_blur_amount = DOF_PAINTED_AMOUNT if painted else DOF_AMOUNT
