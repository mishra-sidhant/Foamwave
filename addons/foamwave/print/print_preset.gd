@tool
class_name FoamwavePrintPreset extends Resource
## A reusable set of inks and crest cuts for the Hiroshige ocean.

enum CrestShape { FINE_LACE, HOOKED }

@export_group("Palette")
## Deep water and the comb marks on wave faces.
@export_color_no_alpha var deep_water: Color = Color("10364c"):
	set(value):
		if deep_water != value:
			deep_water = value
			emit_changed()

## The middle wash between the trough and the lit face.
@export_color_no_alpha var mid_water: Color = Color("608b8f"):
	set(value):
		if mid_water != value:
			mid_water = value
			emit_changed()

## The light wash beneath foam and on the crest shoulder.
@export_color_no_alpha var pale_wash: Color = Color("91afa8"):
	set(value):
		if pale_wash != value:
			pale_wash = value
			emit_changed()

## Exposed paper in whitecaps, carved tips and airborne spray.
@export_color_no_alpha var paper: Color = Color("eae1c2"):
	set(value):
		if paper != value:
			paper = value
			emit_changed()

## The darkest carved edges around foam and crest details.
@export_color_no_alpha var key_ink: Color = Color("303e39"):
	set(value):
		if key_ink != value:
			key_ink = value
			emit_changed()

@export_group("Linework")
## Width of the wave-face hatching and foam outlines. 1.0 is the Hiroshige cut.
@export_range(0.35, 2.2, 0.01) var line_weight: float = 1.0:
	set(value):
		value = clampf(value, 0.35, 2.2)
		if line_weight != value:
			line_weight = value
			emit_changed()

@export_group("Foam Crests")
## Fine Lace follows Satta's short, frayed points. Hooked cuts use larger curling fingers.
@export var crest_shape: CrestShape = CrestShape.FINE_LACE:
	set(value):
		if crest_shape != value:
			crest_shape = value
			emit_changed()

## Height and reach of the raised foam lip, relative to Hiroshige.
@export_range(0.4, 1.8, 0.01) var crest_height: float = 1.0:
	set(value):
		value = clampf(value, 0.4, 1.8)
		if crest_height != value:
			crest_height = value
			emit_changed()

## Width of the repeating carving on the lip and on the edge of surface foam.
@export_range(0.55, 1.8, 0.01) var crest_spacing: float = 1.0:
	set(value):
		value = clampf(value, 0.55, 1.8)
		if crest_spacing != value:
			crest_spacing = value
			emit_changed()

## Amount of existing whitewater that prints as paper. The simulator keeps the same foam history.
@export_range(0.65, 1.4, 0.01) var foam_amount: float = 1.0:
	set(value):
		value = clampf(value, 0.65, 1.4)
		if foam_amount != value:
			foam_amount = value
			emit_changed()

const SATTA_CUT = preload("res://addons/foamwave/print/cuts/satta.png")
const HOOKED_CUT = preload("res://addons/foamwave/print/cuts/kanagawa.png")

## Transfer a historical plate's small pigment variation to the chosen palette.
static func tint(original: Color, artist: Color, reference: Color) -> Color:
	return (original + (artist - reference)).clamp()

func apply_to(surface: ShaderMaterial, lip: ShaderMaterial) -> void:
	var hooked := crest_shape == CrestShape.HOOKED
	var cut := HOOKED_CUT if hooked else SATTA_CUT
	# The two atlas images carry different source inks. Match their three tones
	# in linear light so even the antialiased edge follows the new palette.
	var dark := Color("314a58") if hooked else Color("2a413e")
	var wash := Color("bdd7d0") if hooked else Color("8fa697")
	var white := Color("faf4e1") if hooked else Color("eae1c2")
	var target_dark := tint(Color("2a413e"), key_ink, Color("303e39"))
	var target_wash := tint(Color("8fa697"), pale_wash, Color("91afa8"))
	var limits := Vector3(dark.srgb_to_linear().g, wash.srgb_to_linear().g, white.srgb_to_linear().g)
	for layer: ShaderMaterial in [surface, lip]:
		layer.set_shader_parameter("satta", true)
		layer.set_shader_parameter("indigo", deep_water)
		layer.set_shader_parameter("prussian", mid_water)
		layer.set_shader_parameter("pale", pale_wash)
		layer.set_shader_parameter("reserve", paper)
		layer.set_shader_parameter("key_ink", key_ink)
		layer.set_shader_parameter("woodcut", cut)
		layer.set_shader_parameter("crest_spacing", crest_spacing)
		layer.set_shader_parameter("atlas_levels", limits)
		layer.set_shader_parameter("atlas_dark_delta", _linear_delta(target_dark, dark))
		layer.set_shader_parameter("atlas_wash_delta", _linear_delta(target_wash, wash))
		layer.set_shader_parameter("atlas_paper_delta", _linear_delta(paper, white))
	surface.set_shader_parameter("line_weight", line_weight)
	surface.set_shader_parameter("foam_amount", foam_amount)
	lip.set_shader_parameter("crest_height", crest_height)

static func _linear_delta(target: Color, source: Color) -> Vector3:
	var delta := target.srgb_to_linear() - source.srgb_to_linear()
	return Vector3(delta.r, delta.g, delta.b)
