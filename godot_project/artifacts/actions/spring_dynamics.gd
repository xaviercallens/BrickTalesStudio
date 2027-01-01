class_name SecondOrderSpring
extends RefCounted

## Solveur physique de dynamique du 2e ordre (ressort-amortisseur semi-implicite)
## pour des transitions articulaires continues en position ET en vitesse (C1).
##
## Paramètres physiques :
## - freq_hz (f)  : fréquence naturelle (réactivité : 2.5 = souple/cape, 5.5 = bras/sabre, 7.0 = rapide)
## - zeta    (z)  : amortissement (1.0 = critique sans rebond, 0.72 = léger rebond naturel/élan)
## - response (r) : anticipation / réponse initiale (0 = doux, 1.0 = nerveux, 1.5 = punchy)

var _k1: float = 0.0
var _k2: float = 0.0
var _k3: float = 0.0

var _xp: Vector3 = Vector3.ZERO
var _y: Vector3 = Vector3.ZERO
var _yd: Vector3 = Vector3.ZERO


func _init(freq_hz: float = 5.0, zeta: float = 0.82, response: float = 0.4, initial: Vector3 = Vector3.ZERO) -> void:
	configure(freq_hz, zeta, response)
	reset(initial)


func configure(freq_hz: float, zeta: float, response: float) -> void:
	var f := maxf(0.2, freq_hz)
	var pi_f := PI * f
	_k1 = zeta / pi_f
	_k2 = 1.0 / ((2.0 * pi_f) * (2.0 * pi_f))
	_k3 = (response * zeta) / (2.0 * pi_f)


func reset(val: Vector3) -> void:
	_xp = val
	_y = val
	_yd = Vector3.ZERO


func step(dt: float, target: Vector3) -> Vector3:
	if dt <= 0.00001:
		return _y
	var safe_dt := minf(dt, 0.05)
	var xd := (target - _xp) / safe_dt
	_xp = target
	# Clamp stabilité numérique pour éviter toute divergence même sur un pic de frame
	var k2_stable := maxf(_k2, maxf(safe_dt * safe_dt * 0.5 + safe_dt * _k1 * 0.5, safe_dt * _k1))
	_y = _y + safe_dt * _yd
	_yd = _yd + safe_dt * (target + _k3 * xd - _y - _k1 * _yd) / k2_stable
	return _y


func step_float(dt: float, target: float) -> float:
	return step(dt, Vector3(target, 0.0, 0.0)).x


func value() -> Vector3:
	return _y
