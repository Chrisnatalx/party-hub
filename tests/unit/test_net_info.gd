## Tests de NetInfo: elegir la IP privada más probable.
extends TestCase

func test_ordena_por_probabilidad_y_descarta_loopback_ipv6_y_linklocal() -> void:
	var ips := ["fe80::1", "127.0.0.1", "172.20.1.5", "10.0.0.4", "192.168.1.20", "169.254.3.3", "8.8.4.4"]
	assert_eq(NetInfo.candidates(ips), ["192.168.1.20", "10.0.0.4", "172.20.1.5", "8.8.4.4"])

func test_172_fuera_de_rango_privado_va_al_final() -> void:
	assert_eq(NetInfo.candidates(["172.32.0.1", "172.16.0.9"]), ["172.16.0.9", "172.32.0.1"])

func test_sin_red_devuelve_localhost() -> void:
	assert_eq(NetInfo.candidates(["127.0.0.1", "::1"]), ["127.0.0.1"])

func test_url_del_control() -> void:
	assert_eq(NetInfo.controller_url("192.168.1.20", 8080), "http://192.168.1.20:8080/")

func test_sin_duplicados() -> void:
	assert_eq(NetInfo.candidates(["192.168.1.5", "10.0.0.2", "192.168.1.5", "10.0.0.2"]), ["192.168.1.5", "10.0.0.2"])
