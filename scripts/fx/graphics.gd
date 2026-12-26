class_name Graphics
extends RefCounted
## Render presets and per-venue lighting. Never touches V-Sync, max_fps or window mode:
## frame pacing and dynamic scale belong to scripts/perf.

const PRESETS: PackedStringArray = ["Medium", "High", "Ultra"]

## lines: internal 1080p-equivalent height before MetalFX temporal upscaling. It is a pixel budget: a bigger
## output keeps the same internal pixel count, so native fullscreen costs little more than 1080p.
const QUALITY := {
	"Medium": {
		"lines": 648.0, "shadow": 2048, "shadow_q": 1, "splits": 2, "shadow_dist": 110.0,
		"ssao": true, "ssao_q": 0, "own_ao": true, "ssil": false, "ssr": false, "ssr_steps": 0, "volumetric": false, "sdfgi": false,
		"glow": true, "blur": true, "lod": 2.0, "contact": false, "radiance": 128, "aniso": 2,
	},
	"High": {
		"lines": 720.0, "shadow": 4096, "shadow_q": 2, "splits": 4, "shadow_dist": 140.0,
		"ssao": true, "ssao_q": 1, "own_ao": true, "ssil": false, "ssr": false, "ssr_steps": 0, "volumetric": false, "sdfgi": false,
		"glow": true, "blur": true, "lod": 1.0, "contact": false, "radiance": 256, "aniso": 2,
	},
	"Ultra": {
		"lines": 864.0, "shadow": 8192, "shadow_q": 4, "splits": 4, "shadow_dist": 260.0,
		"ssao": true, "ssao_q": 2, "own_ao": false, "ssil": true, "ssr": true, "ssr_steps": 80, "volumetric": true, "sdfgi": true,
		"glow": true, "blur": true, "lod": 0.7, "contact": true, "radiance": 512, "aniso": 4,
	},
}

## Light in relative linear units, set from real illuminance ratios (direct sun on a facing surface : open sky):
## clear noon about 5:1, sun 13 degrees up about 3:1, sun 6 degrees up under 2:1, overcast no usable direct sun.
## sky_mean: average sky brightness, which is what fills the shadows. ground: linear albedo of the surroundings,
## used to compute bounce light. The road builder's venue["sun"] azimuth, venue["surface"]["wet"] and
## venue["night"] take priority when present, so light and road composition agree.
const LIGHTING := {
	"saltpan": { # last hour of sun over pale desert, long warm key against blue fill
		"sun_az": 48.0, "sun_el": 13.0, "sun_color": Color(1.0, 0.84, 0.66), "sun_energy": 3.8, "sun_size": 0.55,
		"sky_mean": 0.62, "exposure": 0.78, "contrast": 1.34, "saturation": 1.0, "sky_view": 0.72, "balance": Vector3(1.08, 1.01, 0.78), "shade": 0.8, "ground": Color(0.36, 0.28, 0.20),
		"fog_color": Color(0.80, 0.66, 0.54), "fog_density": 0.00045, "fog_scatter": 0.18, "fog_height": 6.0, "fog_height_density": 0.0010,
		"haze": 1.2, "wetness": 0.0, "glow": 0.18, "vol": 0.0025, "hdri": ["belfast_sunset", "golden", "desert"],
		"ridge": {"height": 0.045, "mesa": 0.9, "haze": 0.80, "albedo": Color(0.30, 0.19, 0.14)},
		"sky": {"zenith": Color(0.19, 0.33, 0.56), "horizon": Color(0.90, 0.72, 0.54), "sun_glow": Color(1.0, 0.58, 0.28),
			"cloud_lit": Color(1.0, 0.80, 0.60), "cloud_dark": Color(0.52, 0.48, 0.55), "cover": 0.30, "energy": 0.9, "cloud_soft": 0.40},
	},
	"cutter": { # clear late morning in red rock: hard key, blue shade, strong red bounce
		"sun_az": 130.0, "sun_el": 52.0, "sun_color": Color(1.0, 0.95, 0.88), "sun_energy": 3.8, "sun_size": 0.53,
		"sky_mean": 0.60, "exposure": 0.57, "contrast": 1.42, "saturation": 0.96, "sky_view": 0.85, "shade": 0.8, "ground": Color(0.27, 0.13, 0.075),
		"fog_color": Color(0.60, 0.67, 0.76), "fog_density": 0.00032, "fog_scatter": 0.05, "fog_height": 0.0, "fog_height_density": 0.0,
		"haze": 0.9, "wetness": 0.0, "glow": 0.12, "vol": 0.0012, "hdri": ["kloofendal_48d", "partly_cloudy", "midday", "noon"],
		"ridge": {"height": 0.085, "mesa": 1.0, "haze": 0.62, "albedo": Color(0.30, 0.13, 0.08)},
		"sky": {"zenith": Color(0.11, 0.25, 0.53), "horizon": Color(0.62, 0.74, 0.85), "sun_glow": Color(1.0, 0.92, 0.80),
			"cloud_lit": Color(1.0, 0.98, 0.95), "cloud_dark": Color(0.56, 0.61, 0.69), "cover": 0.38, "energy": 0.95, "cloud_soft": 0.30},
	},
	"pinehollow": { # thick cloud after rain: no hard key, the whole sky is the lamp
		"sun_az": 210.0, "sun_el": 48.0, "sun_color": Color(0.96, 0.98, 1.0), "sun_energy": 0.35, "sun_size": 9.0, "no_shadow": true,
		"sky_mean": 0.95, "exposure": 0.88, "contrast": 1.60, "saturation": 0.98, "sky_view": 1.0, "shade": 0.95, "ground": Color(0.07, 0.075, 0.04),
		"fog_color": Color(0.66, 0.71, 0.75), "fog_density": 0.0011, "fog_scatter": 0.0, "fog_height": 12.0, "fog_height_density": 0.0013,
		"haze": 0.0, "wetness": 0.45, "glow": 0.12, "vol": 0.006, "hdri": ["overcast", "forest", "mist"],
		"ridge": {"height": 0.090, "mesa": 0.0, "haze": 0.85, "albedo": Color(0.045, 0.065, 0.045)},
		"sky": {"zenith": Color(0.66, 0.71, 0.77), "horizon": Color(0.82, 0.85, 0.87), "sun_glow": Color(0.35, 0.36, 0.36),
			"cloud_lit": Color(0.92, 0.94, 0.96), "cloud_dark": Color(0.56, 0.60, 0.65), "cover": 0.95, "energy": 0.95,
			"cloud_soft": 0.55, "glow_power": 3.0, "sun_disc": 0.0},
	},
	"gullcoast": { # one strong low sun; the road file turns this into a clear morning
		"sun_az": -58.0, "sun_el": 9.5, "keep_sun_el": true, "sun_color": Color(1.0, 0.85, 0.68), "sun_energy": 5.4, "sun_size": 0.6,
		"sky_mean": 0.50, "exposure": 0.94, "contrast": 1.30, "saturation": 1.0, "balance": Vector3(1.05, 1.0, 0.88), "shade": 0.8, "ground": Color(0.13, 0.12, 0.10),
		"fog_color": Color(0.70, 0.60, 0.55), "fog_density": 0.00034, "fog_scatter": 0.07, "fog_height": -10.0, "fog_height_density": 0.0022,
		"haze": 0.0, "wetness": 0.0, "glow": 0.10, "vol": 0.004, "hdri": ["golden", "dusk", "coast", "sea"],
		"ridge": {"height": 0.030, "mesa": 0.0, "haze": 0.85, "albedo": Color(0.07, 0.075, 0.07)},
		"sky": {"zenith": Color(0.17, 0.24, 0.42), "horizon": Color(0.86, 0.60, 0.48), "sun_glow": Color(1.0, 0.45, 0.20),
			"cloud_lit": Color(1.0, 0.64, 0.50), "cloud_dark": Color(0.33, 0.32, 0.43), "cover": 0.42, "energy": 0.75, "cloud_soft": 0.42},
	},
	"ironside": { # wet street under lamps: moonlight is only a hint, sky glow lifts the blacks
		"sun_az": 160.0, "sun_el": 38.0, "sun_color": Color(0.66, 0.76, 1.0), "sun_energy": 0.05, "sun_size": 0.6,
		"sky_mean": 0.055, "exposure": 1.5, "contrast": 1.36, "saturation": 1.04, "sky_view": 0.24, "shade": 0.9, "shutter": 0.75, "night": true, "ground": Color(0.10, 0.095, 0.09),
		"fog_color": Color(0.050, 0.054, 0.066), "fill": Color(0.17, 0.215, 0.30), "fog_density": 0.0024, "fog_scatter": 0.0, "fog_height": 10.0, "fog_height_density": 0.0020,
		"haze": 0.0, "wetness": 0.72, "glow": 0.28, "vol": 0.008, "hdri": ["qwantani_night", "night", "city"],
		"ridge": {"height": 0.0, "mesa": 0.0, "haze": 0.9, "albedo": Color(0.05, 0.05, 0.05)}, "ae_min": 85.0, "ae_max": 125.0,
		"sky": {"zenith": Color(0.10, 0.12, 0.17), "horizon": Color(0.34, 0.27, 0.22), "sun_glow": Color(0.12, 0.14, 0.18),
			"cloud_lit": Color(0.32, 0.27, 0.24), "cloud_dark": Color(0.16, 0.16, 0.19), "cover": 0.60, "energy": 0.6,
			"cloud_soft": 0.5, "stars": 0.3, "sun_disc": 0.02},
	},
}

## 0 off .. 1 strong. Safe to change at any time.
static var motion_blur: float = 0.5:
	set(v):
		motion_blur = clampf(v, 0.0, 1.0)
		_push_blur()

## The player's Render scale option (1.0 = the preset's own scale). Set it before apply(); it survives window
## resizing and fullscreen changes. After changing it alone, call refresh_scale(viewport).
static var user_scale: float = 1.0

static var current_preset: String = "High"
static var current_venue: String = ""

static var _env_ref: WeakRef
static var _blur: MotionBlurEffect
static var _ao: ContactAoEffect
static var _haze: float = 0.0
static var _hdri_info: Dictionary = {}
static var _hdri_files: PackedStringArray = []
static var _server_preset: String = ""


## Applies a preset and the venue's light. Call after env and sun are in the tree; call again to change preset.
## Optional venue keys: "id", "hdri" (path), "wetness" (0..1), "lighting" (Dictionary overriding LIGHTING entries).
static func apply(preset: String, env: WorldEnvironment, sun: DirectionalLight3D, venue: Dictionary) -> void:
	if env == null or sun == null:
		push_warning("Graphics.apply needs a WorldEnvironment and a DirectionalLight3D")
		return
	if not QUALITY.has(preset):
		push_warning("Unknown graphics preset '%s', using High" % preset)
		preset = "High"
	var q: Dictionary = QUALITY[preset]
	var light: Dictionary = lighting_for(venue)
	current_preset = preset
	current_venue = str(venue.get("id", "cutter"))
	_env_ref = weakref(env)
	if _server_preset != preset:
		_server_preset = preset
		_apply_server(q)
	if env.is_inside_tree():
		_apply_viewport(q, env.get_viewport())
	_apply_sky(env, sun, venue, light, q)
	_apply_sun(sun, light, q)
	_apply_environment(env.environment, light, q)
	_apply_camera(env, light)
	_apply_compositor(env, light, q)
	_apply_overlay(env)
	if not env.has_meta(&"fx_release_hook"):
		env.set_meta(&"fx_release_hook", true)
		env.tree_exiting.connect(func() -> void: Graphics.release(env))
	Fx.wet_ground = float(light["wetness"]) > 0.3
	Fx.ground_shade = float(light.get("shade", 0.8))


## The LIGHTING entry for a venue with its overrides merged in.
static func lighting_for(venue: Dictionary) -> Dictionary:
	var id: String = str(venue.get("id", "cutter"))
	var out: Dictionary = (LIGHTING.get(id, LIGHTING["cutter"]) as Dictionary).duplicate(true)
	var vs: Variant = venue.get("sun", {})
	if vs is Dictionary and (vs as Dictionary).has("azimuth"):
		out["sun_az"] = vs["azimuth"]
	var surf: Variant = venue.get("surface", {})
	if surf is Dictionary and (surf as Dictionary).has("wet"):
		out["wetness"] = surf["wet"]
	if venue.has("night"):
		out["night"] = venue["night"]
	var extra: Variant = venue.get("lighting", {})
	if extra is Dictionary:
		out.merge(extra as Dictionary, true)
	if venue.has("wetness"):
		out["wetness"] = venue["wetness"]
	return out


static func wetness_for(venue: Dictionary) -> float:
	return float(lighting_for(venue).get("wetness", 0.0))


static func is_night(venue: Dictionary) -> bool:
	return bool(lighting_for(venue).get("night", false))


## Render scale for a preset at a real output size in pixels. Dynamic resolution should use this as its maximum.
static func render_scale_for(preset: String, output: Vector2i) -> float:
	var lines: float = float((QUALITY.get(preset, QUALITY["High"]) as Dictionary)["lines"])
	var budget: float = lines * lines * 16.0 / 9.0
	return clampf(sqrt(budget / maxf(float(output.x) * float(output.y), 1.0)), min_scale(), 1.0)


## Lowest render scale the upscaler in use accepts (MetalFX has a largest enlargement; FSR2 stops at 3x).
static func min_scale() -> float:
	var most: float = 3.0
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		var limit: float = float(rd.limit_get(RenderingDevice.LIMIT_METALFX_TEMPORAL_SCALER_MAX_SCALE)) / 1000000.0
		if limit > 1.0:
			most = minf(limit, 3.0)
	return 1.0 / most + 0.005


## Preset scale times the player's own scale for this viewport's present size: the ceiling for dynamic resolution.
static func target_scale(vp: Viewport) -> float:
	return clampf(render_scale_for(current_preset, output_size(vp)) * user_scale, min_scale(), 1.0)


## True once apply() has run for an environment that still exists.
static func is_active() -> bool:
	return _env_ref != null and _env_ref.get_ref() != null


## Real pixel size of a viewport (the root viewport's visible rect is only the stretched UI size).
static func output_size(vp: Viewport) -> Vector2i:
	return (vp as Window).size if vp is Window else (vp as SubViewport).size


## Re-reads the output size after a window or fullscreen change. Connected automatically by apply().
static func refresh_scale(vp: Viewport) -> void:
	vp.scaling_3d_scale = target_scale(vp)


## Light depth of field for menus and crash shots. focus is metres from the camera; pass enabled=false in races.
static func set_dof(enabled: bool, focus: float = 5.0, amount: float = 0.06) -> void:
	var env: WorldEnvironment = _env_ref.get_ref() as WorldEnvironment if _env_ref != null else null
	if env == null:
		return
	var ca := env.camera_attributes as CameraAttributesPractical
	if ca == null:
		return
	ca.dof_blur_far_enabled = enabled
	ca.dof_blur_far_distance = focus * 1.35
	ca.dof_blur_far_transition = focus * 1.6
	ca.dof_blur_near_enabled = enabled and focus > 2.0
	ca.dof_blur_near_distance = focus * 0.55
	ca.dof_blur_near_transition = focus * 0.35
	ca.dof_blur_amount = amount


static func _apply_server(q: Dictionary) -> void:
	RenderingServer.directional_shadow_atlas_set_size(q["shadow"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(q["shadow_q"] as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(mini(q["shadow_q"], 3) as RenderingServer.ShadowQuality)
	RenderingServer.environment_set_ssao_quality(q["ssao_q"] as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 60.0, 160.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 3, 50.0, 150.0)
	RenderingServer.environment_set_ssr_half_size(true)
	RenderingServer.environment_glow_set_use_bicubic_upscale(q["sdfgi"]) # Ultra only: no visible gain at this low glow
	RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	RenderingServer.gi_set_use_half_resolution(true)
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_MEDIUM, true)
	ProjectSettings.set_setting("rendering/lights_and_shadows/contact_shadow/enabled", q["contact"]) # in memory only


static func _apply_viewport(q: Dictionary, vp: Viewport) -> void:
	vp.msaa_3d = Viewport.MSAA_DISABLED # temporal upscaling replaces it, and Metal compute cannot use MSAA buffers
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = true
	vp.mesh_lod_threshold = q["lod"]
	vp.anisotropic_filtering_level = q["aniso"] as Viewport.AnisotropicFiltering
	vp.positional_shadow_atlas_size = 2048 if q["shadow"] <= 4096 else 4096
	refresh_scale(vp)
	if not vp.has_meta(&"fx_scale_hook"):
		vp.set_meta(&"fx_scale_hook", true)
		vp.size_changed.connect(func() -> void: Graphics.refresh_scale(vp))
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	vp.use_taa = false # both upscalers below do their own temporal anti-aliasing
	if rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2


static func _apply_sun(sun: DirectionalLight3D, light: Dictionary, q: Dictionary) -> void:
	var az: float = deg_to_rad(light["sun_az"])
	var el: float = deg_to_rad(light["sun_el"])
	var dir := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sun.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = light["sun_color"]
	sun.light_energy = light["sun_energy"]
	sun.light_angular_distance = 0.0 # contact-hardening mode drops long shadows at low sun; shadow_blur softens instead
	sun.light_specular = 1.0
	# Moonlight is far below the street lamps, so its shadows cost about 3 ms and change nothing.
	# Under thick cloud they cost 2 ms and hardly show; the ground patches of Fx.contact_shadow do that job.
	var casts: bool = float(light["sun_energy"]) > 0.15 and (q["sdfgi"] or not light.has("no_shadow"))
	sun.shadow_enabled = casts
	# A sun this low draws stripes on a flat road with the normal bias.
	var low: bool = float(light["sun_el"]) < 12.0
	sun.shadow_bias = 0.09 if low else 0.03
	sun.shadow_normal_bias = 3.2 if low else 1.3
	sun.shadow_blur = clampf(0.8 + float(light["sun_size"]) * 0.35, 0.8, 2.6)
	sun.shadow_opacity = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q["splits"] == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = q["shadow_dist"]
	sun.directional_shadow_split_1 = 0.055 if q["splits"] == 4 else 0.14
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = q["splits"] == 4
	sun.directional_shadow_fade_start = 0.82
	# Under a low sun, contact shadows cover the far road in ripples.
	sun.shadow_contact_shadows_allow = bool(q["contact"]) and casts and float(light["sun_el"]) > 20.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY


static func _uses_ssr(light: Dictionary, q: Dictionary) -> bool:
	return q["ssr"] and (float(light["wetness"]) > 0.3 or q["sdfgi"])


static func _uses_own_ao(light: Dictionary, q: Dictionary) -> bool:
	return q["ssao"] and q["own_ao"] and not _uses_ssr(light, q)


static func _apply_environment(e: Environment, light: Dictionary, q: Dictionary) -> void:
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = float(light.get("ambient", 1.0))
	# Night: cool fill in the shade, so the warm street lamps do not turn the whole town brown.
	e.ambient_light_sky_contribution = 0.35 if light.has("fill") else 1.0
	e.ambient_light_color = light.get("fill", Color.BLACK)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = light["exposure"]
	e.tonemap_agx_contrast = light["contrast"]
	e.adjustment_enabled = true
	e.adjustment_saturation = light["saturation"]

	# The engine's own contact shading draws the scene twice. Reflections need that second pass anyway; without
	# them ContactAoEffect does the same job from the depth picture.
	e.ssao_enabled = q["ssao"] and not _uses_own_ao(light, q)
	e.ssao_radius = 0.55
	e.ssao_intensity = 3.4
	e.ssao_power = 1.5
	e.ssao_light_affect = 0.25
	e.ssil_enabled = q["ssil"]
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.8
	# Ultra only: they cost 2.5 ms. Below it the wet road draws the long lamp reflections itself (road_surface.gdshader).
	e.ssr_enabled = _uses_ssr(light, q)
	e.ssr_max_steps = maxi(int(q["ssr_steps"]), 1)
	e.ssr_fade_in = 0.1
	e.ssr_fade_out = 1.5
	e.ssr_depth_tolerance = 0.4

	e.glow_enabled = q["glow"]
	e.glow_normalized = true
	e.glow_intensity = light["glow"]
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.glow_hdr_threshold = 1.6
	e.glow_hdr_scale = 1.5
	e.glow_hdr_luminance_cap = 10.0

	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = light["fog_color"]
	e.fog_light_energy = 1.0
	e.fog_density = light["fog_density"]
	e.fog_sun_scatter = light["fog_scatter"]
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.0
	e.fog_height = light["fog_height"]
	e.fog_height_density = light["fog_height_density"]
	e.volumetric_fog_enabled = q["volumetric"]
	e.volumetric_fog_density = light["vol"]
	e.volumetric_fog_albedo = Color(0.95, 0.95, 0.95)
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 90.0
	e.volumetric_fog_sky_affect = 0.0
	e.volumetric_fog_ambient_inject = 0.15
	e.sdfgi_enabled = q["sdfgi"]
	e.sdfgi_cascades = 4
	e.sdfgi_min_cell_size = 0.4
	e.sdfgi_use_occlusion = false
	e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT


static func _apply_camera(env: WorldEnvironment, light: Dictionary) -> void:
	var ca := env.camera_attributes as CameraAttributesPractical
	if ca == null:
		ca = CameraAttributesPractical.new()
		env.camera_attributes = ca
	# A narrow band: enough to open up in tunnels and shade, never enough to grey out night or bleach noon.
	ca.auto_exposure_enabled = true
	ca.auto_exposure_scale = float(light.get("ae_scale", 0.22))
	ca.auto_exposure_speed = 0.7
	ca.auto_exposure_min_sensitivity = float(light.get("ae_min", 85.0))
	ca.auto_exposure_max_sensitivity = float(light.get("ae_max", 122.0))


static func _apply_compositor(env: WorldEnvironment, light: Dictionary, q: Dictionary) -> void:
	if _blur == null:
		_blur = MotionBlurEffect.new()
	_haze = float(light["haze"])
	var comp: Compositor = env.compositor
	if comp == null:
		comp = Compositor.new()
		env.compositor = comp
	var list: Array[CompositorEffect] = comp.compositor_effects
	if _ao == null:
		_ao = ContactAoEffect.new()
	if not list.has(_blur) or not list.has(_ao):
		comp.compositor_effects = [_ao, _blur] as Array[CompositorEffect]
	_ao.enabled = _uses_own_ao(light, q)
	_ao.lit = maxf(float(light["sun_energy"]), 0.5)
	_blur.shutter = float(light.get("shutter", 0.62))
	_blur.set_meta(&"allowed", q["blur"])
	_push_blur()


## Lets go of GPU objects while the renderer is still alive. Runs by itself when the environment leaves the tree;
## holding them in statics until the engine closes can hang the quit.
static func release(env: WorldEnvironment = null) -> void:
	if env != null:
		env.compositor = null
		if _env_ref != null and _env_ref.get_ref() != env:
			return # a newer race already owns the effect
	_blur = null
	_ao = null
	_env_ref = null
	_hdri_info.clear()


static func _push_blur() -> void:
	if _blur == null:
		return
	_blur.strength = motion_blur if bool(_blur.get_meta(&"allowed", true)) else 0.0
	_blur.haze = _haze
	_blur.enabled = _blur.strength > 0.001 or _haze > 0.001


static func _apply_overlay(env: WorldEnvironment) -> void:
	if env.has_node(^"FxPost"):
		return
	var layer := CanvasLayer.new()
	layer.name = "FxPost"
	layer.layer = -10 # under every UI layer
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/fx_post.gdshader")
	rect.material = mat
	layer.add_child(rect)
	env.add_child(layer)


static func _apply_sky(env: WorldEnvironment, sun: DirectionalLight3D, venue: Dictionary, light: Dictionary, q: Dictionary) -> void:
	if env.environment == null:
		env.environment = Environment.new()
	var e: Environment = env.environment
	e.background_mode = Environment.BG_SKY
	# A new Sky means a new reflection map, so an unchanged one is kept.
	var key: Array = [str(venue.get("hdri", "")), light.duplicate(true), q["radiance"]]
	if e.sky != null and env.has_meta(&"fx_sky") and (env.get_meta(&"fx_sky") as Dictionary)["key"] == key \
			and (env.get_meta(&"fx_sky") as Dictionary)["sky"] == e.sky:
		var kept: Dictionary = env.get_meta(&"fx_sky")
		light["sun_el"] = kept["sun_el"]
		sun.set_meta(&"hdri", kept["path"])
		return
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if q["radiance"] == 128 else (Sky.RADIANCE_SIZE_256 if q["radiance"] == 256 else Sky.RADIANCE_SIZE_512)
	var mat := ShaderMaterial.new()
	var path: String = find_hdri(venue, light)
	var info: Dictionary = _analyse_hdri(path) if path != "" else {}
	if not info.is_empty():
		mat.shader = load("res://assets/shaders/fx_sky_hdri.gdshader")
		mat.set_shader_parameter("panorama", info["texture"])
		var energy: float = float(light["sky_mean"]) / maxf(float(info["mean"]), 1e-5)
		mat.set_shader_parameter("energy", energy)
		mat.set_shader_parameter("reflect_clamp", float(light["sky_mean"]) * 14.0)
		if bool(info["has_sun"]):
			# Turn the picture so its sun sits where the venue wants it, and take the sun height from the picture.
			mat.set_shader_parameter("yaw", deg_to_rad(float(light["sun_az"]) - float(info["sun_az"])))
			if not bool(light.get("keep_sun_el", false)):
				light["sun_el"] = clampf(float(info["sun_el"]), 3.0, 80.0)
		else:
			mat.set_shader_parameter("yaw", deg_to_rad(float(light.get("hdri_yaw", 0.0))))
		# Optional in "lighting": sky_cap (times sky_mean), dawn (0..1) with dawn_thin, dawn_haze and dawn_glow
		# (colours, times sky_mean): see fx_sky_hdri.gdshader.
		var sm: float = float(light["sky_mean"])
		var haze: Color = (light.get("dawn_haze", Color.WHITE) as Color).srgb_to_linear()
		var ring: Color = (light.get("dawn_glow", Color.WHITE) as Color).srgb_to_linear()
		var up: float = deg_to_rad(float(light["sun_el"]))
		var to: float = deg_to_rad(float(light["sun_az"]))
		mat.set_shader_parameter("sky_cap", float(light.get("sky_cap", 100000.0)) * sm)
		mat.set_shader_parameter("dawn", float(light.get("dawn", 0.0)))
		mat.set_shader_parameter("dawn_thin", float(light.get("dawn_thin", 1.0)))
		mat.set_shader_parameter("dawn_haze", Vector3(haze.r, haze.g, haze.b) * sm * float(light.get("dawn_level", 1.6)))
		mat.set_shader_parameter("dawn_glow", Vector3(ring.r, ring.g, ring.b) * sm * float(light.get("dawn_level", 1.6)))
		mat.set_shader_parameter("sun_dir", Vector3(sin(to) * cos(up), sin(up), -cos(to) * cos(up)))
	else:
		mat.shader = load("res://assets/shaders/fx_sky.gdshader")
		for k: String in (light["sky"] as Dictionary):
			mat.set_shader_parameter(k, light["sky"][k])
		mat.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
		var az: float = deg_to_rad(light["sun_az"])
		var el: float = deg_to_rad(light["sun_el"])
		mat.set_shader_parameter("sun_dir", Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)))
	mat.set_shader_parameter("noise_tex", load("res://assets/shaders/fx_noise.png"))
	mat.set_shader_parameter("view_gain", float(light.get("sky_view", 1.0)))
	mat.set_shader_parameter("balance", light.get("balance", Vector3.ONE))
	_apply_land(mat, light)
	sky.sky_material = mat
	e.sky = sky
	env.set_meta(&"fx_sky", {"key": key, "sky": sky, "sun_el": light["sun_el"], "path": path})
	sun.set_meta(&"hdri", path)


## Radiance of the surrounding land = albedo x (sun on level ground + sky). This is the bounce light that
## fills undersides and shaded walls; without it everything below the horizon line goes black.
static func _apply_land(mat: ShaderMaterial, light: Dictionary) -> void:
	var sun_c: Color = (light["sun_color"] as Color).srgb_to_linear()
	var level: float = float(light["sun_energy"]) * sin(deg_to_rad(float(light["sun_el"])))
	var sky_fill: float = float(light["sky_mean"])
	var irr := Vector3(sun_c.r, sun_c.g, sun_c.b) * level * 0.85 + Vector3(0.92, 0.98, 1.08) * sky_fill
	var ga: Color = light["ground"]
	mat.set_shader_parameter("ground_radiance", Vector3(ga.r, ga.g, ga.b) * irr)
	mat.set_shader_parameter("road_radiance", Vector3(0.105, 0.102, 0.098) * irr * 0.75) # partly in the object's own shade
	var r: Dictionary = light["ridge"]
	var ra: Color = r["albedo"]
	var facing := Vector3(sun_c.r, sun_c.g, sun_c.b) * float(light["sun_energy"]) * 0.45 + Vector3(0.92, 0.98, 1.08) * sky_fill * 0.7
	mat.set_shader_parameter("ridge_radiance", Vector3(ra.r, ra.g, ra.b) * facing)
	mat.set_shader_parameter("ridge_height", r["height"])
	mat.set_shader_parameter("ridge_mesa", r["mesa"])
	mat.set_shader_parameter("ridge_haze", r["haze"])


## Explicit venue path first, then a file whose name carries the venue id, then the venue's keywords.
static func find_hdri(venue: Dictionary, light: Dictionary) -> String:
	var explicit: String = str(venue.get("hdri", ""))
	if explicit != "" and (ResourceLoader.exists(explicit) or FileAccess.file_exists(explicit)):
		return explicit
	if _hdri_files.is_empty(): # the project's files do not change while it runs
		var found: PackedStringArray = []
		for root: String in ["res://assets/textures", "res://assets/hdri"]:
			_collect_hdri(root, found, 0)
		_hdri_files = found
	var files: PackedStringArray = _hdri_files
	var words: Array = [str(venue.get("id", ""))]
	words.append_array(light.get("hdri", []) as Array)
	for w: Variant in words:
		if str(w) == "":
			continue
		for f: String in files:
			if f.get_file().to_lower().contains(str(w)) or (w == words[0] and f.to_lower().contains("/" + str(w) + "/")):
				return f
	return ""


static func _collect_hdri(dir: String, out: PackedStringArray, depth: int) -> void:
	if depth > 4:
		return
	for f: String in ResourceLoader.list_directory(dir): # works in exported builds too
		if f.ends_with("/"):
			_collect_hdri(dir.path_join(f.trim_suffix("/")), out, depth + 1)
		elif f.get_extension().to_lower() in ["hdr", "exr"]:
			out.append(dir.path_join(f))


## Average brightness and sun position, cached per file.
static func _analyse_hdri(path: String) -> Dictionary:
	if _hdri_info.has(path):
		return _hdri_info[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	else: # a raw file outside the project, for look development
		tex = ImageTexture.create_from_image(Image.load_from_file(path))
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		push_warning("HDRI could not be read: %s" % path)
		return {}
	img = img.duplicate() as Image
	if img.is_compressed() and img.decompress() != OK:
		push_warning("HDRI could not be decompressed: %s" % path)
		return {}
	img.convert(Image.FORMAT_RGBF)
	while img.get_width() >= 1024: # averaging keeps the tiny, very bright sun in the sums
		img.shrink_x2()
	img.resize(512, 256, Image.INTERPOLATE_BILINEAR)
	var best := Vector2i.ZERO
	var peak: float = 0.0
	var total: float = 0.0
	var weight: float = 0.0
	for y: int in 128: # upper half: the sky is what lights the scene
		var cw: float = sin((y + 0.5) / 256.0 * PI)
		for x: int in range(0, 512, 2):
			var l: float = img.get_pixel(x, y).get_luminance()
			if l > peak:
				peak = l
				best = Vector2i(x, y)
			total += l * cw
			weight += cw
	# The sun disc is supplied by the light, so it must not count as sky.
	var disc: float = 0.0
	for y: int in range(maxi(best.y - 4, 0), mini(best.y + 5, 128)):
		for x: int in range(best.x - 6, best.x + 7, 2):
			disc += img.get_pixel(posmod(x, 512), y).get_luminance() * sin((y + 0.5) / 256.0 * PI)
	var plain: float = total / weight
	var mean: float = maxf((total - disc) / weight, plain * 0.05)
	var info := {"texture": tex, "mean": mean, "has_sun": peak > mean * 12.0 and peak > 4.0,
		"sun_az": ((best.x + 0.5) / 512.0 - 0.5) * 360.0, "sun_el": 90.0 - (best.y + 0.5) / 256.0 * 180.0}
	_hdri_info[path] = info
	return info
