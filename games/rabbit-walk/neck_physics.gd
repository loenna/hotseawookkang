extends Node3D

# Simulate in the torso's moving frame. Acceleration enters once, as impulse.
# The head is a balance proxy, not an extra obstacle for the hands or crate.
const RADIUS := 0.32
const ARM := 0.40
const FREQUENCY := 10.5
const DAMPING := 4.6
var mass_head := RigidBody3D.new()
var offset := Vector3.ZERO
var rate := Vector3.ZERO
var braking := 0.0

func _ready() -> void:
	var pivot := StaticBody3D.new()
	pivot.collision_layer = 0
	pivot.collision_mask = 0
	add_child(pivot)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	mass_head.add_child(shape)
	mass_head.position = Vector3.UP*ARM
	mass_head.mass = 1.0
	mass_head.gravity_scale = 0.0
	mass_head.collision_layer = 0
	mass_head.collision_mask = 0
	mass_head.can_sleep = false
	mass_head.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	mass_head.angular_damp = 0.0
	add_child(mass_head)
	var joint := ConeTwistJoint3D.new()
	joint.rotation.z = PI/2
	joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, 0.84)
	joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.50)
	add_child(joint)
	joint.node_a = joint.get_path_to(pivot)
	joint.node_b = joint.get_path_to(mass_head)

func step(dt: float, acc: Vector3, target: Vector3, speed: float, strength: float) -> void:
	var axes := mass_head.basis.orthonormalized()
	var w := mass_head.angular_velocity
	var inertia := mass_head.mass*(ARM*ARM+0.4*RADIUS*RADIUS)
	# Restore the actual up axis, with separate twist control around the neck.
	var desired := Basis.from_euler(target)
	var axis := axes.y.cross(desired.y)
	var swing := Vector3(w.x,0,w.z)
	var torque := (axis*FREQUENCY*FREQUENCY-swing*DAMPING)*inertia
	torque.z -= w.z*inertia*2.6
	var twist := angle_difference(axes.get_euler().y,target.y)
	torque.y = (twist*210.0-w.y*19.0)*mass_head.mass*0.4*RADIUS*RADIUS
	mass_head.apply_torque(torque)
	# Integrate acceleration over the physics tick. Retain part of the lost
	# forward momentum until the feet plant, so a run ends with a deeper nod.
	var dv := acc*dt
	var stop := maxf(0,-dv.z)
	braking = minf(braking+stop,6.0) if stop>0.001 else braking*exp(-18.0*dt)
	var impulse := -dv*Vector3(0.37,0,0.48)
	if speed < 0.12 and braking > 0.05:
		impulse.z += braking*0.61
		braking = 0.0
	mass_head.apply_central_impulse(impulse*mass_head.mass)
	offset = axes.get_euler()*strength
	offset.x = clampf(offset.x,-0.49,0.79)
	offset.y = clampf(offset.y,-0.48,0.48)
	offset.z = clampf(offset.z,-0.44,0.44)
	rate = w.limit_length(6.0)*strength
