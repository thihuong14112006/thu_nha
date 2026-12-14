class_name WaveData
extends Resource
## One wave: a set of entries plus a delay before it starts.

@export var entries: Array[WaveEntry] = []
@export var delay_before := 3.0
