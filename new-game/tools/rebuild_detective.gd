@tool
extends EditorScript
## Open this file in the script editor and choose File > Run to rebuild the
## detective after changing character/source/detective.glb.


func _run() -> void:
	var error := DetectiveBuilder.build()
	print("Detective rebuilt." if error == OK else "Detective not rebuilt: %s" % error_string(error))
	EditorInterface.get_resource_filesystem().scan()
