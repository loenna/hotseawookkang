extends Node3D

# World-space simulation, independent of the visible skeleton. The shoulder
# follows the animated clavicle. Each other bone owns one dynamic capsule.
const PARTS := ["UpperArm", "Arm", "Hand"]
const MASSES := [0.23, 0.17, 0.14]
const RADII := [0.115, 0.128, 0.14]
var rig: Skeleton3D
var anchor := AnimatableBody3D.new()
var links: Array[RigidBody3D] = []
var bones: Array[int] = []
var offsets: Array[Basis] = []
var targets: Array[Basis] = []
var centers: Array[Vector3] = []
var lengths: Array[float] = []
var shoulder: int
var side: float

func _world(i: int) -> Transform3D:
	return (rig.global_transform * rig.get_bone_global_pose(i)).orthonormalized()

func setup(skeleton: Skeleton3D, suffix: String) -> void:
	rig = skeleton
	side = 1.0 if suffix == "_L" else -1.0
	for part in PARTS:
		bones.append(rig.find_bone(part + suffix))
	shoulder = rig.get_bone_parent(bones[0])
	anchor.sync_to_physics = true
	anchor.collision_layer = 0
	anchor.collision_mask = 0
	anchor.transform = Transform3D(_world(shoulder).basis, _world(bones[0]).origin)
	add_child(anchor)
	var parent: PhysicsBody3D = anchor
	for j in 3:
		var start := _world(bones[j])
		var tip := _world(bones[j+1] if j < 2 else rig.find_bone("Finger_M2" + suffix)).origin
		var direction := tip - start.origin
		var align := Basis(Quaternion(Vector3.DOWN, direction.normalized()))
		lengths.append(direction.length())
		offsets.append(start.basis.inverse() * align)
		targets.append(align)
		var link := RigidBody3D.new()
		link.name = PARTS[j]
		link.mass = MASSES[j]
		link.angular_damp = 2.1
		link.can_sleep = false
		link.collision_layer = 2
		link.collision_mask = 1
		link.max_contacts_reported = 4
		link.physics_material_override = PhysicsMaterial.new()
		link.physics_material_override.friction = 0.25
		var collider := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = RADII[j]
		shape.height = maxf(2.0*shape.radius, direction.length() + (0.16 if j == 2 else 0.035))
		if j == 2: collider.position.y = -0.08
		collider.shape = shape
		link.add_child(collider)
		add_child(link)
		link.global_transform = Transform3D(align, start.origin + direction*0.5)
		centers.append(link.position)
		links.append(link)
		var joint: Joint3D
		var axes: Basis
		if j == 1:
			var hinge := HingeJoint3D.new()
			hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -1.38)
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 0.28)
			axes = Basis(Vector3.UP, PI/2)
			joint = hinge
		else:
			var cone := ConeTwistJoint3D.new()
			cone.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, 1.29 if j == 0 else 0.59)
			cone.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.55 if j == 0 else 0.40)
			axes = align * Basis(Vector3.BACK, -PI/2)
			joint = cone
		add_child(joint)
		joint.global_transform = Transform3D(axes, start.origin)
		joint.node_a = joint.get_path_to(parent)
		joint.node_b = joint.get_path_to(link)
		parent = link

func simulate(weight: float, dt: float) -> void:
	var base := _world(shoulder).basis
	anchor.global_transform = Transform3D(base, _world(bones[0]).origin)
	# Read all targets before mixing any parent rotations into the pose.
	for j in 3:
		var link := links[j]
		var frame := _world(bones[j])
		var target := frame.basis * offsets[j]
		var center := frame.origin - target.y * lengths[j] * 0.5
		var speed := ((center-centers[j])/dt).limit_length(6.0)
		centers[j] = center
		# A light drive lets the hand trail and swing past the target on braking.
		var pull := (center-link.position)*80.0 + (speed*0.33-link.linear_velocity)*7.4
		var outward := rig.global_basis.x*side
		var reach := (link.position-anchor.global_position).dot(outward)
		var clearance := 0.045+0.040*j
		pull += outward*(maxf(0.0,clearance-reach)*325.0+minf(speed.length(),3.0)*(1.6+1.05*j))
		pull += rig.global_basis.z*speed.dot(rig.global_basis.z)*3.2
		link.apply_central_force(pull.limit_length(85.0)*link.mass)
		var delta_q := (target * link.global_basis.inverse()).get_rotation_quaternion()
		if delta_q.w < 0: delta_q = -delta_q
		var error := delta_q.get_axis() * delta_q.get_angle()
		var feed := (target * targets[j].inverse()).get_rotation_quaternion()
		var velocity := (feed.get_axis() * feed.get_angle() / dt).limit_length(12)
		targets[j] = target
		# Limited muscle torque lets gravity and impacts override the walk.
		var gain: float = [0.53, 0.25, 0.105][j]
		var torque := (error + (velocity*0.28-link.angular_velocity)*0.052)*gain
		link.apply_torque(torque.limit_length(gain*1.35))
	for j in 3:
		var physical := links[j].global_basis * offsets[j].inverse()
		var local := (base.inverse() * physical).orthonormalized().get_rotation_quaternion()
		var pose := rig.get_bone_pose_rotation(bones[j])
		rig.set_bone_pose_rotation(bones[j], pose.slerp(local, weight))
		base = physical
