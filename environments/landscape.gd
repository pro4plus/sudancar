extends Node2D
var env_id := "nile"
var backdrop: Node2D
func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -100
	add_child(layer)
	backdrop = Node2D.new()
	layer.add_child(backdrop)
	backdrop.set_script(preload("res://environments/landscape_art.gd"))
	backdrop.set("desert", env_id == "desert")
