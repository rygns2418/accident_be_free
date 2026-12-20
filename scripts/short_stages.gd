extends RefCounted

# Display numbers follow the menu order. The two continuous routes already
# own persistent IDs 5 and 6, so inserting a lesson must not renumber saves.
const CROSSING := 7
const IDS := [0, 1, 2, 3, 4, CROSSING]

static func adjacent(stage: int, step: int) -> int:
	return IDS[posmod(IDS.find(stage) + step, IDS.size())]
