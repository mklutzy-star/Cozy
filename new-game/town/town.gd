extends Node3D
## The plain blocks of the town, with its wall, towers and gates. What stands behind them
## isn't drawn either.


func _ready() -> void:
	BehindWalls.fit(self, [])
