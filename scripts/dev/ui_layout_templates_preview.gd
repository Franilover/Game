@tool
extends Control

const PIXEL_UI_THEME: Script = preload("res://scripts/ui/pixel_ui_theme.gd")


func _ready() -> void:
	PIXEL_UI_THEME.apply(self, false)
