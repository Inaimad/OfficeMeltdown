class_name Look
## Random appearance of an office worker: body, clothes, hair, accessories.
## kind "business" = mostly business casual, kind "programmer" = heavy-set guys in hoodies / silly T-shirts.

const SKIN := [Color(0.96, 0.80, 0.69), Color(0.91, 0.73, 0.59), Color(0.80, 0.60, 0.44), Color(0.66, 0.47, 0.33), Color(0.47, 0.31, 0.21), Color(0.36, 0.24, 0.17)]
const HAIR := [Color(0.07, 0.05, 0.04), Color(0.20, 0.12, 0.07), Color(0.35, 0.22, 0.12), Color(0.66, 0.50, 0.28), Color(0.86, 0.72, 0.42), Color(0.50, 0.18, 0.10), Color(0.60, 0.60, 0.62), Color(0.92, 0.92, 0.94)]

const SHIRTS := [Color(0.94, 0.94, 0.96), Color(0.62, 0.78, 0.92), Color(0.93, 0.74, 0.78), Color(0.78, 0.72, 0.90), Color(0.96, 0.92, 0.70), Color(0.74, 0.76, 0.80), Color(0.30, 0.45, 0.70), Color(0.55, 0.78, 0.72)]
const BLOUSES := [Color(0.96, 0.95, 0.90), Color(0.90, 0.60, 0.66), Color(0.55, 0.72, 0.90), Color(0.15, 0.15, 0.18), Color(0.70, 0.84, 0.74), Color(0.85, 0.55, 0.30), Color(0.55, 0.40, 0.70), Color(0.95, 0.85, 0.55)]
const TROUSERS := [Color(0.18, 0.19, 0.22), Color(0.14, 0.18, 0.32), Color(0.62, 0.55, 0.42), Color(0.08, 0.08, 0.09), Color(0.38, 0.30, 0.24), Color(0.40, 0.42, 0.46)]
const BLAZERS := [Color(0.16, 0.17, 0.22), Color(0.20, 0.24, 0.38), Color(0.35, 0.35, 0.38), Color(0.40, 0.30, 0.24), Color(0.12, 0.12, 0.13)]
const DRESSES := [Color(0.15, 0.15, 0.18), Color(0.55, 0.12, 0.18), Color(0.16, 0.30, 0.50), Color(0.20, 0.45, 0.35), Color(0.55, 0.40, 0.60), Color(0.80, 0.45, 0.30)]
const TIES := [Color(0.60, 0.10, 0.14), Color(0.14, 0.22, 0.45), Color(0.25, 0.25, 0.28), Color(0.15, 0.40, 0.30), Color(0.75, 0.55, 0.15)]
const SHOES := [Color(0.08, 0.07, 0.07), Color(0.30, 0.18, 0.10), Color(0.15, 0.12, 0.12)]
const HOODIES := [Color(0.35, 0.36, 0.40), Color(0.08, 0.08, 0.10), Color(0.12, 0.16, 0.28), Color(0.15, 0.30, 0.20), Color(0.40, 0.12, 0.12), Color(0.45, 0.45, 0.50)]
const TSHIRTS := [Color(0.08, 0.08, 0.10), Color(0.30, 0.32, 0.36), Color(0.14, 0.20, 0.38), Color(0.14, 0.34, 0.22), Color(0.65, 0.15, 0.15), Color(0.92, 0.92, 0.92), Color(0.55, 0.25, 0.55)]
const BAGGY := [Color(0.22, 0.30, 0.48), Color(0.10, 0.10, 0.12), Color(0.38, 0.38, 0.42), Color(0.28, 0.28, 0.20), Color(0.16, 0.20, 0.32)]
const SNEAKERS := [Color(0.92, 0.92, 0.92), Color(0.10, 0.10, 0.12), Color(0.70, 0.15, 0.15), Color(0.25, 0.35, 0.60)]

const SLOGANS := [
	"IT WORKS\nON MY MACHINE", "sudo make me\na sandwich", "404:\nMOTIVATION\nNOT FOUND", "git push\n--force", "I <3 SPAGHETTI\nCODE",
	"while(1)\n  coffee++;", "THERE IS NO CLOUD\nJUST SOMEONE\nELSE'S COMPUTER", "Hello, World!", "Tabs > Spaces", "CTRL+Z\nMY LIFE",
	"U MNIE\nDZIAŁA", "KAWA.\nKOD.\nPOWTÓRZ.", "NIE DOTYKAJ\nDZIAŁA", "git commit\n-m \"poprawki\"", "MAM TO\nW PRODUKCJI", "TODO:\nZAROBIĆ\nMILION",
]


static func random(rng: RandomNumberGenerator, kind: String) -> Dictionary:
	var programmer := kind == "programmer"
	var L := {"kind": kind}
	L.female = rng.randf() < (0.06 if programmer else 0.5)
	L.skin = SKIN[rng.randi() % SKIN.size()]
	# build: width factor for torso / limbs
	var b := rng.randf()
	if programmer:
		L.build = 1.5 if b < 0.75 else 1.15
	else:
		L.build = 0.9 if b < 0.3 else (1.0 if b < 0.75 else (1.15 if b < 0.92 else 1.4))
	L.height = (0.93 if L.female else 1.0) * rng.randf_range(0.95, 1.05)
	L.hair_color = HAIR[rng.randi() % HAIR.size()]
	if L.female:
		L.hair = ["long", "long", "bun", "ponytail", "bob", "short"][rng.randi() % 6]
	else:
		L.hair = ["short", "short", "buzz", "bald", "curly", "messy"][rng.randi() % 6]
	L.beard = (not L.female) and rng.randf() < (0.55 if programmer else 0.15)
	L.glasses = rng.randf() < (0.5 if programmer else 0.3)
	L.glasses_color = [Color(0.05, 0.05, 0.06), Color(0.30, 0.20, 0.12), Color(0.75, 0.15, 0.20), Color(0.2, 0.3, 0.6)][rng.randi() % 4]
	L.lipstick = L.female and rng.randf() < 0.5
	L.shoe = SHOES[rng.randi() % SHOES.size()]
	L.cap = programmer and rng.randf() < 0.12
	L.cap_color = TSHIRTS[rng.randi() % TSHIRTS.size()]
	L.headphones = programmer and rng.randf() < 0.3
	L.badge = (not programmer) and rng.randf() < 0.5  # lanyard with an ID card
	L.slogan = ""
	L.blazer = false
	L.tie = false
	L.bottom_len = "long"

	if programmer:
		if rng.randf() < 0.5:
			L.top = "hoodie"
			L.top_color = HOODIES[rng.randi() % HOODIES.size()]
			if rng.randf() < 0.35:
				L.slogan = "</>"
		else:
			L.top = "tshirt"
			L.top_color = TSHIRTS[rng.randi() % TSHIRTS.size()]
			L.slogan = SLOGANS[rng.randi() % SLOGANS.size()]
		L.bottom = "baggy"
		L.bottom_color = BAGGY[rng.randi() % BAGGY.size()]
		if L.top == "tshirt" and rng.randf() < 0.2:
			L.bottom = "shorts"
		L.shoe = SNEAKERS[rng.randi() % SNEAKERS.size()]
	elif L.female:
		var o := rng.randf()
		if o < 0.25:
			L.top = "dress"
			L.top_color = DRESSES[rng.randi() % DRESSES.size()]
			L.bottom = "dress"
			L.bottom_color = L.top_color
		else:
			L.top = "blouse"
			L.top_color = BLOUSES[rng.randi() % BLOUSES.size()]
			L.bottom = "skirt" if o < 0.6 else "trousers"
			L.bottom_color = TROUSERS[rng.randi() % TROUSERS.size()]
			L.blazer = rng.randf() < 0.4
	else:
		L.top = "shirt" if rng.randf() < 0.7 else "polo"
		L.top_color = SHIRTS[rng.randi() % SHIRTS.size()]
		L.bottom = "trousers"
		L.bottom_color = TROUSERS[rng.randi() % TROUSERS.size()]
		L.tie = L.top == "shirt" and rng.randf() < 0.45
		L.blazer = L.top == "shirt" and rng.randf() < 0.3
	L.tie_color = TIES[rng.randi() % TIES.size()]
	L.blazer_color = BLAZERS[rng.randi() % BLAZERS.size()]
	if kind == "guard":  # the security guard: big, dark uniform, cap, tie, dark glasses
		var navy := Color(0.10, 0.13, 0.24)
		L.female = false
		L.build = 1.35
		L.height = 1.04
		L.top = "shirt"
		L.top_color = Color(0.20, 0.25, 0.38)
		L.bottom = "trousers"
		L.bottom_color = Color(0.08, 0.09, 0.14)
		L.tie = true
		L.tie_color = Color(0.05, 0.05, 0.06)
		L.blazer = true
		L.blazer_color = navy
		L.cap = true
		L.cap_color = navy
		L.hair = "short"
		L.beard = false
		L.glasses = true
		L.glasses_color = Color(0.03, 0.03, 0.04)
		L.badge = true
		L.lipstick = false
	return L


## A short string that changes with every visible choice (used by tests to count distinct outfits).
static func signature(L: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s|%s" % [L.female, L.top, L.top_color.to_html(), L.bottom, L.bottom_color.to_html(), L.hair, L.build]
