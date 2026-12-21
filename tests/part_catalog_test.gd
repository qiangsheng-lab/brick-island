extends SceneTree
## Exercise model and grid data without loading the rendering layer.
const Parts = preload("res://core/building/part_catalog.gd")
const Models = preload("res://core/building/model_presets.gd")
const Grid = preload("res://core/building/assembly_grid.gd")
# Only the original key order is fixed. Appending parts or changing labels is safe.
const LEGACY_SLOTS = 450
const LEGACY_KEYS = "c6805fec693eb7016e230f34b7adfa407c4de7bd739ec61fcf47c20e3a831969"
var failed := false

func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failed = true

func _initialize() -> void:
	var definitions := Parts.catalog()
	var slots := definitions.keys().slice(0, LEGACY_SLOTS)
	check(JSON.stringify(slots).sha256_text() == LEGACY_KEYS, "Keep existing atlas slots in order")
	check(is_same(definitions, Parts.catalog()) and definitions.is_read_only(), "Immutable shared catalog")
	for key in definitions:
		check(definitions[key].is_read_only(), key + " immutable specification")
	check(not Parts.round_socket(2, Vector2(.5, .5)), "Smooth 2x2 drum")
	check(Parts.round_socket(3, Vector2(1, 0)), "3x3 drum attachment")
	var test_parts := []
	Models.add(test_parts, "brick_2x4", 2, 4, 6, "eeeeee", 1)
	check(Grid.dims(test_parts[0]) == Vector3i(4, 3, 2), "Quarter turn swaps footprint axes")
	check(Grid.position(test_parts[0]).is_equal_approx(Vector3(4, 6 * Parts.UNIT, 5)), "Origin at bottom center")
	var saved := Models.presets()
	var copy := Models.presets()
	check(saved["极地探险车"] == Models.starter(), "Default vehicle is the first kit")
	for title in saved:
		var pieces: Array = saved[title]
		for piece in pieces:
			check(definitions.has(piece.kind), title + " references registered pieces")
		pieces[0].x += 1
		check(pieces[0].x != copy[title][0].x, title + " independent editable pieces")
	print("Data-only catalog: ", definitions.size(), " parts, ", saved.size(), " independent kits")
	quit(1 if failed else 0)
