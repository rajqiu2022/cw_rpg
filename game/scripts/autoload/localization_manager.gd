extends Node
## 全局多语言本地化管理（支持 zh_CN / en 等海外 Steam 语言切换）。
##
## 运行期直接从 CSV 加载并注册到 Godot TranslationServer，无需依赖编辑器预导入
## `.translation` 二进制，方便后续动态补丁与社区翻译扩展。

signal locale_changed(new_locale: String)

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_LOCALE := "zh_CN"
const SUPPORTED_LOCALES := ["zh_CN", "zh_TW", "en"]
const I18N_DIR := "res://data/i18n"
const S2T_MAP_PATH := "res://data/i18n/zh_s2t_map.json"
const CSV_TABLES := [
	"res://data/i18n/ui_core.csv",
	"res://data/i18n/wuxia_glossary.csv",
	"res://data/i18n/loading_en.csv",
	"res://data/i18n/catalog_en.csv",
	"res://data/i18n/overseas_additions.csv",
]

var _current_locale: String = DEFAULT_LOCALE
var _loaded_translations: Array[Translation] = []
var _dict_by_locale: Dictionary = {}
var _zh_to_key: Dictionary = {}
var _s2t_phrases: Dictionary = {}
var _s2t_chars: Dictionary = {}
var _s2t_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_s2t_map()
	_load_csv_tables()
	var saved_locale := _read_saved_locale()
	set_locale(saved_locale, false)
	get_tree().node_added.connect(_on_node_added_localize)


func reload_tables() -> void:
	## 供 DLC/热更补丁挂载后热重载新增的语言表。
	_load_csv_tables()
	TranslationServer.set_locale(_current_locale)
	translate_control_tree(get_tree().root)
	locale_changed.emit(_current_locale)


func _on_node_added_localize(node: Node) -> void:
	if _current_locale != "zh_CN" and node is Control:
		# 传递整型 instance_id 而非 Object 引用，避免同帧销毁的临时控件在 deferred 队列触发类型转换报错
		_localize_control_by_id.call_deferred(node.get_instance_id())


func _localize_control_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if obj != null and is_instance_valid(obj) and obj is Control:
		_localize_single_control(obj as Control)


func translate_control_tree(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Control:
		_localize_single_control(node as Control)
	for child in node.get_children():
		translate_control_tree(child)


func _localize_single_control(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	if ctrl is Label:
		var lbl := ctrl as Label
		if lbl.text.is_empty():
			return
		var src := String(lbl.get_meta(&"_i18n_src", lbl.text))
		if not lbl.has_meta(&"_i18n_src"):
			lbl.set_meta(&"_i18n_src", src)
		var translated := t(src)
		if translated != lbl.text:
			lbl.text = translated
	elif ctrl is Button and not (ctrl is OptionButton):
		var btn := ctrl as Button
		if btn.text.is_empty():
			return
		var src := String(btn.get_meta(&"_i18n_src", btn.text))
		if not btn.has_meta(&"_i18n_src"):
			btn.set_meta(&"_i18n_src", src)
		var translated := t(src)
		if translated != btn.text:
			btn.text = translated


func get_locale() -> String:
	return _current_locale


func is_chinese_locale() -> bool:
	return _current_locale.begins_with("zh")


func is_traditional_chinese() -> bool:
	return _current_locale == "zh_TW"


func to_traditional(text: String) -> String:
	if text.is_empty():
		return ""
	if _s2t_chars.is_empty() and _s2t_phrases.is_empty():
		_load_s2t_map()
	if _s2t_cache.has(text):
		return String(_s2t_cache[text])
	var out := text
	for simp: String in _s2t_phrases.keys():
		if out.contains(simp):
			out = out.replace(simp, String(_s2t_phrases[simp]))
	var chars := PackedStringArray()
	chars.resize(out.length())
	for i in range(out.length()):
		var ch := out.substr(i, 1)
		chars[i] = String(_s2t_chars.get(ch, ch))
	var res := "".join(chars)
	if _s2t_cache.size() < 4096:
		_s2t_cache[text] = res
	return res


func _load_s2t_map() -> void:
	if not FileAccess.file_exists(S2T_MAP_PATH):
		return
	var raw := FileAccess.get_file_as_string(S2T_MAP_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var d := parsed as Dictionary
		if d.get("phrases") is Dictionary:
			_s2t_phrases = d["phrases"]
		if d.get("chars") is Dictionary:
			_s2t_chars = d["chars"]


func get_supported_locales() -> PackedStringArray:
	return PackedStringArray(SUPPORTED_LOCALES)


func set_locale(locale: String, persist: bool = true) -> void:
	var normalized := _normalize_locale(locale)
	_current_locale = normalized
	TranslationServer.set_locale(normalized)
	if persist:
		_save_locale(normalized)
	if is_inside_tree() and get_tree() != null and get_tree().root != null:
		translate_control_tree(get_tree().root)
	locale_changed.emit(normalized)


func t(text_or_key: String) -> String:
	## 既支持传标准 key（如 UI_BTN_CONFIRM），也支持传现有中文原文做平滑渐进迁移。
	if text_or_key.is_empty():
		return ""
	if _dict_by_locale.is_empty():
		_load_csv_tables()
	if _current_locale == "zh_TW":
		var tw_table: Dictionary = _dict_by_locale.get("zh_TW", {})
		if tw_table.has(text_or_key):
			return String(tw_table[text_or_key])
		var zh_table: Dictionary = _dict_by_locale.get("zh_CN", {})
		var base_zh := String(zh_table.get(text_or_key, text_or_key))
		return to_traditional(base_zh)
	var table: Dictionary = _dict_by_locale.get(_current_locale, {})
	if table.has(text_or_key):
		return String(table[text_or_key])
	var mapped_key: String = _zh_to_key.get(text_or_key, "")
	if not mapped_key.is_empty() and table.has(mapped_key):
		return String(table[mapped_key])
	var direct := TranslationServer.translate(text_or_key)
	if direct != text_or_key:
		return direct
	return text_or_key


func t_compound(text: String) -> String:
	## 翻译整句或用「 · 」拼接的复合名称/任务提示（如「师徒院落 · 与刑樊天交谈」）。
	if text.is_empty():
		return text
	if _current_locale == "zh_CN":
		return text
	if _current_locale == "zh_TW":
		return to_traditional(text)
	var whole := t(text)
	if whole != text:
		return whole
	if text.contains(" · "):
		var parts := text.split(" · ")
		var out := PackedStringArray()
		for part in parts:
			out.append(t_compound(part.strip_edges()))
		return " · ".join(out)
	if text.contains("·"):
		var parts2 := text.split("·")
		var out2 := PackedStringArray()
		for part in parts2:
			out2.append(t(part.strip_edges()))
		return " · ".join(out2)
	return text


func _normalize_locale(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	if s.begins_with("en"):
		return "en"
	if s.begins_with("zh"):
		if "tw" in s or "hk" in s or "mo" in s or "hant" in s:
			return "zh_TW"
		return "zh_CN"
	return DEFAULT_LOCALE


func _read_saved_locale() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var mode := String(cfg.get_value("locale", "language_mode", "auto"))
		if mode in ["zh_CN", "zh_TW", "en"]:
			return mode
	var os_locale := OS.get_locale().to_lower()
	if os_locale.begins_with("zh"):
		if "tw" in os_locale or "hk" in os_locale or "mo" in os_locale or "hant" in os_locale:
			return "zh_TW"
		return "zh_CN"
	return "en"


func _save_locale(locale: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("locale", "language", locale)
	cfg.save(SETTINGS_PATH)


func _load_csv_tables() -> void:
	for tr_obj in _loaded_translations:
		TranslationServer.remove_translation(tr_obj)
	_loaded_translations.clear()
	_dict_by_locale.clear()
	_zh_to_key.clear()

	var buckets: Dictionary = {}
	for loc in SUPPORTED_LOCALES:
		var tr_obj := Translation.new()
		tr_obj.locale = loc
		buckets[loc] = tr_obj
		_dict_by_locale[loc] = {}

	var csv_paths: Array[String] = []
	for p in CSV_TABLES:
		if p not in csv_paths:
			csv_paths.append(p)
	var dir := DirAccess.open(I18N_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".csv") and fname != "extracted_catalog.csv":
				var full_p := I18N_DIR.path_join(fname)
				if full_p not in csv_paths:
					csv_paths.append(full_p)
			fname = dir.get_next()
		dir.list_dir_end()

	for csv_path in csv_paths:
		if not FileAccess.file_exists(csv_path):
			continue
		var file := FileAccess.open(csv_path, FileAccess.READ)
		if file == null:
			continue
		var header := file.get_csv_line()
		if header.size() < 2:
			continue
		var col_map: Dictionary = {}
		for i in range(1, header.size()):
			var col_name := header[i].strip_edges()
			if buckets.has(col_name):
				col_map[col_name] = i
		var zh_col: int = col_map.get("zh_CN", -1)
		while not file.eof_reached():
			var row := file.get_csv_line()
			if row.size() < 2:
				continue
			var key := row[0].strip_edges()
			if key.is_empty() or key.begins_with("#"):
				continue
			var zh_val := (row[zh_col] if zh_col >= 0 and zh_col < row.size() else "").replace("\\n", "\n").replace("\\\"", "\"")
			if not zh_val.is_empty() and not _zh_to_key.has(zh_val):
				_zh_to_key[zh_val] = key
			for loc in col_map.keys():
				var idx: int = col_map[loc]
				if idx < row.size() and not row[idx].is_empty():
					var val := row[idx].replace("\\n", "\n").replace("\\\"", "\"")
					_dict_by_locale[loc][key] = val
					var tr_obj: Translation = buckets[loc]
					tr_obj.add_message(key, val)
					if not zh_val.is_empty():
						# 必须同时为 zh_CN 注册 zh_val -> zh_val，防止 Godot Button 自动翻译时
						# 在 zh_CN 查不到原文而错误回退到 en 译文！
						tr_obj.add_message(zh_val, val)

	for loc in SUPPORTED_LOCALES:
		var tr_obj: Translation = buckets[loc]
		TranslationServer.add_translation(tr_obj)
		_loaded_translations.append(tr_obj)
