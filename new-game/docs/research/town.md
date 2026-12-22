# Town blockout research

The layout itself was researched and drawn separately; its data is in `town/town-plan.json`. These notes cover turning it into blocks.

- Godot skips objects out of view, and suggests MultiMesh for many identical objects ([Godot docs](https://docs.godotengine.org/uk/4.4/_sources/tutorials/performance/optimizing_3d_performance.rst.txt)). The plan's 347 houses come in 339 different sizes, so here all the blocks in each 64 m square are joined into one mesh instead.
- One level designer found a 5 m hallway too cramped for a third-person camera ([level design metrics](https://coreydelorenzo.squarespace.com/designblog/2019/6/22/level-design-metrics)). The plan's narrowest lanes are 3 m, so camera room was measured there. Running along all 32 streets, the camera sat 3.6 m back on almost all of the way. It came closest, 1.0 m, on Chapel Lane.
- Doors and windows are drawn on the fronts to give a sense of scale. Archways have 3.2 m of headroom.
