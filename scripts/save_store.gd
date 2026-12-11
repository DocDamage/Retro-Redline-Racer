extends RefCounted
class_name RR_SaveStore
const MAX_BYTES := 32*1024*1024
static func read(path: String) -> Variant:
	return read_detailed(path).get("value")

static func read_detailed(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"error":ERR_FILE_CANT_OPEN}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return {"error":FileAccess.get_open_error()}
	if file.get_length() > MAX_BYTES:
		return {"error":ERR_FILE_CORRUPT}
	var contents := file.get_as_text()
	var error := file.get_error()
	if error not in [OK,ERR_FILE_EOF]:
		return {"error":error}
	var parsed := JSON.new()
	if parsed.parse(contents) != OK:
		return {"error":ERR_FILE_CORRUPT}
	return {"error":OK,"value":parsed.data}

static func safe_id(s: String) -> bool:
	if s.is_empty() or s.length()>128:
		return false
	for c in s:
		if not (c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"):
			return false
	return true

static func write(path: String, data: Variant, validator: Callable = Callable(), indent: String = "\t") -> Error:
	if not path.begins_with("user://") or ".." in path:
		return ERR_INVALID_PARAMETER
	var content:=JSON.stringify(data,indent,true,true)
	if content.to_utf8_buffer().size()>MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var base:=ProjectSettings.globalize_path(path.get_base_dir())
	var err:=DirAccess.make_dir_recursive_absolute(base)
	if err!=OK:
		return err
	var actual:=ProjectSettings.globalize_path(path)
	var temp:=actual+".tmp"
	var backup:=actual+".bak"
	var f:=FileAccess.open(temp,FileAccess.WRITE)
	if f==null:
		return FileAccess.get_open_error()
	f.store_string(content)
	f.flush()
	err=f.get_error()
	f.close()
	var persisted: Variant = read(temp)
	if err!=OK or persisted==null or (validator.is_valid() and not validator.call(persisted)):
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(actual):
		# Preserve a validated previous file; never remove the current file until a copy succeeds.
		var existing: Variant = read(actual)
		if existing!=null and (not validator.is_valid() or validator.call(existing)):
			err=DirAccess.copy_absolute(actual,backup)
			if err!=OK:
				return err
		err=DirAccess.remove_absolute(actual)
		if err!=OK:
			return err
	err=DirAccess.rename_absolute(temp,actual)
	if err!=OK and FileAccess.file_exists(backup):
		DirAccess.copy_absolute(backup,actual)
	return err

static func recover(path: String, validator: Callable = Callable()) -> Variant:
	var v: Variant=read(path)
	if v != null and (not validator.is_valid() or validator.call(v)):
		return v
	v = read(path+".bak")
	return v if v != null and (not validator.is_valid() or validator.call(v)) else null
