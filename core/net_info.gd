## Elige qué IP local mostrar en el QR. Ordena de más a menos probable
## para una red hogareña: 192.168.x, 10.x, 172.16-31.x, otras IPv4.
class_name NetInfo
extends RefCounted

static func candidates(addresses: Array) -> Array:
	var buckets := [[], [], [], []]
	var seen := {}
	for a in addresses:
		var ip := str(a)
		if seen.has(ip):
			continue
		seen[ip] = true
		if not _is_ipv4(ip) or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168."):
			buckets[0].append(ip)
		elif ip.begins_with("10."):
			buckets[1].append(ip)
		elif _is_172_private(ip):
			buckets[2].append(ip)
		else:
			buckets[3].append(ip)
	var out := []
	for b in buckets:
		out.append_array(b)
	if out.is_empty():
		out.append("127.0.0.1")
	return out

static func controller_url(ip: String, port: int) -> String:
	return "http://%s:%d/" % [ip, port]

static func _is_ipv4(ip: String) -> bool:
	return ip.is_valid_ip_address() and not ip.contains(":")

static func _is_172_private(ip: String) -> bool:
	var parts := ip.split(".")
	return parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31
