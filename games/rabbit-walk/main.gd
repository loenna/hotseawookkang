extends Node3D

const ArmChain = preload("res://arm_chain.gd")
@export_range(0.0,1.0,0.01) var arm_physics_weight := 0.78
@export_range(0.0,1.5,0.05) var head_inertia := 1.0
@export_range(0.0,1.5,0.05) var ear_inertia := 1.0
var chains: Array[ArmChain] = []

const WALK: Animation = preload("res://dwarf_walk.res")
const RUN: Animation = preload("res://standard_run.res")
const SPEED := 1.30
const RUN_SPEED := 6.0
const RUN_CLIP_SPEED := 3.0
var running := 0.0
var target_speed := SPEED
var run_tracks: Array[int] = []
var walk_ids: Array[int] = []
var idle: Array[Quaternion] = []
const BOX_START := Vector3(0.82,0.64,-4.5)
class Walker extends RigidBody3D:
	var drive: Callable

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		drive.call(state)

var body := Walker.new()
var crate: RigidBody3D
var wish := Vector3.ZERO
var turn := 0.0
var rabbit := preload("res://rabbit.glb").instantiate() as Node3D
var rig: Skeleton3D
var ids := {}
var frames := {}
var borders: Array[Node3D] = []
var camera := Camera3D.new()
var yaw := -0.18
var pitch := 0.27
var zoom := 6.25
var focus := Vector3(0,1.17,0)
var clock := 0.0
var cycle := 0.0
var walking := 0.0
var lean := Vector2.ZERO
var lean_rate := Vector2.ZERO
var neck := preload("res://neck_physics.gd").new()
var ear := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var ear_v := ear.duplicate()
var hip_speed := 0.0
var hip_height := 0.0
var last_vel := Vector3.ZERO
var mats := {}

func _ready() -> void:
	_garden()
	_arena()
	body.lock_rotation = true
	body.can_sleep = false
	body.max_contacts_reported = 8
	body.mass = 3
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.0
	body.drive = _drive
	add_child(body)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.94
	shape.shape = capsule
	shape.position.y = 0.97
	body.add_child(shape)
	body.add_child(rabbit)
	rig = rabbit.find_children("*","Skeleton3D")[0]
	var skin := rig.get_child(0) as MeshInstance3D
	for i in skin.mesh.get_surface_count():
		var mat := skin.mesh.surface_get_material(i) as StandardMaterial3D
		mat.albedo_color = Color({"Cream":"fff3da","Cocoa":"432833","Pink":"ff928c"}[mat.resource_name])
		mat.roughness = 0.83
	for i in rig.get_bone_count():
		var key := rig.get_bone_name(i)
		ids[key] = i
		frames[key] = rig.get_bone_global_rest(i).basis.orthonormalized()
	var face := BoneAttachment3D.new()
	rig.add_child(face)
	face.bone_name = "Head"
	var inv := rig.get_bone_global_rest(ids["Head"]).affine_inverse()
	var nose := _prop(Vector3.ZERO,Vector3(0.116,0.084,0.077),"c85555",1)
	nose.reparent(face,false)
	nose.transform = inv*Transform3D(Basis.from_scale(nose.scale),Vector3(0,1.581,0.478))
	for side: float in [-1,1]:
		var glint := _prop(Vector3.ZERO,Vector3.ONE*0.033,"ffffff",1)
		glint.reparent(face,false)
		glint.transform = inv*Transform3D(Basis.from_scale(glint.scale),Vector3(0.144*side-0.016,1.65,0.418))
	add_child(camera)
	camera.fov = 39
	camera.current = true
	_camera()
	for side: float in [-1.0,1.0]:
		var suffix := "_L" if side>0 else "_R"
		_bend("Shoulder"+suffix,0,0,-side*0.105)
		_bend("UpperArm"+suffix,0.11,0,-side*0.59)
		_bend("Arm"+suffix,-0.31,0,-side*0.075)
		_bend("Hand"+suffix,0.065,0,-side*0.044)
	for track in WALK.get_track_count():
		var id := rig.find_bone(WALK.track_get_path(track).get_subname(0))
		walk_ids.append(id)
		var run_track := RUN.find_track(WALK.track_get_path(track),WALK.track_get_type(track))
		assert(run_track >= 0)
		run_tracks.append(run_track)
		idle.append(rig.get_bone_pose_rotation(id))
	add_child(neck)
	_pose(0.0)
	for suffix in ["_L", "_R"]:
		var chain := ArmChain.new()
		chain.name = "PhysicsArm" + suffix
		add_child(chain)
		chain.setup(rig, suffix)
		for link in chain.links:
			link.add_collision_exception_with(body)
		chains.append(chain)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch+e.relative.y*0.005,0.15,1.05)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(4.2,zoom-0.4)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(10,zoom+0.4)
	if e is InputEventKey and e.pressed and e.keycode == KEY_R:
		get_tree().reload_current_scene.call_deferred()

func _camera() -> void:
	camera.position = focus + Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)*zoom
	camera.look_at(focus)
	for i in borders.size():
		var outward := Vector3.FORWARD.rotated(Vector3.UP,i*PI/2)
		borders[i].visible = camera.position.dot(outward) < 8.85

# Upright motor. The solver handles gravity, ground contacts and box impacts.
func _solid(p: Vector3, size: Vector3, dynamic := false) -> PhysicsBody3D:
	var obj: PhysicsBody3D = RigidBody3D.new() if dynamic else StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	obj.add_child(collider)
	obj.position = p
	add_child(obj)
	return obj

func _arena() -> void:
	_solid(Vector3(0,-0.25,0),Vector3(20,0.5,20))
	for sign_x in [-1,1]:
		_solid(Vector3(sign_x*9.2,1,0),Vector3(1,3,20))
		_solid(Vector3(0,1,sign_x*9.2),Vector3(20,3,1))
	crate = _solid(BOX_START,Vector3.ONE*1.22,true) as RigidBody3D
	crate.mass = 1.8
	crate.angular_damp = 1.2
	crate.linear_damp = 0.7
	crate.physics_material_override = PhysicsMaterial.new()
	crate.physics_material_override.friction = 0.43
	var panel := _prop(BOX_START,Vector3.ONE*1.2,"c47844")
	panel.reparent(crate)
	for i in 3:
		for a in [-0.55,0.55]:
			for b in [-0.55,0.55]:
				var pos := Vector3(a,b,0)
				var size := Vector3(0.14,0.14,1.24)
				for j in i:
					pos = Vector3(pos.z,pos.x,pos.y)
					size = Vector3(size.z,size.x,size.y)
				_prop(BOX_START+pos,size,"ffcf84").reparent(crate)

func _drive(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var v := state.linear_velocity
	var flat := Vector3(v.x,0,v.z)
	var grounded := false
	for i in state.get_contact_count():
		if state.get_contact_local_normal(i).y > 0.7:
			grounded = true
			break
	var force := (wish*target_speed-flat)/dt
	force = force.limit_length(17.0 if grounded else 5.0)
	state.apply_central_force(force*body.mass)

func _physics_process(dt: float) -> void:
	var dir := Vector3(Input.get_axis("left","right"),0,Input.get_axis("up","down"))
	if Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_UP): dir.z -= 1
	if Input.is_key_pressed(KEY_DOWN): dir.z += 1
	wish = dir.normalized().rotated(Vector3.UP,yaw)
	target_speed = RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) and not wish.is_zero_approx() else SPEED
	var vel := body.linear_velocity
	var flat := Vector3(vel.x,0,vel.z)
	var speed := minf(flat.length()/SPEED,1.0)
	var local_acc := ((flat-last_vel)/dt).rotated(Vector3.UP,-rabbit.rotation.y).limit_length(46)
	last_vel = flat
	var error := 0.0
	if wish.length_squared()>0.1:
		error = angle_difference(rabbit.rotation.y,atan2(wish.x,wish.z))
	turn += (clampf(error*11,-10,10)-turn)*(1-exp(-21*dt))
	rabbit.rotation.y += turn*dt
	walking = move_toward(walking,speed,dt*6)
	# Match foot phase while the motor accelerates, including when Shift is released.
	var fast := smoothstep(SPEED,RUN_CLIP_SPEED,flat.length())
	running = move_toward(running,fast,dt*6.5)
	var playback := clampf(flat.length()/RUN_CLIP_SPEED,1.0,RUN_SPEED/RUN_CLIP_SPEED)
	var cadence := lerpf(1.0,playback*WALK.length/RUN.length,running)
	cycle = fmod(cycle+speed*dt*cadence,WALK.length)
	clock += dt
	var goal := Vector2(local_acc.z*0.005,turn*0.012+local_acc.x*0.004)
	lean_rate += ((goal-lean)*175.0-lean_rate*12.0)*dt
	lean = (lean+lean_rate*dt).limit_length(0.68)
	_pose(walking,dt,local_acc)
	for chain in chains:
		chain.simulate(arm_physics_weight, dt)
	focus = focus.lerp(Vector3(body.position.x,1.17,body.position.z),1-exp(-8*dt))
	_camera()

# Express offsets in the rest frame, retaining the artist's local bone rolls.
func _bend(key: String, x: float, y: float, z: float) -> void:
	var i: int = ids[key]
	var axes: Basis = frames[key]
	var offset := axes.transposed()*Basis.from_euler(Vector3(x,y,z))*axes
	rig.set_bone_pose_rotation(i,(rig.get_bone_rest(i).basis*offset).orthonormalized().get_rotation_quaternion())

# Use the actual vertical travel of the walk to excite the neck and ear joints.
func _secondary(dt: float, acc: Vector3) -> void:
	var height := rig.get_bone_pose_position(ids["Pelvis"]).y
	if dt == 0.0:
		hip_height = height
		return
	var speed := clampf((height-hip_height)/dt,-1.5,1.5)
	hip_speed = lerpf(hip_speed,speed,1.0-exp(-25.0*dt))
	hip_height = height
	var phase := TAU*cycle/WALK.length
	var rock := sin(phase)*walking
	var aim := Vector3(-0.145*hip_speed,-0.045*turn+0.065*rock,0.013*turn+0.125*rock)
	neck.step(dt,acc,aim,last_vel.length(),head_inertia)
	var nod_v := neck.rate
	for k in 2:
		var side := 1.0 if k==0 else -1.0
		var target := Vector2(-0.39*walking-0.036*acc.z-0.16*nod_v.x+0.26*hip_speed+side*0.055*turn,
			0.032*acc.x-0.047*turn-0.135*nod_v.z+0.24*rock-side*0.14*hip_speed)
		target = (target*ear_inertia).limit_length(1.3)
		for j in 3:
			var i := k*3+j
			var spring := (182.0-24.0*j)*(1.0+0.055*side)
			ear_v[i] += ((target-ear[i])*spring-ear_v[i]*(11.8-0.7*j))*dt
			ear[i] = (ear[i]+ear_v[i]*dt).limit_length(1.12)
			target = ear[i]

func _pose(amount: float, dt := 0.0, acc := Vector3.ZERO) -> void:
	# Walk and run both start with the right foot supporting the body.
	var run_time := cycle/WALK.length*RUN.length
	for track in walk_ids.size():
		var id := walk_ids[track]
		if WALK.track_get_type(track)==Animation.TYPE_POSITION_3D:
			var pos := WALK.position_track_interpolate(track,cycle)
			if running > 0.0:
				pos = pos.lerp(RUN.position_track_interpolate(run_tracks[track],run_time),running)
			rig.set_bone_pose_position(id,rig.get_bone_rest(id).origin.lerp(pos,amount))
		else:
			var rot := WALK.rotation_track_interpolate(track,cycle)
			if running > 0.0:
				rot = rot.slerp(RUN.rotation_track_interpolate(run_tracks[track],run_time),running)
			rig.set_bone_pose_rotation(id,idle[track].slerp(rot,amount))
	var spine: int = ids["Spine"]
	var extra := Basis.from_euler(Vector3(lean.x+0.018*sin(clock*2.9)*(1-amount),0,-lean.y))
	var axes: Basis = frames["Spine"]
	var twist := (axes.transposed()*extra*axes).get_rotation_quaternion()
	rig.set_bone_pose_rotation(spine,twist*rig.get_bone_pose_rotation(spine))
	_secondary(dt,acc)
	for key in ["Neck","Head"]:
		var id: int = ids[key]
		var rest: Basis = frames[key]
		var offset := Basis.from_euler(neck.offset*(0.38 if key=="Neck" else 0.62))
		var q := (rest.transposed()*offset*rest).get_rotation_quaternion()
		rig.set_bone_pose_rotation(id,q*rig.get_bone_pose_rotation(id))
	for side: float in [-1.0,1.0]:
		var suffix := "_L" if side>0 else "_R"
		for j in 3:
			var lag: Vector2 = ear[j if side>0 else j+3]
			_bend("Ear_0"+str(j+1)+suffix,lag.x*0.54+0.024*sin(clock*3+side-j*0.62),0,lag.y*0.49-side*0.04)

func _prop(p: Vector3, size: Vector3, tint: String, kind := 0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if kind == 1:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 20
		sphere.rings = 10
		node.mesh = sphere
	elif kind == 2:
		var cylinder := CylinderMesh.new()
		cylinder.height = 1
		cylinder.radial_segments = 24
		node.mesh = cylinder
	else:
		node.mesh = BoxMesh.new()
	if not mats.has(tint):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.roughness = 0.87
		mats[tint] = m
	node.material_override = mats[tint]
	node.scale = size
	node.position = p
	add_child(node)
	return node

func _garden() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("b5e4f1")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff6ed")
	environment.ambient_light_energy = 0.43
	camera.environment = environment
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-39,0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.19
	sun.light_angular_distance = 3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 28
	add_child(sun)
	var rng := RandomNumberGenerator.new()
	rng.seed = 194
	_prop(Vector3(0,-0.26,0),Vector3(90,0.5,90),"8ec596")
	for i in range(-5,5):
		for j in range(-5,5):
			_prop(Vector3(i*1.8+0.9,-0.066,j*1.8+0.9),Vector3(1.8,0.13,1.8),"77ba94" if (i+j)%2 else "7dc197")
	for k in 4:
		var group := Node3D.new()
		add_child(group)
		borders.append(group)
		var first := get_child_count()
		var angle := k*PI/2
		for i in range(-6,7):
			var p := Vector3(i*1.5,0,-9.2).rotated(Vector3.UP,angle)
			_prop(p+Vector3.UP*0.42,Vector3(0.21,0.84,0.21),"f8cf94")
			_prop(p+Vector3.UP*0.85,Vector3(0.26,0.12,0.26),"ffedcc")
			if i<6:
				for h in [0.24,0.57]:
					var bar := _prop(p+Vector3(0.75,h,0).rotated(Vector3.UP,angle),Vector3(1.5,0.16,0.1),"ffe1b0")
					bar.rotation.y = angle
			var hedge := p+Vector3(0,0,-1.35).rotated(Vector3.UP,angle)
			_prop(hedge,Vector3(3.3,rng.randf_range(1.8,3.6),3.2),"5eae82" if i%2 else "78c780",1)
			if i%3==0:
				_prop(hedge+Vector3.UP,Vector3(0.6,3,0.6),"9b6956",2)
				_prop(hedge+Vector3.UP*3,Vector3(3.5,4,3.5),"4b9977",1)
			var flower := p+Vector3(0,0,0.85).rotated(Vector3.UP,angle)
			_prop(flower,Vector3(0.84,0.58,0.63),"499c69",1)
			for j in 5:
				var v := Vector3(0.109,0,0).rotated(Vector3.UP,TAU*j/5)
				_prop(flower+Vector3.UP*0.32+v,Vector3.ONE*0.16,"fff9da" if i%2 else "ffaca2",1)
			_prop(flower+Vector3.UP*0.38,Vector3.ONE*0.146,"ffb436",1)
		for i in range(first,get_child_count()):
			get_child(first).reparent(group,false)
	for i in 100:
		var p := Vector3(rng.randf_range(-8,8),0.001,rng.randf_range(-8,8))
		for sign_x in [-1,1]:
			var leaf := _prop(p+Vector3.RIGHT*0.046*sign_x,Vector3(0.057,0.006,0.156),"73ba81",1)
			leaf.rotation.y = sign_x*0.56
