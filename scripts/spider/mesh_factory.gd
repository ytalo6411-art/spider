class_name MeshFactory
extends RefCounted
## Procedural organic meshes for Umbra minuta. All original geometry.


static func ellipsoid(rx: float, ry: float, rz: float, rings: int = 18, segs: int = 24, noise_amp: float = 0.0, noise_seed: int = 1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rings):
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		var th0 := v0 * PI
		var th1 := v1 * PI
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var ph0 := u0 * TAU
			var ph1 := u1 * TAU
			var p00 := _ell_point(rx, ry, rz, th0, ph0, noise_amp, noise_seed)
			var p10 := _ell_point(rx, ry, rz, th0, ph1, noise_amp, noise_seed)
			var p01 := _ell_point(rx, ry, rz, th1, ph0, noise_amp, noise_seed)
			var p11 := _ell_point(rx, ry, rz, th1, ph1, noise_amp, noise_seed)
			_tri(st, p00, p01, p11, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), rx, ry, rz)
			_tri(st, p00, p11, p10, Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), rx, ry, rz)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func tapered_cylinder(r0: float, r1: float, length: float, segs: int = 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Along -Z so Node3D.look_at() aligns the limb toward the next joint.
	for s in range(segs):
		var u0 := float(s) / float(segs)
		var u1 := float(s + 1) / float(segs)
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, 0.0)
		var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, 0.0)
		var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, -length)
		var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, -length)
		_tri_n(st, p00, p01, p11, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))
		_tri_n(st, p00, p11, p10, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0))
	# end caps
	var c0 := Vector3.ZERO
	var c1 := Vector3(0, 0, -length)
	for s in range(segs):
		var a0 := float(s) / float(segs) * TAU
		var a1 := float(s + 1) / float(segs) * TAU
		var q0 := Vector3(cos(a0) * r0, sin(a0) * r0, 0.0)
		var q1 := Vector3(cos(a1) * r0, sin(a1) * r0, 0.0)
		_tri_n(st, c0, q1, q0, Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(0.5, 1.0))
		var w0 := Vector3(cos(a0) * r1, sin(a0) * r1, -length)
		var w1 := Vector3(cos(a1) * r1, sin(a1) * r1, -length)
		_tri_n(st, c1, w0, w1, Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(0.5, 1.0))
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func cone(radius: float, length: float, segs: int = 5) -> ArrayMesh:
	return tapered_cylinder(radius, 0.02, length, segs)


static func sphere(radius: float, rings: int = 10, segs: int = 14) -> ArrayMesh:
	return ellipsoid(radius, radius, radius, rings, segs, 0.0, 0)


static func _ell_point(rx: float, ry: float, rz: float, theta: float, phi: float, noise_amp: float, noise_seed: int) -> Vector3:
	var x := rx * sin(theta) * cos(phi)
	var y := ry * sin(theta) * sin(phi)
	var z := rz * cos(theta)
	var p := Vector3(x, y, z)
	if noise_amp > 0.001:
		var n := _hash3(p * 0.37 + Vector3(noise_seed, noise_seed * 0.2, 2.1))
		p += p.normalized() * ((n - 0.5) * 2.0 * noise_amp)
	return p


static func _ell_normal(rx: float, ry: float, rz: float, p: Vector3) -> Vector3:
	var n := Vector3(p.x / max(rx * rx, 0.001), p.y / max(ry * ry, 0.001), p.z / max(rz * rz, 0.001))
	if n.length_squared() < 0.0001:
		return Vector3(0, 0, 1)
	return n.normalized()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, rx: float, ry: float, rz: float) -> void:
	st.set_normal(_ell_normal(rx, ry, rz, a))
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(_ell_normal(rx, ry, rz, b))
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(_ell_normal(rx, ry, rz, c))
	st.set_uv(uc)
	st.add_vertex(c)


static func _tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		n = Vector3(0, 0, 1)
	else:
		n = n.normalized()
	st.set_normal(n)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uc)
	st.add_vertex(c)


static func _hash3(p: Vector3) -> float:
	var n := sin(p.dot(Vector3(127.1, 311.7, 74.7))) * 43758.5453
	return n - floor(n)


static func make_chitin_material(albedo_path: String, rough_path: String, normal_path: String, tint: Color = Color.WHITE, iridescence: Color = Color(0.14, 0.24, 0.18)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/spider_chitin.gdshader")
	mat.set_shader_parameter("albedo_tex", load(albedo_path))
	mat.set_shader_parameter("rough_tex", load(rough_path))
	mat.set_shader_parameter("normal_tex", load(normal_path))
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("iridescence", Vector3(iridescence.r, iridescence.g, iridescence.b))
	return mat


static func make_unshaded(color: Color, roughness: float = 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.05
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func make_eye_material(albedo: Color, shine: float = 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 1.0 - shine
	m.metallic = 0.15
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.4
	return m
