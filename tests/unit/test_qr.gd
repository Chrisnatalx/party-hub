## El addon QR genera una imagen con estructura de QR válida en Godot 4.8.
extends TestCase

const QRCode := preload("res://addons/kenyoni/qr_code/qr_code.gd")

func test_genera_imagen_qr() -> void:
	var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
	qr.put_byte("http://192.168.1.20:8080/".to_utf8_buffer())
	var img: Image = QRCode.generate_image(qr.encode(), 1)
	assert_eq(img.get_width(), img.get_height(), "cuadrado")
	assert_true(img.get_width() >= 21 + 8, "tamaño mínimo QR v1 + zona de silencio")
	assert_eq(img.get_pixel(0, 0), Color.WHITE, "zona de silencio")
	assert_eq(img.get_pixel(4, 4), Color.BLACK, "esquina del patrón de posición")
