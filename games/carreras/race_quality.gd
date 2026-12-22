## Tres niveles de calidad. El juego arranca en Alta y baja solo si no llega a los FPS.
class_name RaceQuality
extends RefCounted

const NAMES := ["Baja", "Media", "Alta"]

static func apply(level: int, world: RaceWorld, views: Array) -> void:
	var e := world.env
	e.ssr_enabled = level >= 1
	e.ssr_max_steps = 64 if level == 2 else 28
	e.ssil_enabled = level == 2
	e.ssao_enabled = level >= 1
	e.volumetric_fog_enabled = level >= 1
	e.fog_density = world.fog_density * (1.0 if level >= 1 else 1.9)
	world.moon.directional_shadow_max_distance = [55.0, 85.0, 110.0][level]
	world.moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if world.snowfall != null:
		world.snowfall.visible_instance_count = int(world.flakes * [0.4, 0.7, 1.0][level])
	for v: RaceView in views:
		var vp := v.viewport
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if level == 2 else Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = [0.67, 0.85, 1.0][level]
