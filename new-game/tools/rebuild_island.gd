@tool
extends EditorScript
## Open this file in the script editor and choose File > Run to rebuild the
## island after changing island_builder.gd. It takes a minute or so on a tablet.


func _run() -> void:
	var error := IslandBuilder.build()
	print("Island rebuilt." if error == OK else "Island not rebuilt: %s" % error_string(error))
	EditorInterface.get_resource_filesystem().scan()
