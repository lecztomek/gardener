extends Node2D
## „Zapieczony” rysunek: zawartość rysowana raz do tekstury (SubViewport, aktualizacja jednorazowa)
## i wyświetlana jako jeden obrazek. Setki kształtów → 1 wywołanie rysowania na klatkę.
## Po zmianie wyglądu zawartości wywołaj rebake().

var viewport: SubViewport
var sprite: Sprite2D


func setup(content: Node2D, rect: Rect2, k: float) -> void:
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.size = Vector2i(ceili(rect.size.x * k), ceili(rect.size.y * k))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var holder := Node2D.new()
	holder.scale = Vector2(k, k)
	holder.position = -rect.position * k
	holder.add_child(content)
	viewport.add_child(holder)
	add_child(viewport)
	sprite = Sprite2D.new()
	sprite.texture = viewport.get_texture()
	sprite.centered = false
	sprite.position = rect.position
	sprite.scale = Vector2.ONE / k
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	sprite.material = mat
	add_child(sprite)


func rebake() -> void:
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
