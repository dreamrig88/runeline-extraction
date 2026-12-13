extends Control
## Phase 0 Boot & Cross-Platform Smoke Scene.
## Verifies SSOT JSON bundling, safe-area insets, touch button input, and SaveV1 roundtrip.

@onready var _status_label: Label = $SafeMargin/VBox/StatusLabel
@onready var _save_button: Button = $SafeMargin/VBox/SaveTestButton

var _boot_summary: String = ""

func _ready() -> void:
	_save_button.pressed.connect(_on_save_test_pressed)
	PlatformAdapter.back_requested.connect(_on_back_requested)
	_run_boot_diagnostics()

func _run_boot_diagnostics() -> void:
	var rules := PlatformAdapter.load_json_resource("res://data/rules.json")
	var modules := PlatformAdapter.load_json_resource("res://data/modules.json")
	var relics := PlatformAdapter.load_json_resource("res://data/relics.json")
	var waves := PlatformAdapter.load_json_resource("res://data/waves.json")
	var upgrades := PlatformAdapter.load_json_resource("res://data/meta_upgrades.json")

	var insets := PlatformAdapter.get_safe_area_insets()
	var saved := PlatformAdapter.load_state_dict()
	var counter: int = int(saved.get("smoke_counter", 0))

	_boot_summary = "\n".join([
		"运行平台: %s" % PlatformAdapter.get_platform_tag(),
		"数据版本: %s | 棋盘: %dx%d | 精度: %d" % [
			str(rules.get("data_version", "ERR")),
			int(rules.get("grid_cols", 0)),
			int(rules.get("grid_rows", 0)),
			int(rules.get("fixed_scale", 0))
		],
		"SSOT 表校验: 模块=%d | 奇物=%d | 波次=%d | 升级线=%d" % [
			modules.get("modules", []).size(),
			relics.get("relics", []).size(),
			waves.get("waves", []).size(),
			upgrades.get("upgrades", []).size()
		],
		"安全区边距(px): top=%d bottom=%d left=%d right=%d" % [
			int(insets.get("top", 0)),
			int(insets.get("bottom", 0)),
			int(insets.get("left", 0)),
			int(insets.get("right", 0))
		],
		"SaveV1 持久化计数: %d" % counter
	])
	_status_label.text = _boot_summary

func _on_save_test_pressed() -> void:
	var saved := PlatformAdapter.load_state_dict()
	var next_val: int = int(saved.get("smoke_counter", 0)) + 1
	saved["save_version"] = 1
	saved["smoke_counter"] = next_val
	var ok := PlatformAdapter.save_state_dict(saved)
	_run_boot_diagnostics()
	_status_label.text += "\n最近落盘: %s (count=%d)" % ["OK" if ok else "FAIL", next_val]

func _on_back_requested() -> void:
	_status_label.text += "\n捕获 Android 返回键事件 (Phase 0 安全拦截)"
