@tool
extends EditorScript
## Open this file in the script editor and choose File > Run to rebuild the
## town after changing town-plan.json.


func _run() -> void:
	var error := TownBuilder.build()
	print("Town rebuilt." if error == OK else "Town not rebuilt: %s" % error_string(error))
	EditorInterface.get_resource_filesystem().scan()
