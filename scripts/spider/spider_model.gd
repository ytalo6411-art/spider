class_name SpiderModel
extends Node2D
## Single illustrated body (ceph + abdomen) plus palps. Same art as the preview.

signal built

var body_sprite: Sprite2D
var palps: Array = []
var shadow: Sprite2D
var body_root: Node2D
var ceph_root: Node2D
var abdomen_root: Node2D
var diet_tint: Color = Color(1, 1, 1)
var molt_fresh: float = 0.0
var breathe_t: float = 0.0
var look_yaw: float = 0.0
var palp_t: float = 0.0
var hop_amount: float = 0.0

const BODY_PATH := "res://assets/sprites/body.png"
const PALP_PATH := "res://assets/sprites/palp.png"
const SHADOW_PATH := "res://assets/sprites/shadow.png"
const PIVOT_U := 0.70
const PIVOT_V := 0.50
const BODY_W := 96.0


func _ready() -> void:
	body_root = Node2D.new()
	body_root.name = "Body"
	add_child(body_root)
	ceph_root = body_root
	abdomen_root = body_root
	_make_sprites()
	built.emit()


func _make_sprites() -> void:
	shadow = Sprite2D.new()
	shadow.texture = load(SHADOW_PATH)
	shadow.centered = true
	shadow.modulate = Color(1, 1, 1, 0.4)
	shadow.z_index = -6
	shadow.position = Vector2(-4, 8)
	shadow.scale = Vector2(0.42, 0.32)
	add_child(shadow)

	body_sprite = Sprite2D.new()
	body_sprite.texture = load(BODY_PATH)
	body_sprite.centered = true
	body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body_sprite.z_index = 3
	var tex_w := float(body_sprite.texture.get_width())
	var tex_h := float(body_sprite.texture.get_height())
	var sc := BODY_W / tex_w
	body_sprite.scale = Vector2(sc, sc)
	# Shift so the cephalothorax (right side) sits on the origin.
	body_sprite.offset = Vector2((0.5 - PIVOT_U) * tex_w, (0.5 - PIVOT_V) * tex_h)
	body_root.add_child(body_sprite)

	for s in [-1, 1]:
		var p := Node2D.new()
		p.position = Vector2(18, s * 9)
		body_root.add_child(p)
		var ps := Sprite2D.new()
		ps.texture = load(PALP_PATH)
		ps.centered = true
		ps.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var pw := float(ps.texture.get_width())
		var psc := 14.0 / pw
		ps.scale = Vector2(psc, psc)
		if s < 0:
			ps.flip_v = true
		ps.position = Vector2(8, 0)
		p.add_child(ps)
		p.rotation = s * 0.4
		palps.append(p)


func apply_diet_tint(c: Color) -> void:
	diet_tint = c
	if body_sprite:
		body_sprite.modulate = c


func set_fresh_molt(amount: float) -> void:
	molt_fresh = amount
	var boost := 1.0 + amount * 0.1
	if body_sprite:
		body_sprite.modulate = Color(diet_tint.r * boost, diet_tint.g * boost, diet_tint.b * 0.98, 1)


func set_hop(amount: float) -> void:
	hop_amount = amount


func animate_idle(delta: float, looking: bool, grooming: bool, eating: bool, startled: bool) -> void:
	breathe_t += delta * (1.5 if not startled else 4.2)
	var pulse := 1.0 + sin(breathe_t) * 0.012
	var hop_s := 1.0 + hop_amount * 0.01
	body_root.scale = Vector2(pulse * hop_s, (1.0 + sin(breathe_t * 0.9) * 0.01) * hop_s)
	palp_t += delta * (5.5 if grooming or eating else 2.0)
	for i in palps.size():
		var p: Node2D = palps[i]
		var s := -1.0 if i == 0 else 1.0
		p.rotation = s * (0.32 + sin(palp_t + i) * (0.35 if grooming or eating else 0.08))
	body_root.rotation = lerp_angle(body_root.rotation, look_yaw * 0.35, min(delta * 5.0, 1.0))
	if looking:
		body_root.position.x = lerp(body_root.position.x, 2.0, delta * 4.0)
	else:
		body_root.position.x = lerp(body_root.position.x, 0.0, delta * 3.0)


func look_towards(local_dir: Vector2) -> void:
	look_yaw = clampf(atan2(local_dir.y, local_dir.x), -0.5, 0.5)


func reset_look() -> void:
	look_yaw = 0.0


func spinneret_pulse(t: float) -> void:
	body_root.rotation = sin(t * 5.0) * 0.03


func set_husk_look() -> void:
	apply_diet_tint(Color(0.72, 0.64, 0.52, 0.8))
	if shadow:
		shadow.visible = false


func set_hair_count(_count: int) -> void:
	pass
