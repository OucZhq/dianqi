## 局域网联机传输层（ENet）：开房 / 加入 / 断开 + 一条通用消息管道
## 房主是唯一的权威端：客机把落子 / 虚着 / 悔棋当意图上报，房主校验后广播完整快照。
## 场景只关心 message 里的 topic，不直接碰 MultiplayerAPI。
extends Node

signal changed
signal peer_joined(id: int)
signal peer_left(id: int)
signal connected_ok
signal connect_failed(message: String)
signal host_left(message: String)
signal message(topic: String, payload: Dictionary, from_peer: int)

enum Role { NONE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 1

var role: int = Role.NONE
var remote_id := 0
var status := "未联机"
var port := DEFAULT_PORT
var host_ip := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_host() -> bool:
	return role == Role.HOST

func is_client() -> bool:
	return role == Role.CLIENT

func active() -> bool:
	return role != Role.NONE

## 房主看「对手是否进来」，客机看「是否连上房主」
func linked() -> bool:
	return remote_id != 0

func host_room(p: int = DEFAULT_PORT) -> Dictionary:
	if active():
		leave("房间已关闭")
	var use_port := clampi(p, 1024, 65535)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(use_port, MAX_CLIENTS)
	if err != OK:
		return {"ok": false, "error": "开房失败：端口 " + str(use_port) + " 不可用（错误码 " + str(err) + "）。换一个端口再试。"}
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	port = use_port
	host_ip = ""
	remote_id = 0
	_set_status("房间已开 · 等待对手加入")
	return {"ok": true}

func join_room(ip: String, p: int = DEFAULT_PORT) -> Dictionary:
	if active():
		leave("已断开")
	var target := ip.strip_edges()
	if target == "":
		return {"ok": false, "error": "请先填房主的 IP 地址。"}
	var use_port := clampi(p, 1024, 65535)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target, use_port)
	if err != OK:
		return {"ok": false, "error": "连接失败：地址 " + target + ":" + str(use_port) + " 不可用（错误码 " + str(err) + "）。"}
	multiplayer.multiplayer_peer = peer
	role = Role.CLIENT
	port = use_port
	host_ip = target
	remote_id = 0
	_set_status("正在连接 " + target + ":" + str(use_port) + " …")
	return {"ok": true}

## 关掉连接并回到单机；reason 会显示在状态里
func leave(reason: String = "未联机") -> void:
	var was_active := active()
	role = Role.NONE
	remote_id = 0
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if was_active or status != reason:
		_set_status(reason)

## 房主广播 / 客机上报，统一入口
func send(topic: String, payload: Dictionary) -> bool:
	if not linked():
		return false
	if is_host():
		_game_message.rpc(topic, payload)
		return true
	if is_client():
		_game_message.rpc_id(1, topic, payload)
		return true
	return false

func _set_status(text: String) -> void:
	status = text
	changed.emit()

# ---------------- 连接事件 ----------------

func _on_peer_connected(id: int) -> void:
	if role != Role.HOST:
		return
	if remote_id != 0 and remote_id != id:
		# 只留一个对手，多连进来的直接踢掉
		var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if peer != null:
			peer.disconnect_peer(id)
		return
	remote_id = id
	_set_status("对手已加入 · 你执黑")
	peer_joined.emit(id)

func _on_peer_disconnected(id: int) -> void:
	if role != Role.HOST or id != remote_id:
		return
	remote_id = 0
	_set_status("对手已断开 · 房间仍在，可等待重连")
	peer_left.emit(id)

func _on_connected_to_server() -> void:
	if role != Role.CLIENT:
		return
	remote_id = 1
	_set_status("已连接房主 · 你执白")
	connected_ok.emit()

func _on_connection_failed() -> void:
	if role != Role.CLIENT:
		return
	var msg := "连接失败：房主没开房，或 IP / 端口不对，或被防火墙拦下。"
	leave(msg)
	connect_failed.emit(msg)

func _on_server_disconnected() -> void:
	if role != Role.CLIENT:
		return
	var msg := "房主已断开，联机结束。"
	leave(msg)
	host_left.emit(msg)

# ---------------- 消息管道 ----------------

@rpc("any_peer", "call_remote", "reliable")
func _game_message(topic: String, payload: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	message.emit(topic, payload, from)

# ---------------- 地址 ----------------

## 展示给房主看的本机局域网地址：排除回环、链路本地与 IPv6
func local_addresses() -> Array:
	var out: Array = []
	for raw in IP.get_local_addresses():
		var s := str(raw)
		if s.contains(":"):
			continue
		if s.begins_with("127.") or s.begins_with("169.254.") or s == "0.0.0.0":
			continue
		out.append(s)
	out.sort()
	return out
