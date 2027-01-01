class_name Weather
extends Node3D
## 날씨와 사계절. 사흘마다 계절이 바뀌고, 계절에 맞는 날씨가 몇 시간마다 바뀐다.

const SEASONS := ["봄", "여름", "가을", "겨울"]
const DAYS := 3
const KINDS := { # 이름, 구름, 비, 눈, 안개, 바람
	"clear": ["맑음", 0.0, 0.0, 0.0, 0.0, 0.1], "cloud": ["흐림", 0.75, 0.0, 0.0, 0.0, 0.3], "rain": ["비", 0.85, 0.65, 0.0, 0.1, 0.35], "storm": ["천둥비", 1.0, 1.0, 0.0, 0.2, 1.0],
	"fog": ["안개", 0.55, 0.0, 0.0, 1.0, 0.0], "wind": ["바람", 0.25, 0.0, 0.0, 0.0, 1.0], "snow": ["눈", 0.6, 0.0, 0.6, 0.1, 0.15], "blizzard": ["눈보라", 0.95, 0.0, 1.0, 0.45, 1.0],
}
const ODDS := [ # 계절별로 나올 확률의 무게
	{"clear": 5, "cloud": 2, "rain": 3, "fog": 1.5, "wind": 1.5}, {"clear": 6, "cloud": 1.5, "rain": 2, "storm": 2}, {"clear": 4, "cloud": 2, "rain": 1.5, "fog": 2, "wind": 3}, {"clear": 3, "cloud": 2, "snow": 5, "blizzard": 1.5},
]
var g: Game
var kind := "clear"; var left := 3.0 # 남은 시간(게임 시간)
var shift := 0 # 계절 구경용(F2)
var cloud := 0.0; var rain := 0.0; var snow := 0.0; var fog := 0.0; var wind := 0.1; var wet := 0.0; var cover := 0.0; var bolt := 0.0
var mix := Vector4(1, 0, 0, 0)
var _thunder := -1.0; var _next_bolt := 6.0; var _drops: ShaderMaterial; var _flakes: ShaderMaterial; var _petals: ShaderMaterial; var _nodes: Array[MultiMeshInstance3D] = []; var _off := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

func setup(game: Game) -> void:
	g = game; var day_mix := Vector4.ZERO; day_mix[season()] = 1.0; mix = day_mix
	_drops = _layer(1500, Vector2(0.022, 0.75)); _flakes = _layer(1700, Vector2(0.1, 0.1)); _petals = _layer(420, Vector2(0.17, 0.13))
	_drops.set_shader_parameter("tone_a", Color("#b8d4ec")); _drops.set_shader_parameter("tone_b", Color("#e4f2ff")); _drops.set_shader_parameter("alpha", 0.5)
	_flakes.set_shader_parameter("sway", 0.5); _petals.set_shader_parameter("sway", 0.9); _petals.set_shader_parameter("spin", 2.4)
	if kind in ["snow", "blizzard"] or season() == 3: cover = 0.8
	_apply(99.0)

func _layer(n: int, size: Vector2) -> ShaderMaterial:
	var q := QuadMesh.new(); q.size = Vector2.ONE; var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = q; m.instance_count = n; var r := RandomNumberGenerator.new(); r.seed = n
	for i in n: m.set_instance_transform(i, Transform3D.IDENTITY); m.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/fall.gdshader"); mat.set_shader_parameter("size", size); var node := MultiMeshInstance3D.new(); node.multimesh = m; node.material_override = mat; node.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 200, 400)); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.layers = 2; add_child(node); _nodes.append(node); return mat

func season() -> int: return posmod((g.day - 1) / DAYS + shift, 4)
func date() -> String: return "%s %d일" % [SEASONS[season()], (g.day - 1) % DAYS + 1]
func title() -> String: return KINDS[kind][0]
func data() -> Dictionary: return {"kind": kind, "left": left, "shift": shift, "cover": cover}
func restore(d: Dictionary) -> void:
	kind = d.get("kind", "clear") if KINDS.has(d.get("kind", "")) else "clear"; left = float(d.get("left", 3.0)); shift = int(d.get("shift", 0)); cover = clampf(float(d.get("cover", 0.0)), 0.0, 1.0)

func change(to := "") -> void:
	if to == "":
		var odds: Dictionary = ODDS[season()].duplicate(); odds.erase(kind); var sum := 0.0
		for k: String in odds: sum += odds[k]
		var r := randf() * sum
		for k: String in odds:
			r -= odds[k]; to = k
			if r <= 0.0: break
	kind = to; left = randf_range(2.5, 5.5)

func cycle_season() -> void: shift = (shift + 1) % 4; g.hud.toast(SEASONS[season()]); change("clear"); cover = 1.0 if season() == 3 else cover
func cycle_weather() -> void:
	var list: Array = ODDS[season()].keys(); change(list[(list.find(kind) + 1) % list.size()]); g.hud.toast(title())

func tick(dt: float) -> void:
	left -= dt * 24.0 / 1080.0
	if left <= 0.0 or not ODDS[season()].has(kind): change()
	_apply(dt)
	# 번개: 번쩍인 뒤 조금 있다가 천둥이 들린다
	bolt = maxf(0.0, bolt - dt * 3.2)
	if kind == "storm" and rain > 0.5:
		_next_bolt -= dt
		if _next_bolt <= 0.0: _next_bolt = randf_range(6.0, 15.0); bolt = 1.0; _thunder = randf_range(0.4, 1.8)
	if _thunder > 0.0:
		_thunder -= dt
		if _thunder <= 0.0: g.sfx.play("thunder")
	# 땅과 못에 튀는 빗방울
	for i in int(rain * 90.0 * dt + randf()) if not g.here() else 0:
		var x := g.pos.x + randf_range(-11, 11); var z := g.pos.z + randf_range(-13, 7); var y := maxf(g.world.floor_y(x, z), World.POND.y + 0.02); g.fx.burst(Vector3(x, y + 0.03, z), 2, "#d8ecff", {"up": 1.3, "spd": 0.6, "size": 0.035, "life": 0.3})
	var day := 1.0 - g.night; var near_fire := 0.0
	for f in g.world.fires: near_fire = maxf(near_fire, 1.0 - clampf((f.distance_to(g.hero.position) - 2.0) / 9.0, 0.0, 1.0))
	var near_water := 1.0 - clampf((Vector2(g.pos.x - World.POND.x, g.pos.z - World.POND.z).length() - 9.0) / 8.0, 0.0, 1.0); var calm := 1.0 - maxf(rain, snow)
	g.sfx.want = {"rain": rain, "wind": clampf(wind * 0.9 + 0.08, 0.0, 1.0), "birds": day * calm * (1.0 - mix.w) * (1.0 - fog * 0.7), "crickets": g.night * calm * (mix.y + mix.z + mix.x * 0.4), "fire": near_fire, "water": near_water * 0.5, "boil": 1.0 if g.craft.mode in ["menu", "cook", "done"] else 0.0}
	if g.here(): g.sfx.want = g.here().sounds(near_fire)

func _apply(dt: float) -> void:
	var w: Array = KINDS[kind]; var s := dt * 0.3; cloud = move_toward(cloud, w[1], s); rain = move_toward(rain, w[2], s); snow = move_toward(snow, w[3], s); fog = move_toward(fog, w[4], s); wind = move_toward(wind, w[5], s)
	wet = move_toward(wet, 1.0 if rain > 0.3 else 0.0, dt * (0.12 if rain > 0.3 else 0.02)); cover = move_toward(cover, 1.0 if snow > 0.2 else 0.65 if season() == 3 else 0.0, dt * (0.05 if season() == 3 else 0.12))
	var to := Vector4.ZERO; to[season()] = 1.0
	for i in 4: mix[i] = move_toward(mix[i], to[i], s)
	RenderingServer.global_shader_parameter_set("season", mix if not g.here() else Vector4(1, 0, 0, 0)); RenderingServer.global_shader_parameter_set("sky", Vector4(wet, cover, wind, g.night) if not g.here() else Vector4(0, 0, 0.15, 0))
	var wood := g.grove.inside()
	var c := Vector3(g.pos.x - sin(g.cam_yaw) * 2.0, g.world.height(g.pos.x, g.pos.z) + 5.0, g.pos.z - cos(g.cam_yaw) * 2.0); var t := minf(dt, 0.1); var light := lerpf(0.9, 0.32, g.night)
	var fall := [Vector3(-wind * 5.0, -19.0, wind * 1.5), Vector3(-0.5 - wind * 6.0, -1.5 - wind * 1.6, 0.4 + wind * 2.0), Vector3(-0.6 - wind * 4.5, -0.9, 0.3 + wind)]
	for i in 3: _off[i] += fall[i] * t
	var drift := clampf(mix.x * 0.6 + mix.z * 0.6, 0.0, 1.0) * (0.35 + wind * 0.9) * (1.0 - rain); var amounts := [rain, snow, drift]; var k := 0
	for m: ShaderMaterial in [_drops, _flakes, _petals]:
		m.set_shader_parameter("center", c); m.set_shader_parameter("off", _off[k]); m.set_shader_parameter("amount", amounts[k]); m.set_shader_parameter("bright", light); _nodes[k].visible = amounts[k] > 0.005 and not g.here(); k += 1
	if wood: _petals.set_shader_parameter("amount", 0.55); _petals.set_shader_parameter("bright", 0.8); _nodes[2].visible = true
	_drops.set_shader_parameter("streak", fall[0]); _petals.set_shader_parameter("tone_a", Color("#ffc4dc").lerp(Color("#e8742c"), 1.0 if wood else mix.z)); _petals.set_shader_parameter("tone_b", Color("#fff0f6").lerp(Color("#f0b83a") if not wood else Color("#e04858"), 1.0 if wood else mix.z))

## 하늘빛에 구름, 안개, 눈, 번개를 덧입힌다
func tint(env: Environment, sun: DirectionalLight3D) -> void:
	var fog_c := env.fog_light_color; var gray := Color(fog_c.v, fog_c.v, fog_c.v).lerp(Color("#8a98a8"), 0.5) * lerpf(0.95, 0.3, g.night); var white := Color("#d4dce2") * lerpf(1.0, 0.24, g.night)
	fog_c = fog_c.lerp(gray, cloud * 0.75).lerp(white, maxf(fog * 0.85, snow * 0.6)).lerp(Color("#f4f8ff"), mix.w * 0.18 * (1.0 - g.night)).lerp(Color("#dfe8ff"), bolt * 0.6); fog_c.a = 1.0
	env.fog_light_color = fog_c; env.background_color = fog_c; env.fog_depth_begin = lerpf(24.0, 13.0, maxf(fog, maxf(snow * 0.6, rain * 0.35))); env.fog_depth_end = lerpf(lerpf(105.0, 70.0, rain), 40.0, maxf(fog, maxf(0.0, snow - 0.55) * 1.6)); env.fog_density = lerpf(0.85, 0.97, fog)
	sun.light_energy *= 1.0 - cloud * 0.72; sun.light_color = sun.light_color.lerp(Color("#dfe8f4"), cloud * 0.6).lerp(Color("#fff6e8"), mix.w * 0.3); sun.shadow_opacity = 1.0 - cloud * 0.55
	env.ambient_light_energy = env.ambient_light_energy * (1.0 + cloud * 0.3 * (1.0 - g.night)) * (1.0 - cover * 0.12) + bolt * 1.5; env.ambient_light_color = env.ambient_light_color.lerp(Color("#cfe0ff"), bolt)
	env.adjustment_saturation = (1.0 - cloud * 0.16 - fog * 0.12) * (1.0 + mix.y * 0.06)
