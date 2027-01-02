extends RefCounted
## Private loopback adapter for LanternTable. No wildcard address, discovery
## or relay. A new one-use invitation reclaims the same reserved seat.
const Fair := preload("res://scripts/lantern_fair.gd")
var listener := TCPServer.new()
var house
var invites := {}
var peers := []

func start(table) -> int:
	if house != null or table.data.is_empty() or listener.listen(0,"127.0.0.1") != OK:
		return -1
	house = table
	return listener.get_local_port()


func invite(identity: String) -> String:
	if house == null or identity not in house.data.ids:
		return ""
	var token := Fair.word()
	invites[identity] = token
	return token


func stop() -> void:
	listener.stop()
	for p in peers:
		p.socket.disconnect_from_host()
	peers.clear()
	invites.clear()
	house = null


func _receive(p: Dictionary, message: Dictionary) -> void:
	if p.ticket == "":
		var identity = invites.find_key(message.get("invite"))
		if identity != null:
			invites.erase(identity)
			p.ticket = house.bind(identity)
		else:
			p.socket.disconnect_from_host()
	elif not house.command(p.ticket,message):
		p.revision = -1
		p.reason = "Order refused. Check the latest table."


func poll() -> void:
	if listener.is_connection_available():
		var socket := listener.take_connection()
		if peers.size() >= 12:
			socket.disconnect_from_host()
		else:
			var stream := PacketPeerStream.new()
			stream.stream_peer = socket
			peers.append({"socket":socket,"stream":stream,"ticket":"","revision":-1,
				"reason":"","deadline":Time.get_ticks_msec()+5000})
	for p in peers.duplicate():
		p.socket.poll()
		if p.socket.get_status() != StreamPeerTCP.STATUS_CONNECTED or (p.ticket=="" and Time.get_ticks_msec()>p.deadline):
			peers.erase(p)
			p.socket.disconnect_from_host()
			continue
		if p.stream.get_available_packet_count()>0:
			var raw: PackedByteArray = p.stream.get_packet()
			var parser := JSON.new()
			if raw.size()>4096 or parser.parse(raw.get_string_from_utf8())!=OK or not parser.data is Dictionary:
				p.socket.disconnect_from_host()
				continue
			_receive(p,parser.data)
	for p in peers:
		if p.ticket == "" or p.revision == house.data.revision:
			continue
		var v: Dictionary = house.view(p.ticket)
		if v.is_empty():
			p.socket.disconnect_from_host()
			continue
		v.reason = p.reason
		if p.stream.put_packet(JSON.stringify(v).to_utf8_buffer()) == OK:
			p.revision = v.revision
			p.reason = ""
		else:
			p.socket.disconnect_from_host()
