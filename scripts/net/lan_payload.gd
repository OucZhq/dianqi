## 联机载荷：开局同步（棋盘 / 规则 / 地形 / 盘面）与状态快照的编解码
## 两种玩法共用同一套思路：房主发、客机解析；不碰网络，便于无头自检直接跑往返。
class_name LanPayload
extends RefCounted

const VERSION := 1

# ---------------- 地形对局 ----------------

static func terrain_start(board_size: int, ruleset: String, templates: Array, instances: Array, state: Dictionary) -> Dictionary:
	return {
		"version": VERSION,
		"boardSize": board_size,
		"ruleset": "gomoku" if ruleset == "gomoku" else "go",
		"templates": _used_templates(templates, instances),
		"instances": _pack_instances(instances),
		"state": state.duplicate(true),
	}

## builtin_templates：客机本地的内置模板（「山」人人都有，不随包走）
static func terrain_parse(payload: Dictionary, builtin_templates: Array) -> Dictionary:
	var parsed := TerrainIO.parse_setup_payload(payload)
	if not parsed["ok"]:
		return {"ok": false, "error": "房主的布阵无法解析：" + str(parsed["error"])}
	var tpls: Array = builtin_templates.duplicate(true)
	for t in parsed["templates"]:
		tpls.append(t)
	var ids := {}
	for t in tpls:
		ids[str(t.get("id", ""))] = str(t.get("name", ""))
	for inst in parsed["instances"]:
		var tid := str(inst.get("templateId", ""))
		if not ids.has(tid):
			return {"ok": false, "error": "缺少房主用到的模板「" + tid + "」，无法同步布阵。"}
	var st := TerrainIO.normalize_state(payload.get("state", {}), int(parsed["boardSize"]))
	if not st["ok"]:
		return {"ok": false, "error": "房主的盘面状态无法解析：" + str(st["error"])}
	return {
		"ok": true,
		"boardSize": int(parsed["boardSize"]),
		"ruleset": "gomoku" if str(payload.get("ruleset", "go")) == "gomoku" else "go",
		"templates": tpls,
		"instances": parsed["instances"],
		"state": st["state"],
	}

# ---------------- 特殊形状棋盘 ----------------

static func free_start(board_type: String, board_size: int, ruleset: String, state: Dictionary) -> Dictionary:
	return {
		"version": VERSION,
		"boardType": board_type,
		"boardSize": board_size,
		"ruleset": ruleset,
		"state": state.duplicate(true),
	}

static func free_parse(payload: Dictionary) -> Dictionary:
	var t := str(payload.get("boardType", "triangle"))
	if t != "triangle" and t != "hex":
		return {"ok": false, "error": "未知棋盘形状：" + t}
	var geom := BoardGeometry.build_board(t, int(payload.get("boardSize", 6)))
	var st := normalize_board_state(payload.get("state", {}), int(geom["n"]))
	if not st["ok"]:
		return {"ok": false, "error": str(st["error"])}
	return {
		"ok": true,
		"boardType": str(geom["type"]),
		"boardSize": int(geom["size"]),
		"geom": geom,
		"ruleset": "gomoku" if str(payload.get("ruleset", "go")) == "gomoku" else "go",
		"state": st["state"],
	}

## 纯盘状态还原：JSON 里数字会变 float、字典键会变字符串，这里统一压回内核要的 int
static func normalize_board_state(raw, n: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "error": "盘面状态缺失。"}
	var board := _read_board(raw.get("board", []), n)
	if board.is_empty():
		return {"ok": false, "error": "盘面长度不是 " + str(n) + "。"}
	var turn := int(raw.get("turn", BoardGame.BLACK))
	if turn != BoardGame.BLACK and turn != BoardGame.WHITE:
		return {"ok": false, "error": "轮到方无效。"}
	var caps_raw = raw.get("caps", {})
	var caps := {BoardGame.BLACK: 0, BoardGame.WHITE: 0}
	if typeof(caps_raw) == TYPE_DICTIONARY:
		caps[BoardGame.BLACK] = int(caps_raw.get(BoardGame.BLACK, caps_raw.get("1", 0)))
		caps[BoardGame.WHITE] = int(caps_raw.get(BoardGame.WHITE, caps_raw.get("2", 0)))
	var baseline := _read_board(raw.get("ko_baseline", []), n)
	if baseline.is_empty():
		baseline = board.duplicate()
	return {
		"ok": true,
		"state": {
			"board": board,
			"turn": turn,
			"caps": caps,
			"passes": maxi(int(raw.get("passes", 0)), 0),
			"ko_baseline": baseline,
			"ko_hash": BoardGame.join_arr(baseline, ","),
			"move_no": maxi(int(raw.get("move_no", 0)), 0),
			"log": _normalize_log(raw.get("log", [])),
			"last_move": _normalize_last(raw.get("last_move", null)),
			"stats": _normalize_stats(raw.get("stats", {})),
			"ended": bool(raw.get("ended", false)),
			"ended_at": str(raw.get("ended_at", "")),
		},
	}

# ---------------- 内部 ----------------

static func _used_templates(templates: Array, instances: Array) -> Array:
	var used := {}
	for inst in instances:
		if typeof(inst) == TYPE_DICTIONARY:
			used[str(inst.get("templateId", ""))] = true
	var out: Array = []
	for t in templates:
		if typeof(t) != TYPE_DICTIONARY or bool(t.get("builtin", false)):
			continue
		if not used.has(str(t.get("id", ""))):
			continue
		var c: Dictionary = t.duplicate(true)
		c.erase("builtin")
		out.append(c)
	return out

static func _pack_instances(instances: Array) -> Array:
	var out: Array = []
	for inst in instances:
		if typeof(inst) != TYPE_DICTIONARY:
			continue
		out.append({
			"uid": str(inst.get("uid", "inst_lan_" + str(out.size()))),
			"templateId": str(inst.get("templateId", "")),
			"cx": int(inst.get("cx", 0)),
			"cy": int(inst.get("cy", 0)),
		})
	return out

static func _read_board(raw, n: int) -> Array:
	if typeof(raw) != TYPE_ARRAY or raw.size() != n:
		return []
	var out: Array = []
	for v in raw:
		var iv := int(v)
		out.append(iv)
	return out

static func _normalize_log(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for i in range(raw.size()):
		var m = raw[i]
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var rec := {
			"no": int(m.get("no", out.size() + 1)),
			"color": int(m.get("color", BoardGame.BLACK)),
			"type": str(m.get("type", "stone")),
			"captured": int(m.get("captured", 0)),
		}
		if rec["type"] == "stone":
			rec["x"] = int(m.get("x", 0))
			rec["label"] = m.get("label", null)
		out.append(rec)
	return out

static func _normalize_last(raw) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	return {
		"x": int(raw.get("x", 0)),
		"color": int(raw.get("color", BoardGame.BLACK)),
		"captured": int(raw.get("captured", 0)),
	}

static func _normalize_stats(raw) -> Dictionary:
	var stats := {
		"illegal": {"terrain": 0, "occupied": 0, "ko": 0, "suicide": 0, "out": 0},
		"captures": 0, "suicides": 0, "ko_blocked": 0, "illegal_moves": 0,
	}
	if typeof(raw) != TYPE_DICTIONARY:
		return stats
	var ill = raw.get("illegal", {})
	if typeof(ill) == TYPE_DICTIONARY:
		for k in stats["illegal"].keys():
			stats["illegal"][k] = int(ill.get(k, 0))
	for k in ["captures", "suicides", "ko_blocked", "illegal_moves"]:
		stats[k] = int(raw.get(k, 0))
	return stats
