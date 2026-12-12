extends Node

## 海外版「前两章免费试玩 + 一次性买断解锁完整版」授权与 Google Play Billing 桥接器。
##
## 设计原则：
## 1. 默认关闭试玩锁（yunying/overseas/trial_gate_enabled = false），开发与内测全流程 1~8 章完全畅通；
##    仅在正式海外商店打包时启用开关（或启动参数带 --trial-preview 预览）。
## 2. 接入 Godot Android Google Play Billing 插件（GodotGooglePlayBilling），支持：
##    - 查询当地货币实时价格（querySkuDetails / queryProductDetails）
##    - 发起一次性非消耗型买断购买（unlock_full_game）
##    - 自动确认订单（acknowledgePurchase，避免 3 天自动退款）
##    - 静默与手动「恢复购买」（Restore Purchase）
##    - 加密离线凭证缓存（user://overseas_entitlement.dat），断网也可正常游玩完整版。

signal entitlement_changed(unlocked: bool)
signal price_updated(formatted_price: String)
signal purchase_feedback(ok: bool, message: String)

const FULL_GAME_SKU := "unlock_full_game"
const TRIAL_MAX_CHAPTER := 2
const ENTITLEMENT_PATH := "user://overseas_entitlement.dat"
const ENTITLEMENT_KEY := "YYXZ_OVERSEAS_ENTITLEMENT_V1_2026"
const DEFAULT_FALLBACK_PRICE := "$4.99"

var _billing: Object = null
var _billing_ready: bool = false
var _unlocked: bool = false
var _formatted_price: String = DEFAULT_FALLBACK_PRICE
var _pending_purchase: bool = false
var _pending_restore: bool = false
var _pending_after_unlock: Callable = Callable()


func _ready() -> void:
	name = "OverseasUnlock"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_cached_entitlement()
	_init_google_play_billing()


func is_trial_gate_enabled() -> bool:
	if "--trial-preview" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("overseas_trial_gate"):
		return true
	return bool(ProjectSettings.get_setting("yunying/overseas/trial_gate_enabled", false))


func is_full_game_unlocked() -> bool:
	if not is_trial_gate_enabled():
		return true
	return _unlocked


func max_playable_chapter() -> int:
	if is_full_game_unlocked():
		return 999
	return TRIAL_MAX_CHAPTER


func get_display_price() -> String:
	return _formatted_price if not _formatted_price.is_empty() else DEFAULT_FALLBACK_PRICE


func is_billing_connected() -> bool:
	return _billing != null and _billing_ready


func start_unlock_purchase(on_unlocked: Callable = Callable()) -> void:
	if _unlocked:
		purchase_feedback.emit(true, _tr("完整版已解锁"))
		if on_unlocked.is_valid():
			on_unlocked.call()
		return
	_pending_after_unlock = on_unlocked
	if _billing != null:
		if not _billing_ready:
			_billing.call("startConnection")
			purchase_feedback.emit(false, _tr("正在连接 Google Play 商店，请稍后再试。"))
			return
		_pending_purchase = true
		purchase_feedback.emit(false, _tr("正在拉起 Google Play 支付…"))
		if _billing.has_method("purchase"):
			_billing.call("purchase", FULL_GAME_SKU)
		return
	# 非 Android 真机或未装插件时的预览模拟通道（仅调试/预览生效）
	if OS.is_debug_build() or "--trial-preview" in OS.get_cmdline_user_args():
		_grant_entitlement("debug_preview_token")
		purchase_feedback.emit(true, _tr("【预览模式】已模拟解锁完整版！"))
		return
	purchase_feedback.emit(false, _tr("未能连接到 Google Play 计费服务，请确认设备已登录 Google 账号后重试。"))


func restore_purchases(on_unlocked: Callable = Callable()) -> void:
	if _unlocked:
		purchase_feedback.emit(true, _tr("已确认您拥有完整版授权！"))
		if on_unlocked.is_valid():
			on_unlocked.call()
		return
	_pending_after_unlock = on_unlocked
	if _billing != null:
		if not _billing_ready:
			_billing.call("startConnection")
			purchase_feedback.emit(false, _tr("正在连接 Google Play 查询历史订单，请稍候重试。"))
			return
		_pending_restore = true
		purchase_feedback.emit(false, _tr("正在查询 Google Play 已购记录…"))
		if _billing.has_method("queryPurchases"):
			_billing.call("queryPurchases", "inapp")
		return
	purchase_feedback.emit(false, _tr("未检测到 Google Play 购买记录，请确认已登录原购买账号。"))


func _init_google_play_billing() -> void:
	if not Engine.has_singleton("GodotGooglePlayBilling"):
		return
	_billing = Engine.get_singleton("GodotGooglePlayBilling")
	if _billing == null:
		return
	_connect_if_signal("connected", _on_billing_connected)
	_connect_if_signal("disconnected", _on_billing_disconnected)
	_connect_if_signal("connect_error", _on_billing_connect_error)
	_connect_if_signal("sku_details_query_completed", _on_sku_details_completed)
	_connect_if_signal("purchases_updated", _on_purchases_updated)
	_connect_if_signal("purchase_error", _on_purchase_error)
	_connect_if_signal("query_purchases_response", _on_query_purchases_response)
	_connect_if_signal("purchase_acknowledged", _on_purchase_acknowledged)
	if _billing.has_method("startConnection"):
		_billing.call("startConnection")


func _connect_if_signal(sig_name: String, target: Callable) -> void:
	if _billing != null and _billing.has_signal(sig_name):
		_billing.connect(sig_name, target)


func _on_billing_connected() -> void:
	_billing_ready = true
	if _billing.has_method("querySkuDetails"):
		_billing.call("querySkuDetails", [FULL_GAME_SKU], "inapp")
	if _billing.has_method("queryPurchases"):
		_billing.call("queryPurchases", "inapp")


func _on_billing_disconnected() -> void:
	_billing_ready = false


func _on_billing_connect_error(_response_id: int, _debug_msg: String) -> void:
	_billing_ready = false


func _on_sku_details_completed(sku_details: Array) -> void:
	for entry in sku_details:
		if entry is Dictionary and String((entry as Dictionary).get("sku", "")) == FULL_GAME_SKU:
			var p := String((entry as Dictionary).get("price", ""))
			if not p.is_empty():
				_formatted_price = p
				price_updated.emit(_formatted_price)


func _on_purchases_updated(purchases: Array) -> void:
	_pending_purchase = false
	var matched := _process_purchase_list(purchases)
	if matched:
		purchase_feedback.emit(true, _tr("感谢支持！完整版已永久解锁。"))


func _on_query_purchases_response(query_result: Dictionary) -> void:
	var was_manual := _pending_restore
	_pending_restore = false
	var status := int(query_result.get("status", -1))
	if status != 0:
		if was_manual:
			purchase_feedback.emit(false, _tr("查询订单失败，请检查网络连接后重试。"))
		return
	var purchases: Variant = query_result.get("purchases", [])
	var matched := _process_purchase_list(purchases if purchases is Array else [])
	if was_manual:
		if matched or _unlocked:
			purchase_feedback.emit(true, _tr("已成功恢复您的完整版购买记录！"))
		else:
			purchase_feedback.emit(false, _tr("当前 Google 账号下未找到历史购买记录。"))


func _process_purchase_list(purchases: Array) -> bool:
	var found := false
	for item in purchases:
		if not (item is Dictionary):
			continue
		var d := item as Dictionary
		var sku := String(d.get("sku", ""))
		var skus: Variant = d.get("skus", [])
		var is_target := sku == FULL_GAME_SKU or (skus is Array and FULL_GAME_SKU in (skus as Array))
		if not is_target:
			continue
		# purchase_state == 1 表示 PURCHASED
		var pstate := int(d.get("purchase_state", 1))
		if pstate != 1:
			continue
		var token := String(d.get("purchase_token", ""))
		var acked := bool(d.get("is_acknowledged", false))
		if not acked and not token.is_empty() and _billing != null and _billing.has_method("acknowledgePurchase"):
			_billing.call("acknowledgePurchase", token)
		_grant_entitlement(token)
		found = true
	return found


func _on_purchase_acknowledged(_token: String) -> void:
	pass


func _on_purchase_error(response_id: int, _error_msg: String) -> void:
	_pending_purchase = false
	# 1 = USER_CANCELED
	if response_id == 1:
		purchase_feedback.emit(false, _tr("已取消支付。你仍可继续免费探索前两章。"))
	else:
		purchase_feedback.emit(false, _tr("支付未完成，请稍后重试。"))


func _grant_entitlement(purchase_token: String) -> void:
	var changed := not _unlocked
	_unlocked = true
	_save_cached_entitlement(purchase_token)
	if changed:
		entitlement_changed.emit(true)
	if _pending_after_unlock.is_valid():
		var cb := _pending_after_unlock
		_pending_after_unlock = Callable()
		cb.call()


func _save_cached_entitlement(purchase_token: String) -> void:
	var payload := {
		"sku": FULL_GAME_SKU,
		"unlocked": true,
		"token_sig": purchase_token.sha256_text(),
		"ts": int(Time.get_unix_time_from_system()),
	}
	var f := FileAccess.open_encrypted_with_pass(ENTITLEMENT_PATH, FileAccess.WRITE, ENTITLEMENT_KEY)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()


func _load_cached_entitlement() -> void:
	if not FileAccess.file_exists(ENTITLEMENT_PATH):
		return
	var f := FileAccess.open_encrypted_with_pass(ENTITLEMENT_PATH, FileAccess.READ, ENTITLEMENT_KEY)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d := parsed as Dictionary
		if bool(d.get("unlocked", false)) and String(d.get("sku", "")) == FULL_GAME_SKU:
			_unlocked = true


func _tr(text: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", text))
	return text
