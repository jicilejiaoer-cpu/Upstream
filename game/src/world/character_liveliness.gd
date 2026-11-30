class_name CharacterLiveliness
extends Node
## Lightweight procedural eye-blinking controller for MakeHuman hm08 characters.
## Pure 3D helper with zero UI or GameStore dependencies.

const EYELID_BLINK_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform float blink_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lid_color : source_color = vec3(0.84, 0.68, 0.56);
uniform vec3 lash_color : source_color = vec3(0.10, 0.07, 0.06);

void vertex() {
	// Push 0.9mm outward along normal so eyelid shell always passes GLES3 depth test cleanly over the cornea
	VERTEX += NORMAL * 0.0009;
}

void fragment() {
	if (blink_amount <= 0.003) {
		ALPHA = 0.0;
	} else {
		// MakeHuman hm08 eye UV: V in [0.30 (top) .. 0.68 (bottom)]; U in [0..0.5] left eye, [0.5..1.0] right eye
		float u_local = fract(UV.x * 2.0) - 0.5;
		float arch = u_local * u_local * 0.10; // Natural downward-curved palpebral fissure arc!
		float upper_edge = mix(0.25, 0.57, blink_amount) + arch;
		float lower_edge = mix(0.73, 0.55, blink_amount) - arch * 0.5;
		float cov_top = 1.0 - smoothstep(upper_edge - 0.025, upper_edge + 0.018, UV.y);
		float cov_bot = smoothstep(lower_edge - 0.018, lower_edge + 0.025, UV.y);
		float mask = clamp(max(cov_top, cov_bot), 0.0, 1.0);
		// Warm upper-socket fold gradient + crisp dark closed-eyelash line along lid meeting seam
		float top_fold = 1.0 - smoothstep(0.30, 0.46, UV.y);
		vec3 skin_grad = mix(vec3(0.74, 0.54, 0.41), vec3(0.46, 0.30, 0.22), top_fold * 0.78);
		float seam_y = min(upper_edge, 0.56 + arch);
		float lash_band = exp(-pow((UV.y - seam_y) / 0.032, 2.0)) * step(0.05, blink_amount);
		ALBEDO = mix(skin_grad, vec3(0.07, 0.05, 0.04), clamp(lash_band * 0.92, 0.0, 0.94));
		ROUGHNESS = 0.72;
		SPECULAR = 0.12;
		ALPHA = mask;
	}
}
"""

var target_root: Node3D
var _blink_mats: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()
var _next_blink_sec := 2.2
var _blink_timer := -1.0
var _blink_dur := 0.16
var _pending_double := false


static func attach(character_root: Node3D, seed_hint: int = 0) -> CharacterLiveliness:
	if character_root == null:
		return null
	var existing := character_root.get_node_or_null("CharacterLiveliness") as CharacterLiveliness
	if existing != null:
		return existing
	var ctrl := CharacterLiveliness.new()
	ctrl.name = "CharacterLiveliness"
	ctrl.target_root = character_root
	ctrl._rng.seed = int(character_root.get_instance_id()) ^ (seed_hint * 2654435761)
	ctrl._next_blink_sec = ctrl._rng.randf_range(1.4, 3.6)
	character_root.add_child(ctrl)
	return ctrl


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_bind_eye_surfaces.call_deferred()


func trigger_blink_now(duration := 0.17) -> void:
	_blink_timer = 0.0
	_blink_dur = duration


func _bind_eye_surfaces() -> void:
	if target_root == null or not is_instance_valid(target_root):
		return
	var sh := Shader.new()
	sh.code = EYELID_BLINK_SHADER

	for mi: MeshInstance3D in target_root.find_children("*", "MeshInstance3D", true, false):
		var mname := mi.name.to_lower()
		var is_eye_mesh := ("low-poly" in mname or "eye" in mname) and not ("brow" in mname or "lash" in mname)
		if mi.mesh == null:
			continue
		for s_idx in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s_idx)
			if mat == null:
				continue
			var rname := mat.resource_name.to_lower()
			if not is_eye_mesh and not ("low-poly" in rname or "eyes" in rname):
				continue
			var dup_mat := mat.duplicate() as BaseMaterial3D
			if dup_mat == null:
				continue
			var bmat := ShaderMaterial.new()
			bmat.shader = sh
			bmat.set_shader_parameter("blink_amount", 0.0)
			dup_mat.next_pass = bmat
			mi.set_surface_override_material(s_idx, dup_mat)
			_blink_mats.append(bmat)


func _process(delta: float) -> void:
	if _blink_mats.is_empty():
		return
	if EntryPreferences.reduced_motion:
		if _blink_timer >= 0.0:
			set_blink_amount(0.0)
			_blink_timer = -1.0
			_pending_double = false
		return
	if _blink_timer >= 0.0:
		_blink_timer += delta
		var u := clampf(_blink_timer / _blink_dur, 0.0, 1.0)
		var amt := sin(u / 0.38 * PI * 0.5) if u < 0.38 else cos((u - 0.38) / 0.62 * PI * 0.5)
		set_blink_amount(clampf(amt, 0.0, 1.0))
		if u >= 1.0:
			_blink_timer = -1.0
			set_blink_amount(0.0)
			if _pending_double:
				_pending_double = false
				_next_blink_sec = _rng.randf_range(0.14, 0.22)
			else:
				_next_blink_sec = _rng.randf_range(2.8, 5.2)
	else:
		_next_blink_sec -= delta
		if _next_blink_sec <= 0.0:
			_blink_timer = 0.0
			_blink_dur = _rng.randf_range(0.15, 0.19)
			_pending_double = (_rng.randf() < 0.22)


func set_blink_amount(val: float) -> void:
	for bm: ShaderMaterial in _blink_mats:
		if bm != null:
			bm.set_shader_parameter("blink_amount", val)
