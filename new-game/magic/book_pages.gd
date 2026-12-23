class_name BookPages
extends RefCounted
## Every page of the book of marks that has something on it. They are kept in a file,
## so they are still there the next time. After the last one there is always an empty
## page.

const FILE := "user://book_of_marks.json"


## One page of the book: a line of marks.
class Page:
	extends RefCounted
	## The names of its marks, from left to right.
	var line: Array[String] = []
	## The same, as it was when Done was last pressed. This is what gets cast.
	var done: Array[String] = []
	## How it was before each change, so that the changes can be taken back.
	var past: Array[Array] = []

	func is_empty() -> bool:
		return line.is_empty()

	## The quill has finished it, and nothing has been moved since.
	func is_finished() -> bool:
		return not done.is_empty() and line == done

	## What is on it now is what gets cast from here on.
	func finish() -> void:
		done = line.duplicate()

	## The line as it is cast, or as it is on the page `now`.
	func read(now := false) -> SpellLine:
		return SpellLine.read(line if now else done)


static var all: Array[Page]:
	get:
		if not _is_read:
			_read()
		return _all

## How many places a line has. More are found as the game goes on.
static var places: int:
	get:
		if not _is_read:
			_read()
		return _places
	set(value):
		_places = clampi(value, SpellLine.PLACES, SpellLine.MOST_PLACES)

static var _all: Array[Page] = []
static var _places := SpellLine.PLACES
static var _is_read := false


## A finished page with these marks on it. It isn't in the book yet.
static func made_of(marks: Array[String]) -> Page:
	var page := Page.new()
	page.line = SpellLine.tidied(marks)
	page.finish()
	return page


## Takes a page out of the book. Nothing is left on it.
static func remove(page: Page) -> void:
	all.erase(page)
	save()


static func save() -> void:
	var pages := []
	for page in all:
		pages.append({line = page.line, done = page.done})
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({places = places, pages = pages}))


## A book from before the line was a list of pages with rings. Those are left out.
static func _read() -> void:
	_is_read = true
	if not FileAccess.file_exists(FILE):
		return
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not kept is Dictionary:
		return
	var book: Dictionary = kept
	places = int(book.get("places", SpellLine.PLACES))
	var pages: Variant = book.get("pages", [])
	if not pages is Array:
		return
	for one: Variant in pages:
		if not one is Dictionary:
			continue
		var kept_page: Dictionary = one
		var page := Page.new()
		page.line = _known(kept_page.get("line", []))
		page.done = _known(kept_page.get("done", []))
		if not page.is_empty():
			_all.append(page)


## A line from the file, without whatever this version of the game doesn't know or
## wouldn't let stand.
static func _known(marks: Variant) -> Array[String]:
	var those: Array[String] = []
	if marks is Array:
		for mark: Variant in marks:
			if not LineMarks.facts(str(mark)).is_empty():
				those.append(str(mark))
	return SpellLine.tidied(those)
