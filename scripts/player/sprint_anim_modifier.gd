extends SkeletonModifier3D

var sprint_blend: float = 0.0
var jump_blend: float = 0.0
var vertical_vel: float = 0.0
var phase: float = 0.0
var has_gun: bool = false
var player_visual: Node3D = null

var idx_spine: int = -1
var idx_ul_l: int = -1
var idx_ll_l: int = -1
var idx_ul_r: int = -1
var idx_ll_r: int = -1
var idx_ua_l: int = -1
var idx_la_l: int = -1
var idx_ua_r: int = -1
var idx_la_r: int = -1

func setup_bones(skel: Skeleton3D) -> void:
	for i in range(skel.get_bone_count()):
		var n := skel.get_bone_name(i).to_lower()
		if n.contains("spine_01"): idx_spine = i
		elif n.contains("upperleg_l") and not n.contains("twist"): idx_ul_l = i
		elif n.contains("lowerleg_l") and not n.contains("twist"): idx_ll_l = i
		elif n.contains("upperleg_r") and not n.contains("twist"): idx_ul_r = i
		elif n.contains("lowerleg_r") and not n.contains("twist"): idx_ll_r = i
		elif n.contains("upperarm_l"): idx_ua_l = i
		elif n.contains("lowerarm_l"): idx_la_l = i
		elif n.contains("upperarm_r"): idx_ua_r = i
		elif n.contains("lowerarm_r"): idx_la_r = i

func _aim_bone_toward(skel: Skeleton3D, b_idx: int, child_idx: int, target_world: Vector3, blend: float) -> void:
	if b_idx == -1 or child_idx == -1 or blend < 0.02:
		return
	var skel_inv := skel.global_transform.basis.inverse()
	var desired_skel := (skel_inv * target_world.normalized()).normalized()
	var p_b := skel.get_bone_global_pose(b_idx)
	var p_c := skel.get_bone_global_pose(child_idx)
	var cur := (p_c.origin - p_b.origin).normalized()
	if cur.length_squared() < 0.001:
		return
	var delta_q := Quaternion.IDENTITY.slerp(Quaternion(cur, desired_skel), blend)
	var p_idx := skel.get_bone_parent(b_idx)
	var p_q := Quaternion.IDENTITY if p_idx < 0 else skel.get_bone_global_pose(p_idx).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(b_idx, p_q.inverse() * (delta_q * p_b.basis.get_rotation_quaternion()))

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var vb := player_visual.global_transform.basis if player_visual != null else Basis.IDENTITY
	var fwd := vb * Vector3(0.0, 0.0, 1.0)
	var left := vb * Vector3(1.0, 0.0, 0.0)
	var down := Vector3(0.0, -1.0, 0.0)
	var up := Vector3(0.0, 1.0, 0.0)

	# 1. Athletic JUMP / AIRBORNE animation (takes priority over sprint!)
	if jump_blend > 0.02:
		var rise := clampf(vertical_vel / 6.0, -1.0, 1.0)
		var leg_l_jump := (down + fwd * (0.75 + rise * 0.25) + up * 0.45).normalized()
		var leg_r_jump := (down - fwd * 0.55 + up * 0.15).normalized()
		_aim_bone_toward(skel, idx_ul_l, idx_ll_l, leg_l_jump, jump_blend)
		_aim_bone_toward(skel, idx_ul_r, idx_ll_r, leg_r_jump, jump_blend)
		var arm_l_jump := (up * 0.35 + left * 0.75 + fwd * 0.35).normalized()
		_aim_bone_toward(skel, idx_ua_l, idx_la_l, arm_l_jump, jump_blend)
		if not has_gun:
			var arm_r_jump := (up * 0.35 - left * 0.75 + fwd * 0.35).normalized()
			_aim_bone_toward(skel, idx_ua_r, idx_la_r, arm_r_jump, jump_blend)
		return

	# 2. Energetic SPRINTING animation
	if sprint_blend > 0.02:
		var s := sin(phase)
		var leg_l_dir := (down + fwd * (s * 0.92)).normalized()
		var leg_r_dir := (down + fwd * (-s * 0.92)).normalized()
		_aim_bone_toward(skel, idx_ul_l, idx_ll_l, leg_l_dir, sprint_blend)
		_aim_bone_toward(skel, idx_ul_r, idx_ll_r, leg_r_dir, sprint_blend)
		var arm_l_dir := (down + fwd * (-s * 0.92)).normalized()
		_aim_bone_toward(skel, idx_ua_l, idx_la_l, arm_l_dir, sprint_blend)
		if not has_gun:
			var arm_r_dir := (down + fwd * (s * 0.92)).normalized()
			_aim_bone_toward(skel, idx_ua_r, idx_la_r, arm_r_dir, sprint_blend)
