extends SkeletonModifier3D
class_name GunAimModifier

var upper_arm: int
var forearm: int
var support_upper: int = -1
var support_fore: int = -1
var support_hand: int = -1
var hand: int
var hand_rest_basis := Basis.IDENTITY
var side := 1.0
var pose_blend: float = 0.0
var is_aiming: bool = false
var is_rifle: bool = false
var aim_elevation: float = 0.0
var recoil: float = 0.0


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or pose_blend < 0.001:
		return

	var shoulder_pos := skel.get_bone_global_pose(upper_arm).origin
	var upper_length := skel.get_bone_rest(forearm).origin.length()
	var lower_length := skel.get_bone_rest(hand).origin.length()
	var wrist_offset := Vector3(side * 0.07, -0.31, 0.26)
	var pitch := -0.27
	if is_rifle:
		wrist_offset = Vector3(side * 0.03, -0.23, 0.31)
		pitch = -0.22
	if is_aiming:
		wrist_offset = Vector3(side * 0.045, -0.075 + aim_elevation * 0.35, 0.44)
		pitch = aim_elevation
	wrist_offset.z -= recoil * 0.025
	pitch += recoil * 0.12

	# Keep the wrist within the measured arm reach, with the elbow pointing down and out.
	var along := wrist_offset.normalized()
	var reach := clampf(wrist_offset.length(), absf(upper_length - lower_length) + 0.001,
		upper_length + lower_length - 0.002)
	var elbow_pole := Vector3(side * 0.72, -1.0, 0.0)
	var bend := (elbow_pole - along * elbow_pole.dot(along)).normalized()
	var elbow_distance := (upper_length * upper_length - lower_length * lower_length + reach * reach) / (2.0 * reach)
	var elbow_height := sqrt(maxf(0.0, upper_length * upper_length - elbow_distance * elbow_distance))
	var elbow := shoulder_pos + along * elbow_distance + bend * elbow_height
	var wrist := shoulder_pos + along * reach
	_point_bone(skel, upper_arm, forearm, elbow)
	_point_bone(skel, forearm, hand, wrist)

	var direction := Vector3(0.0, pitch, 1.0).normalized()
	var firearm_basis := Basis.looking_at(direction, Vector3.UP, true)
	_set_rotation(skel, hand, (firearm_basis * hand_rest_basis).get_rotation_quaternion())
	if is_rifle and support_upper>=0 and support_fore>=0 and support_hand>=0:
		var shoulder := skel.get_bone_global_pose(support_upper).origin
		var target := wrist+direction*0.26+Vector3(-side*0.04,-0.035,0)
		var upper := skel.get_bone_rest(support_fore).origin.length()
		var lower := skel.get_bone_rest(support_hand).origin.length()
		var axis := (target-shoulder).normalized()
		var distance := clampf(shoulder.distance_to(target),absf(upper-lower)+0.001,upper+lower-0.002)
		var pole := Vector3(-side*0.7,-1.0,0)
		var bend_direction := (pole-axis*pole.dot(axis)).normalized()
		var along_distance := (upper*upper-lower*lower+distance*distance)/(2*distance)
		var elbow_target := shoulder+axis*along_distance+bend_direction*sqrt(maxf(0,upper*upper-along_distance*along_distance))
		_point_bone(skel,support_upper,support_fore,elbow_target)
		_point_bone(skel,support_fore,support_hand,shoulder+axis*distance)


func _point_bone(skel: Skeleton3D, index: int, child: int, target: Vector3) -> void:
	var pose := skel.get_bone_global_pose(index)
	var current := (skel.get_bone_global_pose(child).origin - pose.origin).normalized()
	var desired := (target - pose.origin).normalized()
	var correction := Quaternion(current, desired)
	_set_rotation(skel, index, correction * pose.basis.orthonormalized().get_rotation_quaternion())


func _set_rotation(skel: Skeleton3D, bone: int, desired: Quaternion) -> void:
	var parent_basis := skel.get_bone_global_pose(skel.get_bone_parent(bone)).basis.orthonormalized()
	var local := parent_basis.get_rotation_quaternion().inverse() * desired
	var blended_rot := skel.get_bone_pose_rotation(bone).slerp(local, pose_blend)
	skel.set_bone_pose_rotation(bone, blended_rot.normalized())
