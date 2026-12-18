@tool
extends Node2D
## Editor-only holder for an authored Abismo layout.
## Gameplay stays in AbismoExpedition; this scene only exposes the layout resource.

@export_group("Diseño de mazmorra")
@export var layout_autorado: AbismoDungeonLayout
