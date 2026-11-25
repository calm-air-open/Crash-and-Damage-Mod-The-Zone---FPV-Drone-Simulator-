extends Control
# Render with the game's own white-fill/black-border camera glyph atlas.
var text := "":
	set(value):
		text = value
		queue_redraw()
var camera_font = preload("res://ingame/osd_font.gd").new()
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
func _draw() -> void:
	var factor := clampf(floorf(size.x/640.0),1.0,3.0)
	var glyph := Vector2(12,18)*factor
	var advance := 14.0*factor
	var start := ((size-Vector2(text.length()*advance-2*factor,glyph.y))*.5).floor()
	for texture in [camera_font.border,camera_font.fill]:
		for i in range(text.length()):
			if camera_font.has_glyph(text[i]):
				draw_texture_rect_region(texture,Rect2(start+Vector2(i*advance,0),glyph),camera_font.region(text[i]))
