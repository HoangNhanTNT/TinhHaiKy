extends RefCounted

# Safe rectangles arrive in display pixels. Controls use logical viewport units.
static func fit(window:Window) -> void:
	var pixels:=window.size
	var target:=Vector2i(clampi(pixels.x,320,1180),clampi(pixels.y,320,740))
	if window.content_scale_size!=target: window.content_scale_size=target

static func pad(container:MarginContainer,base:int) -> void:
	var edges:=[base,base,base,base]
	if OS.get_name() in ["Android","iOS"]:
		var safe:=DisplayServer.get_display_safe_area()
		var window:=container.get_window()
		if safe.has_area() and window.size.x>0 and window.size.y>0:
			var ratio:=window.get_visible_rect().size/Vector2(window.size)
			edges=[base+ceili(safe.position.x*ratio.x),base+ceili(safe.position.y*ratio.y),base+ceili(maxi(0,window.size.x-safe.end.x)*ratio.x),base+ceili(maxi(0,window.size.y-safe.end.y)*ratio.y)]
	var sides:=["left","top","right","bottom"]
	for i in 4: container.add_theme_constant_override("margin_"+sides[i],edges[i])
