class_name Booth
extends SubViewportContainer
## Kleine Bühne, auf der sich eine Figur dreht: Figurenseite und Hutladen

var model := RunnerModel.new()
var turning := true


func _init(size := Vector2(300, 470), near := 3.7, height := 1.14) -> void:
	custom_minimum_size = size
	stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.15, 0.30)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.72, 0.95)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.tonemap_white = 6.0
	env.environment.tonemap_exposure = 0.8
	Daylight.to_screen(env.environment)
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0.0)
	sun.light_energy = 2.8
	view.add_child(sun)
	view.add_child(model)
	model.craft.visible = false
	model.rotation.y = PI - 0.5
	var cam := Camera3D.new()
	cam.position = Vector3(0, height, near)
	cam.fov = 40.0
	view.add_child(cam)


func dress(color: Color, look: Dictionary) -> void:
	model.accent = color
	model.face = look.face
	model.hat = look.hat


func _process(delta: float) -> void:
	if turning and is_visible_in_tree():
		model.rotation.y += delta * 0.6
