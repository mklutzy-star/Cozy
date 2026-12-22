class_name BookPages
extends RefCounted
## Every page of the book of marks that has something on it. They are kept in a file,
## so they are still there the next time. After the last one there is always an empty
## page.

const FILE := "user://book_of_marks.json"


## One page of the book.
class Page:
	extends RefCounted
	## Everything on it: {id, at}. Places are in rings from the middle, y down.
	var marks: Array[Dictionary] = []
	## The same, as it was when the ring was last closed. This is what gets cast.
	var ringed: Array[Dictionary] = []
	## How it was before each change, so that the changes can be taken back.
	var past: Array[Array] = []

	func is_empty() -> bool:
		return marks.is_empty()

	## The ring is closed, and nothing has been moved since.
	func is_finished() -> bool:
		return not ringed.is_empty() and marks == ringed

	func close_ring() -> void:
		ringed = marks.duplicate(true)

	## The spell as it is cast, or as it is on the page `now`.
	func plan(now := false) -> PagePlan:
		return PagePlan.read(marks if now else ringed)


static var all: Array[Page]:
	get:
		if not _is_read:
			_read()
		return _all

static var _all: Array[Page] = []
static var _is_read := false


## What is in a spell, as a name: "Fire and water".
static func name_of(ball: Ball) -> String:
	if ball.count() == 0:
		return "Nothing in it yet"
	if ball.is_whole():
		return "All eight elements"
	if ball.kinds() > 4:
		return "%s elements at once" % ["Five", "Six", "Seven"][ball.kinds() - 5]
	var names: Array[String] = []
	for id: String in PageMarks.elements():
		if ball.has(id):
			var title: String = PageMarks.facts(id).name if names.is_empty() else PageMarks.facts(id).name.to_lower()
			names.append(title if ball.much(id) == 1 else "%s ×%d" % [title, ball.much(id)])
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


## Takes a page out of the book. Nothing is left on it.
static func remove(page: Page) -> void:
	all.erase(page)
	save()


static func save() -> void:
	var pages := []
	for page in all:
		pages.append({marks = _plain(page.marks), ringed = _plain(page.ringed)})
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(pages))


static func _read() -> void:
	_is_read = true
	if not FileAccess.file_exists(FILE):
		return
	var pages: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not pages is Array:
		return
	for one: Variant in pages:
		var page := Page.new()
		if one is Dictionary:
			page.marks = _from_plain(one.get("marks", []))
			page.ringed = _from_plain(one.get("ringed", []))
		if not page.is_empty():
			_all.append(page)


static func _plain(marks: Array[Dictionary]) -> Array:
	return marks.map(func(mark: Dictionary) -> Array: return [mark.id, snappedf(mark.at.x, 0.001), snappedf(mark.at.y, 0.001)])


## Leaves out whatever this version of the game doesn't know.
static func _from_plain(marks: Array) -> Array[Dictionary]:
	var those: Array[Dictionary] = []
	for mark: Variant in marks:
		if mark is Array and mark.size() == 3 and not PageMarks.facts(str(mark[0])).is_empty():
			those.append({id = str(mark[0]), at = Vector2(mark[1], mark[2])})
	return those
