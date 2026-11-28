class_name PersonModel
## Builds the meshes of one office worker from a Look: one merged mesh per body part, each part with
## its own pivot so the Person can animate it, plus the box that serves as that part's hitbox.
##
## Model space: origin on the floor between the feet, +Y up, the person faces +Z.
## Part keys: hips, torso, head, arm_l, fore_l, arm_r, fore_r, thigh_l, shin_l, thigh_r, shin_r
## (_l = +X side, _r = -X side).

const PARTS := ["hips", "torso", "head", "arm_l", "fore_l", "arm_r", "fore_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]


## Body proportions (metres), scaled by height and build.
static func dims(L: Dictionary) -> Dictionary:
	var s: float = L.height
	var f: bool = L.female
	var b: float = L.build
	var tw := 1.0 + (b - 1.0) * 0.9  # torso width factor
	var td := 1.0 + (b - 1.0) * 1.1  # torso depth factor
	var lw := 1.0 + (b - 1.0) * 0.7  # limb thickness factor
	var d := {
		"s": s, "tw": tw, "td": td, "lw": lw,
		"hip_y": 0.93 * s, "thigh": 0.44 * s, "shin": 0.44 * s, "upper": 0.30 * s, "fore": 0.27 * s,
		"chest_w": (0.165 if f else 0.19) * tw * s, "chest_d": (0.105 if f else 0.11) * td * s,
		"waist_w": (0.135 if f else 0.16) * tw * s, "waist_d": 0.095 * td * s,
		"hip_w": (0.165 if f else 0.155) * tw * s, "hip_d": 0.105 * td * s,
		"arm_r": 0.045 * lw * s, "fore_r": 0.036 * lw * s,
		"thigh_r": 0.075 * lw * (1.08 if f else 1.0) * s, "shin_r": 0.05 * lw * s,
		"belly": b >= 1.3,
	}
	d["hip_x"] = d.hip_w * 0.55
	d["shoulder_x"] = d.chest_w * 0.98
	return d


static func _e(pos: Vector3, radii: Vector3, mat: Material, rot := Vector3.ZERO, segs := 12) -> Dictionary:
	return Shapes.psph(pos, 1.0, mat, radii, segs, rot)


## Tapered tube from a (radius ra) to b (radius rb).
static func _t(a: Vector3, b: Vector3, ra: float, rb: float, mat: Material, segs := 10) -> Dictionary:
	var up := (a - b).normalized()
	var q := Quaternion(Vector3.UP, up) if up.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	return {"mesh": Shapes.cyl(rb, a.distance_to(b), segs, ra), "xf": Transform3D(Basis(q), (a + b) * 0.5), "mat": mat, "col": false}


## Cone / cylinder standing on the Y axis, optionally squashed in Z (elliptical cross-section).
static func _cone(pos: Vector3, r_top: float, r_bottom: float, length: float, mat: Material, zscale := 1.0, segs := 16) -> Dictionary:
	return {"mesh": Shapes.cyl(r_bottom, length, segs, r_top), "xf": Transform3D(Basis.from_scale(Vector3(1, 1, zscale)), pos), "mat": mat, "col": false}


## z of the front surface of the torso at height y (torso-pivot space), so decorations sit on it.
static func _front(d: Dictionary, y: float) -> float:
	var s: float = d.s
	var abd: float = d.waist_d * sqrt(maxf(0.0, 1.0 - pow((y - 0.10 * s) / (0.15 * s), 2)))
	var chest: float = d.chest_d * sqrt(maxf(0.0, 1.0 - pow((y - 0.32 * s) / (0.19 * s), 2)))
	var z := maxf(abd, chest)
	if d.belly:
		z = maxf(z, d.waist_d * 0.55 + d.waist_d * 0.85 * sqrt(maxf(0.0, 1.0 - pow((y - 0.07 * s) / (0.16 * s), 2))))
	return z


static func build(L: Dictionary) -> Dictionary:
	var d := dims(L)
	var s: float = d.s
	var P := {}
	for k in PARTS:
		P[k] = []
	var labels: Array = []

	var skin := Mats.solid(L.skin)
	var skin_shade := Mats.solid((L.skin as Color).darkened(0.15))
	var hairm := Mats.solid(L.hair_color)
	var top := Mats.solid(L.top_color)
	var top_dark := Mats.solid((L.top_color as Color).darkened(0.22))
	var top_light := Mats.solid((L.top_color as Color).lightened(0.35))
	var bot := Mats.solid(L.bottom_color)
	var bot_dark := Mats.solid((L.bottom_color as Color).darkened(0.35))
	var shoe := Mats.solid(L.shoe)
	var white := Mats.solid(Color(0.95, 0.95, 0.95))
	var dark := Mats.solid(Color(0.05, 0.05, 0.06))
	var is_top: String = L.top
	var blazer: bool = L.blazer
	var long_sleeves := is_top in ["shirt", "blouse", "hoodie", "dress"] or blazer
	var sleeve_mat: Material = Mats.solid(L.blazer_color) if blazer else top
	var torso_mat: Material = sleeve_mat
	var baggy: bool = L.bottom == "baggy"
	var f: bool = L.female

	# ---- hips: pelvis, belt, skirt -----------------------------------------------------------
	var H: Array = P.hips
	H.append(_e(Vector3.ZERO, Vector3(d.hip_w, 0.11 * s, d.hip_d), bot))
	if L.bottom in ["trousers", "baggy", "shorts"]:
		var belt := Mats.solid(Color(0.10, 0.07, 0.05))
		H.append(_e(Vector3(0, 0.085 * s, 0), Vector3(d.waist_w * 1.03, 0.017 * s, d.waist_d * 1.05), belt))
		H.append(_e(Vector3(0, 0.085 * s, d.waist_d * 1.02), Vector3(0.012 * s, 0.011 * s, 0.006 * s), Mats.solid(Color(0.8, 0.7, 0.3))))
	if L.bottom in ["skirt", "dress"]:
		var len := 0.40 * s
		H.append(_cone(Vector3(0, 0.07 * s - len * 0.5, 0), d.hip_w * 1.02, d.hip_w * 1.28, len, bot, d.hip_d / d.hip_w))

	# ---- torso -------------------------------------------------------------------------------
	var T: Array = P.torso
	T.append(_e(Vector3(0, 0.10 * s, 0), Vector3(d.waist_w, 0.15 * s, d.waist_d), torso_mat))
	T.append(_e(Vector3(0, 0.32 * s, 0), Vector3(d.chest_w, 0.19 * s, d.chest_d), torso_mat))
	if d.belly:
		T.append(_e(Vector3(0, 0.07 * s, d.waist_d * 0.55), Vector3(d.waist_w * 0.85, 0.16 * s, d.waist_d * 0.85), torso_mat))
	if f and is_top != "hoodie":
		for sx in [-1.0, 1.0]:
			T.append(_e(Vector3(sx * 0.052 * s, 0.30 * s, d.chest_d * 0.8), Vector3(0.05 * s, 0.05 * s, 0.045 * s), torso_mat))
	T.append(_e(Vector3(0, 0.485 * s, 0), Vector3(0.075 * s * d.tw, 0.045 * s, 0.06 * s), torso_mat))  # trapezius
	var neck_front: float = d.chest_d * 0.5
	match is_top:
		"shirt", "polo", "blouse":
			T.append(_e(Vector3(0, 0.50 * s, 0.012 * s), Vector3(0.072 * s, 0.022 * s, 0.062 * s), top_light if not blazer else Mats.solid(L.top_color)))  # collar
			if not blazer:
				for i in 4:
					var y := (0.16 + i * 0.075) * s
					T.append(_e(Vector3(0, y, _front(d, y) + 0.002), Vector3(0.0065 * s, 0.0065 * s, 0.004 * s), white, Vector3.ZERO, 6))
		"hoodie":
			T.append(_e(Vector3(0, 0.505 * s, -0.075 * s), Vector3(0.125 * s, 0.085 * s, 0.085 * s), top_dark))  # bunched hood
			T.append(_e(Vector3(0, 0.50 * s, 0.01 * s), Vector3(0.078 * s, 0.026 * s, 0.07 * s), top_dark))  # neck opening ring
			for sx in [-1.0, 1.0]:
				T.append(_t(Vector3(sx * 0.03 * s, 0.47 * s, _front(d, 0.47 * s)), Vector3(sx * 0.034 * s, 0.30 * s, _front(d, 0.30 * s) + 0.004), 0.004 * s, 0.004 * s, white, 6))
			var pz := _front(d, 0.075 * s)
			T.append(_e(Vector3(0, 0.075 * s, pz * 0.97), Vector3(d.waist_w * 0.7, 0.055 * s, 0.03 * s), top_dark))  # kangaroo pocket
		"tshirt":
			T.append(_e(Vector3(0, 0.50 * s, 0.012 * s), Vector3(0.066 * s, 0.02 * s, 0.058 * s), top_dark))  # neckline
	if L.tie:
		var tie := Mats.solid(L.tie_color)
		T.append(_e(Vector3(0, 0.452 * s, _front(d, 0.452 * s) + 0.004), Vector3(0.019 * s, 0.02 * s, 0.014 * s), tie))
		T.append(_e(Vector3(0, 0.33 * s, _front(d, 0.33 * s) + 0.008), Vector3(0.023 * s, 0.125 * s, 0.009 * s), tie))
	if blazer:
		var shirt := Mats.solid(L.top_color)
		T.append(_e(Vector3(0, 0.40 * s, _front(d, 0.40 * s) - 0.002), Vector3(0.05 * s, 0.10 * s, 0.02 * s), shirt))
		for sx in [-1.0, 1.0]:
			T.append(_e(Vector3(sx * 0.062 * s, 0.38 * s, _front(d, 0.38 * s) + 0.002), Vector3(0.03 * s, 0.11 * s, 0.012 * s), Mats.solid((L.blazer_color as Color).darkened(0.2)), Vector3(0, 0, sx * 0.32)))
	if L.badge:
		var lan := Mats.solid(Color(0.15, 0.35, 0.65))
		for sx in [-1.0, 1.0]:
			T.append(_t(Vector3(sx * 0.05 * s, 0.50 * s, 0.03 * s), Vector3(0, 0.27 * s, _front(d, 0.27 * s) + 0.004), 0.004 * s, 0.004 * s, lan, 6))
		T.append(_e(Vector3(0, 0.25 * s, _front(d, 0.25 * s) + 0.007), Vector3(0.03 * s, 0.042 * s, 0.003 * s), white))
		T.append(_e(Vector3(0, 0.262 * s, _front(d, 0.262 * s) + 0.0105), Vector3(0.026 * s, 0.01 * s, 0.002 * s), lan))
	if L.slogan != "":
		var c := Color(0.95, 0.95, 0.9) if (L.top_color as Color).get_luminance() < 0.45 else Color(0.08, 0.08, 0.1)
		var y := 0.27 * s
		labels.append({"text": L.slogan, "pos": Vector3(0, y, _front(d, y) + 0.003), "width": d.chest_w * 1.55, "color": c})

	# ---- head --------------------------------------------------------------------------------
	_head(P.head, L, d, skin, skin_shade, hairm, dark, white)

	# ---- arms (+X = _l, -X = _r) ---------------------------------------------------------------
	var short_sleeves := is_top in ["tshirt", "polo"] and not blazer
	var sleeve_k := 1.18 if is_top == "hoodie" else 1.0
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var A: Array = P["arm_l" if side == 0 else "arm_r"]
		var F: Array = P["fore_l" if side == 0 else "fore_r"]
		var ar: float = d.arm_r * sleeve_k
		var fr: float = d.fore_r * sleeve_k
		A.append(_e(Vector3.ZERO, Vector3(ar * 1.08, ar * 1.05, ar * 1.08), sleeve_mat))  # shoulder
		if short_sleeves:
			var cut: float = d.upper * 0.5
			A.append(_t(Vector3.ZERO, Vector3(0, -cut, 0), ar, ar * 1.0, sleeve_mat))
			A.append(_t(Vector3(0, -cut, 0), Vector3(0, -d.upper, 0), ar * 0.92, ar * 0.84, skin))
			F.append(_e(Vector3.ZERO, Vector3(ar * 0.86, ar * 0.86, ar * 0.86), skin))
			F.append(_t(Vector3.ZERO, Vector3(0, -d.fore, 0), fr * 1.05, fr * 0.8, skin))
		else:
			A.append(_t(Vector3.ZERO, Vector3(0, -d.upper, 0), ar, ar * 0.88, sleeve_mat))
			F.append(_e(Vector3.ZERO, Vector3(ar * 0.9, ar * 0.9, ar * 0.9), sleeve_mat))
			F.append(_t(Vector3.ZERO, Vector3(0, -d.fore * 0.86, 0), fr * 1.1, fr * 1.0, sleeve_mat))
			var cuff: Material = top_dark if is_top == "hoodie" else Mats.solid((L.top_color as Color).lightened(0.2))
			F.append(_t(Vector3(0, -d.fore * 0.84, 0), Vector3(0, -d.fore * 0.93, 0), fr * 1.05, fr * 1.0, cuff))
			F.append(_t(Vector3(0, -d.fore * 0.93, 0), Vector3(0, -d.fore, 0), fr * 0.82, fr * 0.78, skin))
		# hand: palm, thumb, fingers
		var hand_y: float = -d.fore - 0.045 * s
		F.append(_e(Vector3(0, hand_y, 0), Vector3(0.036 * s, 0.056 * s, 0.021 * s), skin))
		F.append(_e(Vector3(-sx * 0.03 * s, hand_y + 0.02 * s, 0.012 * s), Vector3(0.012 * s, 0.03 * s, 0.012 * s), skin, Vector3(0, 0, sx * 0.4)))
		F.append(_e(Vector3(0, hand_y - 0.04 * s, 0.002 * s), Vector3(0.03 * s, 0.032 * s, 0.015 * s), skin_shade))
		if side == 0 and L.kind != "programmer" and (L.skin as Color).get_luminance() > 0.0 and int(L.height * 1000) % 3 == 0:
			F.append(_t(Vector3(0, -d.fore * 0.9, 0), Vector3(0, -d.fore * 0.97, 0), fr * 1.12, fr * 1.12, dark))  # wristwatch

	# ---- legs ---------------------------------------------------------------------------------
	var shorts: bool = L.bottom == "shorts"
	var skirty: bool = L.bottom in ["skirt", "dress"]
	var leg_k := 1.3 if baggy else 1.0
	var sock := Mats.solid(Color(0.92, 0.92, 0.92))
	var tights: Material = Mats.solid((L.skin as Color).darkened(0.05)) if skirty else skin
	var sneaker: bool = L.kind == "programmer"
	for side in 2:
		var Th: Array = P["thigh_l" if side == 0 else "thigh_r"]
		var Sh: Array = P["shin_l" if side == 0 else "shin_r"]
		var tr: float = d.thigh_r * leg_k
		var sr: float = d.shin_r * (leg_k * 1.1 if baggy else 1.0)
		Th.append(_e(Vector3.ZERO, Vector3(tr * 1.12, tr * 1.1, tr * 1.12), bot))
		if shorts:
			Th.append(_t(Vector3.ZERO, Vector3(0, -d.thigh * 0.62, 0), tr, tr * 0.92, bot))
			Th.append(_t(Vector3(0, -d.thigh * 0.62, 0), Vector3(0, -d.thigh, 0), tr * 0.8, d.shin_r * 1.05, skin))
			Sh.append(_e(Vector3.ZERO, Vector3(d.shin_r * 1.1, d.shin_r * 1.1, d.shin_r * 1.1), skin))
			Sh.append(_t(Vector3.ZERO, Vector3(0, -d.shin * 0.8, 0), d.shin_r * 1.05, d.shin_r * 0.72, skin))
			Sh.append(_t(Vector3(0, -d.shin * 0.78, 0), Vector3(0, -d.shin * 0.97, 0), d.shin_r * 0.8, d.shin_r * 0.78, sock))
		else:
			Th.append(_t(Vector3.ZERO, Vector3(0, -d.thigh, 0), tr, tr * (0.86 if baggy else 0.78), bot))
			var knee: Material = bot if not skirty else tights
			Sh.append(_e(Vector3.ZERO, Vector3(sr * 1.12, sr * 1.1, sr * 1.12), knee))
			Sh.append(_t(Vector3.ZERO, Vector3(0, -d.shin * 0.93, 0), sr * 1.05, sr * (1.2 if baggy else 0.9), knee))
			if not skirty:
				Sh.append(_t(Vector3(0, -d.shin * 0.9, 0), Vector3(0, -d.shin * 0.98, 0), sr * (1.22 if baggy else 0.92), sr * (1.22 if baggy else 0.92), bot_dark))  # hem
		# shoe
		var ank := Vector3(0, -d.shin + 0.012 * s, 0.045 * s)
		if sneaker:
			Sh.append(_e(ank + Vector3(0, 0.004 * s, 0), Vector3(0.05 * s, 0.037 * s, 0.125 * s), shoe))
			Sh.append(_e(ank + Vector3(0, -0.022 * s, 0.004 * s), Vector3(0.052 * s, 0.014 * s, 0.13 * s), white))
		else:
			Sh.append(_e(ank, Vector3(0.046 * s, 0.036 * s, 0.12 * s), shoe))
			Sh.append(_e(ank + Vector3(0, -0.025 * s, -0.06 * s), Vector3(0.04 * s, 0.014 * s, 0.04 * s), Mats.solid((L.shoe as Color).darkened(0.4))))  # heel

	var model := {"dims": d, "parts": P, "labels": labels, "boxes": _boxes(d, L)}
	return model


static func _head(H: Array, L: Dictionary, d: Dictionary, skin: Material, shade: Material, hairm: Material, dark: Material, white: Material) -> void:
	var s: float = d.s
	var f: bool = L.female
	var hw := (0.078 if f else 0.084) * s
	H.append(_t(Vector3(0, 0.01 * s, 0), Vector3(0, -0.05 * s, 0), 0.04 * s * (d.lw * 0.5 + 0.5), 0.046 * s * (d.lw * 0.5 + 0.5), skin))  # neck
	H.append(_e(Vector3(0, 0.10 * s, 0.004 * s), Vector3(hw, 0.105 * s, 0.096 * s), skin, Vector3.ZERO, 14))  # skull
	H.append(_e(Vector3(0, 0.055 * s, 0.03 * s), Vector3(hw * 0.88, 0.062 * s, 0.07 * s), skin, Vector3.ZERO, 12))  # jaw / chin
	if d.belly:
		H.append(_e(Vector3(0, 0.04 * s, 0.035 * s), Vector3(hw * 0.98, 0.05 * s, 0.07 * s), skin))  # fuller cheeks
	for sx in [-1.0, 1.0]:
		H.append(_e(Vector3(sx * hw * 0.99, 0.10 * s, 0.0), Vector3(0.011 * s, 0.026 * s, 0.016 * s), shade, Vector3.ZERO, 8))  # ears
		H.append(_e(Vector3(sx * 0.034 * s, 0.115 * s, 0.087 * s), Vector3(0.012 * s, 0.011 * s, 0.008 * s), white, Vector3.ZERO, 8))  # eye white
		H.append(_e(Vector3(sx * 0.034 * s, 0.115 * s, 0.093 * s), Vector3(0.0065 * s, 0.0075 * s, 0.004 * s), dark, Vector3.ZERO, 8))  # pupil
		H.append(_e(Vector3(sx * 0.034 * s, 0.138 * s, 0.088 * s), Vector3(0.016 * s, 0.0045 * s, 0.005 * s), hairm if (L.hair != "bald") else shade, Vector3(0, 0, -sx * 0.1), 8))  # brow
	H.append(_e(Vector3(0, 0.094 * s, 0.1 * s), Vector3(0.013 * s, 0.02 * s, 0.015 * s), shade, Vector3.ZERO, 8))  # nose
	var lip := Mats.solid(Color(0.7, 0.2, 0.25)) if L.lipstick else Mats.solid((L.skin as Color).darkened(0.28))
	H.append(_e(Vector3(0, 0.058 * s, 0.09 * s), Vector3(0.021 * s, 0.0055 * s, 0.006 * s), lip, Vector3.ZERO, 8))  # mouth

	# hair
	var hm := hairm
	if L.cap:
		hm = Mats.solid(L.cap_color)
		H.append(_e(Vector3(0, 0.145 * s, -0.005 * s), Vector3(hw * 1.06, 0.075 * s, 0.106 * s), hm))
		H.append(_e(Vector3(0, 0.138 * s, 0.092 * s), Vector3(0.07 * s, 0.009 * s, 0.062 * s), hm, Vector3(0.12, 0, 0)))  # brim
	else:
		match L.hair:
			"short", "messy":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.07, 0.078 * s, 0.108 * s), hm))
				for sx in [-1.0, 1.0]:
					H.append(_e(Vector3(sx * hw * 0.98, 0.115 * s, -0.02 * s), Vector3(0.012 * s, 0.04 * s, 0.05 * s), hm, Vector3.ZERO, 8))
				if L.hair == "messy":
					for i in 5:
						var a := i * 1.2
						H.append(_e(Vector3(cos(a) * 0.04 * s, 0.215 * s, sin(a) * 0.04 * s), Vector3(0.018 * s, 0.03 * s, 0.018 * s), hm, Vector3(0.4 * cos(a), 0, 0.4 * sin(a)), 8))
			"buzz":
				H.append(_e(Vector3(0, 0.143 * s, -0.01 * s), Vector3(hw * 1.03, 0.07 * s, 0.1 * s), Mats.solid((L.hair_color as Color).lerp(L.skin, 0.45))))
			"curly":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.05, 0.072 * s, 0.105 * s), hm))
				for i in 10:
					var a := i * 0.63
					H.append(_e(Vector3(cos(a) * 0.065 * s, 0.17 * s + 0.02 * s * sin(a * 2.0), sin(a) * 0.07 * s - 0.01 * s), Vector3.ONE * 0.03 * s, hm, Vector3.ZERO, 8))
			"long":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.08, 0.08 * s, 0.11 * s), hm))
				H.append(_e(Vector3(0, 0.0 * s, -0.062 * s), Vector3(hw * 1.1, 0.19 * s, 0.05 * s), hm))
				for sx in [-1.0, 1.0]:
					H.append(_e(Vector3(sx * hw * 1.0, 0.05 * s, 0.0), Vector3(0.02 * s, 0.1 * s, 0.045 * s), hm, Vector3.ZERO, 8))
			"bob":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.08, 0.08 * s, 0.11 * s), hm))
				H.append(_e(Vector3(0, 0.07 * s, -0.025 * s), Vector3(hw * 1.1, 0.075 * s, 0.098 * s), hm))
			"bun":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.06, 0.078 * s, 0.108 * s), hm))
				H.append(_e(Vector3(0, 0.215 * s, -0.07 * s), Vector3.ONE * 0.04 * s, hm))
			"ponytail":
				H.append(_e(Vector3(0, 0.145 * s, -0.012 * s), Vector3(hw * 1.06, 0.078 * s, 0.108 * s), hm))
				H.append(_t(Vector3(0, 0.17 * s, -0.09 * s), Vector3(0, 0.0, -0.15 * s), 0.028 * s, 0.012 * s, hm, 8))
	if L.beard:
		var bm := Mats.solid((L.hair_color as Color).darkened(0.1))
		H.append(_e(Vector3(0, 0.045 * s, 0.045 * s), Vector3(hw * 0.92, 0.06 * s, 0.06 * s), bm))
		H.append(_e(Vector3(0, 0.074 * s, 0.093 * s), Vector3(0.03 * s, 0.01 * s, 0.01 * s), bm))
	if L.glasses:
		var gm := Mats.solid(L.glasses_color)
		for sx in [-1.0, 1.0]:
			H.append(Shapes.ptorus(Vector3(sx * 0.034 * s, 0.115 * s, 0.097 * s), 0.0085 * s, 0.0125 * s, gm, Vector3(PI / 2, 0, 0)))
			H.append(_t(Vector3(sx * 0.045 * s, 0.118 * s, 0.092 * s), Vector3(sx * hw * 0.99, 0.112 * s, 0.01 * s), 0.0017 * s, 0.0017 * s, gm, 5))
		H.append(_t(Vector3(-0.02 * s, 0.118 * s, 0.097 * s), Vector3(0.02 * s, 0.118 * s, 0.097 * s), 0.0016 * s, 0.0016 * s, gm, 5))
	if L.headphones:
		var hp := Mats.solid(Color(0.1, 0.1, 0.12))
		H.append(Shapes.ptorus(Vector3(0, 0.105 * s, 0.0), 0.088 * s, 0.098 * s, hp, Vector3(0, 0, PI / 2)))
		for sx in [-1.0, 1.0]:
			H.append(Shapes.pcyl(Vector3(sx * hw * 1.07, 0.1 * s, 0.0), 0.034 * s, 0.026 * s, hp, Vector3(0, 0, PI / 2), false, 12))


## Hitbox (and ragdoll collision) box of each part: {size, center} in the part's own pivot space.
static func _boxes(d: Dictionary, L: Dictionary) -> Dictionary:
	var s: float = d.s
	var tw: float = d.chest_w
	var b := {}
	b["hips"] = {"size": Vector3(d.hip_w * 2.1, 0.24 * s, d.hip_d * 2.2), "center": Vector3.ZERO}
	b["torso"] = {"size": Vector3(d.chest_w * 2.1, 0.55 * s, maxf(d.chest_d, d.waist_d * (1.6 if d.belly else 1.0)) * 2.2), "center": Vector3(0, 0.27 * s, 0.01 * s)}
	b["head"] = {"size": Vector3(0.18 * s, 0.25 * s, 0.21 * s), "center": Vector3(0, 0.09 * s, 0)}
	for side in ["l", "r"]:
		var ar: float = d.arm_r * 1.25
		b["arm_" + side] = {"size": Vector3(ar * 2, d.upper, ar * 2), "center": Vector3(0, -d.upper * 0.5, 0)}
		var fr: float = d.fore_r * 1.25
		b["fore_" + side] = {"size": Vector3(fr * 2.1, d.fore + 0.1 * s, fr * 2.1), "center": Vector3(0, -(d.fore + 0.1 * s) * 0.5, 0)}
		var tr: float = d.thigh_r * 1.2 * (1.3 if L.bottom == "baggy" else 1.0)
		b["thigh_" + side] = {"size": Vector3(tr * 2, d.thigh, tr * 2), "center": Vector3(0, -d.thigh * 0.5, 0)}
		var sr: float = d.shin_r * 1.25 * (1.3 if L.bottom == "baggy" else 1.0)
		b["shin_" + side] = {"size": Vector3(sr * 2, d.shin + 0.04 * s, sr * 2.4), "center": Vector3(0, -(d.shin + 0.04 * s) * 0.5, 0.01 * s)}
	return b
