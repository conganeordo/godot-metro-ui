extends RefCounted
## Route and reverse-motion parameters travel together, including interrupted navigation.
var _entries:Array[Dictionary]=[]

func push(page:String,spec:Dictionary)->void:
	_entries.append({"page":page,"spec":spec.duplicate()})

func pop()->Dictionary:
	if _entries.is_empty():return {}
	return _entries.pop_back()

func clear()->void:
	_entries.clear()

func names()->Array[String]:
	var pages:Array[String]=[]
	for entry in _entries:pages.append(entry.page)
	return pages
