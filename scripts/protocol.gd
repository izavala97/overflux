extends RefCounted

const Race := preload("res://scripts/race.gd")
const CODE_SIZE := 6
const HEADER_SIZE := 4
const CAR_SIZE := 21
const SNAPSHOT_SIZE := HEADER_SIZE + 2 * CAR_SIZE


static func valid_code(code: String) -> bool:
	return code.length() == CODE_SIZE and code.is_valid_int() and code[0] not in ["-", "+", "0"]


static func controls(axes: Array) -> PackedByteArray:
	return PackedByteArray([127 + roundi(axes[0] * 127), 127 + roundi(axes[1] * 127), int(axes[2])])


static func apply_controls(packet: PackedByteArray, axes: Array) -> bool:
	if packet.size() != 3 or packet[0] > 254 or packet[1] > 254 or packet[2] > 1:
		return false
	axes[0] = (packet[0] - 127) / 127.0
	axes[1] = (packet[1] - 127) / 127.0
	# Preserve a tap if two packets arrive in the same physics tick.
	axes[2] = axes[2] or packet[2] == 1
	return true


static func snapshot(race: Race) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SNAPSHOT_SIZE)
	# Byte zero is filled per recipient. Both players share the rest.
	data[1] = race.winner + 1
	data.encode_u16(2, ceili(race.countdown * 1000))
	var offset := HEADER_SIZE
	for car in race.cars:
		data[offset] = car.pilot | (2 if car.charge else 0)
		data.encode_float(offset + 1, car.distance)
		data.encode_float(offset + 5, car.lane)
		data.encode_float(offset + 9, car.speed)
		data.encode_float(offset + 13, car.angle)
		data.encode_float(offset + 17, car.boost)
		offset += CAR_SIZE
	return data


static func read_snapshot(data: PackedByteArray, race: Race) -> int:
	if data.size() != SNAPSHOT_SIZE or data[0] > 1 or data[1] > 2:
		return -1
	race.winner = data[1] - 1
	race.countdown = data.decode_u16(2) / 1000.0
	for i in 2:
		var offset := HEADER_SIZE + CAR_SIZE * i
		if data[offset] > 3:
			return -1
		if race.cars.size() <= i:
			race.add_car(data[offset] & 1)
		var car: Dictionary = race.cars[i]
		car.charge = (data[offset] & 2) != 0
		car.distance = data.decode_float(offset + 1)
		car.lane = data.decode_float(offset + 5)
		car.speed = data.decode_float(offset + 9)
		car.angle = data.decode_float(offset + 13)
		car.boost = data.decode_float(offset + 17)
		if not (is_finite(car.distance) and is_finite(car.lane) and is_finite(car.speed)
				and is_finite(car.angle) and is_finite(car.boost)):
			return -1
	return data[0]
