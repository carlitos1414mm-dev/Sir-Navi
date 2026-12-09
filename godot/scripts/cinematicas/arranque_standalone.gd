# arranque_standalone.gd
# Arranque SOLO para probar cinematicas (NO va en el ZIP): instancia
# la escena indicada por el argumento de linea de comandos
# "escena=NN" (00-06) en modo standalone (al terminar muestra
# "Ver de nuevo") y la anade como hija.
extends Node


func _ready() -> void:
	var num := "01"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("escena="):
			num = arg.trim_prefix("escena=")
	var escena: Node2D = load("res://escenas/cinematica_escena_%s.tscn" % num).instantiate()
	if num == "03":
		# La ceremonia se parametriza por tierra antes de add_child.
		escena.configurar("espana")
	escena.modo_standalone = true
	add_child(escena)
