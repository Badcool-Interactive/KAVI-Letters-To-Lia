extends RefCounted
## KAVI's story, as data (0.8.45, owner's narrative spec; every line is
## PROVISIONAL until the owner approves it).
##
## A sequence is a list of panels. A panel sets the background, the actors and
## then plays steps one by one (the player taps to go on):
##   who: "narr"  narration at the bottom
##        "kavi" / "lia"  a speech bubble above them
##        "kholo" / "lholo"  a message on their little holo screen
##        "sys"   a system status line on Kavi's holo screen (amber, static)
##   key + en: translation key and the English text (tr(key) wins if translated)
##   kavi / lia: changes to the actor (face/mood, pose, facing, show)
##   bg: changes to the background (tweened)
##   event: an animation (see storybook.gd _event)
##   wait: seconds an event-only step plays before going on by itself
## Positions are fractions of a 1920 x 1080 stage; y is where the feet are.
## The panels are fiction inspired by the owner's story: no real names or dates.

static func step(who: String, key: String, en: String, extra := {}) -> Dictionary:
	var d := {"who": who, "key": key, "en": en}
	d.merge(extra)
	return d

static func ev(name: String, wait := 0.0, extra := {}) -> Dictionary:
	var d := {"who": "", "event": name, "wait": wait}
	d.merge(extra)
	return d

static func sequences() -> Dictionary:
	return {"opening": opening(), "towers": towers(), "ending": ending()}

## Panel titles for the Story Lab (dev preview).
static func titles(seq: String) -> Array:
	var out := []
	for p in sequences()[seq]:
		out.append(p.title)
	return out

# ------------------------------------------------------------------ the opening
static func opening() -> Array:
	# one moon right between them: "beneath the very same sky"
	var home := {"scene": "two_homes", "dawn": 0.0, "towers": 1.0, "world": 0.0, "zoom": 1.0, "moon": 0.5}
	var k_home := {"x": 0.17, "y": 0.80, "pose": "idle", "face": "calm", "facing": 1.0, "show": true, "sc": 1.15}
	var l_home := {"x": 0.83, "y": 0.80, "mood": "normal", "facing": -1.0, "show": true, "sc": 1.15}
	return [
		{"id": "op01", "title": "Beneath the same sky", "bg": home, "kavi": k_home, "lia": l_home, "steps": [
			step("narr", "STORY_OP01_1", "Far away from each other, beneath the very same sky, lived two little robots."),
			step("narr", "STORY_OP01_2", "One was called Kavi.", {"kavi": {"face": "happy"}, "event": "spot_kavi"}),
			step("narr", "STORY_OP01_3", "The other was called Lia.", {"lia": {"mood": "happy"}, "event": "spot_lia"}),
		]},
		{"id": "op02", "title": "A little heart", "bg": home, "kavi": k_home, "lia": l_home, "steps": [
			step("kholo", "STORY_OP02_1", "Goodnight, everyone. Sweet dreams!", {"kavi": {"face": "happy", "pose": "wave"}, "event": "msg_out"}),
			step("narr", "STORY_OP02_2", "It began with a simple goodnight.", {"kavi": {"pose": "idle"}}),
			step("narr", "STORY_OP02_3", "Lia sent him a little heart.", {"lia": {"mood": "heart"}, "event": "heart_to_kavi"}),
			step("kholo", "STORY_OP02_4", "Thank you!", {"kavi": {"face": "heart"}, "event": "thanks_to_lia"}),
			step("narr", "STORY_OP02_5", "Kavi sent one little thank you.", {"kavi": {"face": "calm"}, "lia": {"mood": "normal"}}),
			step("narr", "STORY_OP02_6", "And neither thought much of it."),
		]},
		{"id": "op03", "title": "The first letter", "bg": home, "kavi": k_home, "lia": l_home, "steps": [
			step("kavi", "STORY_OP03_1", "Here's my work schedule. In case you want to talk later.", {"kavi": {"face": "happy"}, "event": "schedule_to_lia"}),
			step("lia", "STORY_OP03_2", "Hehe, okay!", {"lia": {"mood": "happy"}}),
			step("narr", "STORY_OP03_3", "It wasn't the most romantic first letter.", {"kavi": {"face": "sweat"}}),
			step("narr", "STORY_OP03_4", "But it was the first of many.", {"kavi": {"face": "happy"}}),
			step("narr", "STORY_OP03_5", "One letter became a hundred.", {"event": "letters_many"}),
		]},
		{"id": "op04", "title": "Growing closer", "bg": home, "kavi": k_home, "lia": l_home, "steps": [
			step("narr", "STORY_OP04_1", "They played together.", {"kavi": {"face": "happy", "pose": "wave"}, "lia": {"mood": "happy"}, "event": "sparkles"}),
			step("narr", "STORY_OP04_2", "They laughed together.", {"kavi": {"face": "laugh", "pose": "idle"}, "event": "laugh"}),
			step("narr", "STORY_OP04_3", "They talked until the stars disappeared.", {"kavi": {"face": "calm"}, "bg": {"dawn": 0.75}}),
			step("narr", "STORY_OP04_4", "And somehow, saying goodnight became the hardest part of their day.", {"kavi": {"face": "sleepy"}, "bg": {"dawn": 0.0}}),
			step("lia", "STORY_OP04_5", "Maybe everyone has a prince charming somewhere...", {"kavi": {"face": "calm"}, "lia": {"mood": "heart"}}),
			step("kavi", "STORY_OP04_6", "But princes only exist in fairy tales!", {"kavi": {"face": "happy"}}),
			step("narr", "STORY_OP04_7", "Lia did not appreciate that answer.", {"lia": {"mood": "pout", "facing": 1.0}, "kavi": {"face": "sweat"}, "event": "hmph"}),
		]},
		{"id": "op05", "title": "The silly little robot", "bg": home, "kavi": k_home,
				"lia": {"x": 0.83, "y": 0.80, "mood": "pout", "facing": 1.0, "show": true, "sc": 1.15}, "steps": [
			step("narr", "STORY_OP05_1", "Kavi was a practical little robot.", {"kavi": {"face": "think"}}),
			step("narr", "STORY_OP05_2", "Sometimes, a little too practical.", {"kavi": {"face": "sweat"}}),
			step("narr", "STORY_OP05_3", "He still had a lot to learn about love.", {"kavi": {"face": "think"}}),
			step("kholo", "STORY_OP05_4", "My princess ♡", {"kavi": {"face": "heart"}, "lia": {"facing": -1.0, "mood": "normal"}}),
			step("kholo", "STORY_OP05_5", "My love."),
			step("kholo", "STORY_OP05_6", "My beautiful one.", {"lia": {"mood": "happy"}}),
			step("kholo", "STORY_OP05_7", "Mwah!", {"lia": {"mood": "heart"}, "event": "hearts_burst"}),
		]},
		{"id": "op06", "title": "Something more", "bg": home, "kavi": k_home, "lia": l_home, "steps": [
			step("narr", "STORY_OP06_1", "Neither remembered exactly when it happened."),
			step("narr", "STORY_OP06_2", "But somewhere between the laughter, the letters and the endless goodnights...", {"event": "letters_many"}),
			step("narr", "STORY_OP06_3", "Kavi had fallen in love.", {"kavi": {"face": "heart"}, "event": "spot_kavi"}),
			step("narr", "STORY_OP06_4", "And so had Lia.", {"lia": {"mood": "heart"}, "event": "hearts_meet"}),
		]},
		{"id": "op07", "title": "No goodnight tonight", "bg": {"scene": "alone", "dawn": 0.0, "towers": 1.0, "world": 0.0, "zoom": 1.0},
				"kavi": {"x": 0.45, "y": 0.80, "pose": "idle", "face": "happy", "facing": 1.0, "show": true, "sc": 1.5},
				"lia": {"show": false}, "steps": [
			step("kholo", "STORY_OP07_1", "Goodnight, my baby princess. Sweet dreams! ♡", {"event": "msg_out"}),
			step("sys", "STORY_OP07_2", "Message not delivered", {"kavi": {"face": "wow"}, "event": "static"}),
			step("sys", "STORY_OP07_3", "Retrying connection...", {"kavi": {"face": "think"}, "event": "static"}),
			step("sys", "STORY_OP07_4", "CONNECTION UNAVAILABLE", {"kavi": {"face": "scared"}, "event": "static_big"}),
			step("kavi", "STORY_OP07_5", "Lia?", {"kavi": {"face": "think"}}),
			step("kavi", "STORY_OP07_6", "My princess?", {"kavi": {"face": "sweat"}}),
			step("narr", "STORY_OP07_7", "But this time, no little heart came back.", {"kavi": {"face": "cry"}}),
		]},
		{"id": "op08", "title": "A broken connection", "bg": {"scene": "alone", "dawn": 0.0, "towers": 1.0, "world": 0.0, "zoom": 1.0},
				"kavi": {"x": 0.45, "y": 0.80, "pose": "idle", "face": "calm", "facing": 1.0, "show": true, "sc": 1.5},
				"lia": {"show": false}, "steps": [
			step("narr", "STORY_OP08_1", "The great signal network had fallen silent.", {"event": "relays_dark"}),
			step("narr", "STORY_OP08_2", "Somewhere beyond the hills, the relays had stopped working.", {"kavi": {"face": "think"}}),
			step("narr", "STORY_OP08_3", "Kavi waited.", {"kavi": {"pose": "sit", "face": "calm"}}),
			step("narr", "STORY_OP08_4", "And waited.", {"kavi": {"face": "sleepy"}, "event": "night_passes"}),
			step("narr", "STORY_OP08_5", "Until he decided he had waited quite enough.", {"kavi": {"pose": "idle", "face": "grumpy"}, "event": "stand_up"}),
		]},
		{"id": "op09", "title": "The beginning of the adventure", "bg": {"scene": "alone", "dawn": 0.55, "towers": 0.0, "world": 0.0, "zoom": 1.0},
				"kavi": {"x": 0.45, "y": 0.80, "pose": "idle", "face": "focus", "facing": 1.0, "show": true, "sc": 1.5},
				"lia": {"show": false}, "steps": [
			step("narr", "STORY_OP09_1", "With a little courage, a bag of tools and a heart full of love, Kavi stepped outside.", {"kavi": {"face": "happy"}, "event": "reveal_world"}),
			step("narr", "STORY_OP09_2", "If the signals couldn't reach Lia..."),
			step("narr", "STORY_OP09_3", "Perhaps he could."),
			ev("title_card"),
		]},
	]

# ------------------------------------------------------------------ the towers
## Tower conversations I-IV (0.8.46, story milestone 2; PROVISIONAL lines):
## when Kavi restores a country's tower in Story mode, the signal reaches Lia
## for a moment. One short page per country, in the graphic novel.
static func towers() -> Array:
	return [
		{"id": "tw1", "title": "The first light", "steps": [
			step("narr", "STORY_TW1_1", "The Lighthouse Mast hummed back to life.", {"event": "sparkles"}),
			step("sys", "STORY_TW1_2", "Signal found · 1 bar"),
			step("kholo", "STORY_TW1_3", "Lia? Can you hear me?"),
			step("lholo", "STORY_TW1_4", "Kavi?! Is that really you?", {"lia": {"mood": "happy"}}),
			step("kholo", "STORY_TW1_5", "I'm coming to you. One tower at a time!"),
			step("sys", "STORY_TW1_6", "Signal lost", {"event": "static"}),
			step("narr", "STORY_TW1_7", "Only a few words got through. But they were enough.", {"lia": {"mood": "heart"}}),
		]},
		{"id": "tw2", "title": "A painted sunrise", "steps": [
			step("narr", "STORY_TW2_1", "Deep in the forest, the second mast woke up."),
			step("lholo", "STORY_TW2_2", "I painted the sunrise for you. Look!", {"lia": {"mood": "happy"}, "event": "heart_to_kavi"}),
			step("kavi", "STORY_TW2_3", "It's beautiful... just like you.", {"kavi": {"face": "heart"}}),
			step("lholo", "STORY_TW2_4", "Hehe. Now hurry up, little courier!", {"lia": {"mood": "heart"}}),
			step("narr", "STORY_TW2_5", "Every tower carried their voices a little further.", {"kavi": {"face": "happy"}}),
		]},
		{"id": "tw3", "title": "The storks came back", "steps": [
			step("narr", "STORY_TW3_1", "By the river, the third mast lit up the water."),
			step("lholo", "STORY_TW3_2", "The storks came back today. I saved you a sketch."),
			step("kholo", "STORY_TW3_3", "Then I'm almost there too!", {"kavi": {"face": "happy"}}),
			step("lholo", "STORY_TW3_4", "The road is long. Please be careful.", {"lia": {"mood": "normal"}}),
			step("kavi", "STORY_TW3_5", "I have a bag of tools and a heart full of love.", {"kavi": {"face": "focus"}}),
			step("narr", "STORY_TW3_6", "Lia smiled at the little dot moving across her map.", {"lia": {"mood": "heart"}}),
		]},
		{"id": "tw4", "title": "Goodnight, properly", "steps": [
			step("narr", "STORY_TW4_1", "High on the summit, the last mast blazed into the sky.", {"event": "sparkles"}),
			step("lholo", "STORY_TW4_2", "I can see you on the map! You're so close!", {"lia": {"mood": "happy"}}),
			step("kavi", "STORY_TW4_3", "Just one more hill.", {"kavi": {"face": "happy"}}),
			step("lholo", "STORY_TW4_4", "I'll be waiting by the window.", {"lia": {"mood": "heart"}}),
			step("narr", "STORY_TW4_5", "And for the first time since the silence, they said goodnight properly."),
			step("kholo", "STORY_TW4_6", "Goodnight, my princess. Sweet dreams! ♡", {"kavi": {"face": "heart"}}),
			step("lholo", "STORY_TW4_7", "Goodnight, Kavi. Come home soon ♡", {"event": "hearts_meet"}),
		]},
	]

# ------------------------------------------------------------------ the letters
## Letters & Memories (0.8.46, story milestone 3; PROVISIONAL lines): eight
## letters from Lia, two hidden on the road in each country (Story mode). Each
## found one goes into the album. country: 0 Greece, 1 Bulgaria, 2 the Danube,
## 3 Romania. Short, warm, fictional.
const LETTERS := [
	{"id": "l1", "country": 0, "title": "The first goodnight",
		"text": "Do you remember your first goodnight? You sent it to everyone. I kept it anyway, as if it was only for me."},
	{"id": "l2", "country": 0, "title": "Sea glass",
		"text": "I found a piece of blue sea glass on the beach today. It is the exact colour of your screen when you laugh."},
	{"id": "l3", "country": 1, "title": "Lost stars",
		"text": "Grandma says the lanterns in the forest are stars that got lost. I think they are waiting for someone. Like me."},
	{"id": "l4", "country": 1, "title": "Your schedule",
		"text": "I still have the work schedule you sent me. I know it is silly. I check it to guess when you might be free."},
	{"id": "l5", "country": 2, "title": "The storks",
		"text": "The storks came back to the river today. They always find their way home. I know you will too."},
	{"id": "l6", "country": 2, "title": "What the river says",
		"text": "The river writes the same word over and over, all day long. I listened very carefully. The word is: soon."},
	{"id": "l7", "country": 3, "title": "Frost drawing",
		"text": "It snowed tonight. I drew a little robot in the frost on my window. He is waving. He looks a lot like you."},
	{"id": "l8", "country": 3, "title": "The light in the window",
		"text": "I leave the light on in my window every night now. So that when you come over the last hill, you can find me."},
]

# ------------------------------------------------------------------ the ending
## The ending (story milestone 3; PROVISIONAL): after the finale's meeting
## ("You came all this way..." / "I promised I'd come."), three pages in the
## graphic novel, then THE END with the letters found.
static func ending() -> Array:
	return [
		{"id": "en1", "title": "The last hill", "steps": [
			step("narr", "STORY_EN1_1", "One more hill. One more snowy road."),
			step("narr", "STORY_EN1_2", "And there, at the very end of it, a little window with the light on.", {"kavi": {"face": "wow"}}),
			step("kavi", "STORY_EN1_3", "She left the light on...", {"kavi": {"face": "heart"}}),
		]},
		{"id": "en2", "title": "The door", "steps": [
			step("narr", "STORY_EN2_1", "Kavi knocked. Three small knocks, like a letter arriving."),
			step("lia", "STORY_EN2_2", "Kavi?", {"lia": {"mood": "happy"}}),
			step("kavi", "STORY_EN2_3", "Special delivery. One letter, delivered in person.", {"kavi": {"face": "happy"}, "event": "schedule_to_lia"}),
			step("lia", "STORY_EN2_4", "You silly little robot. You walked all the way here?", {"lia": {"mood": "heart"}}),
			step("kavi", "STORY_EN2_5", "Some letters are too important for the network.", {"kavi": {"face": "heart"}, "event": "hearts_meet"}),
		]},
		{"id": "en3", "title": "Goodnight, in person", "steps": [
			step("narr", "STORY_EN3_1", "Behind them, one by one, the towers lit up all the way across Europe.", {"event": "sparkles"}),
			step("narr", "STORY_EN3_2", "The great network was whole again. But tonight, they did not need it."),
			step("lia", "STORY_EN3_3", "Goodnight, Kavi.", {"lia": {"mood": "heart"}}),
			step("kavi", "STORY_EN3_4", "Goodnight, my princess. Sweet dreams. ♡", {"kavi": {"face": "heart"}}),
			ev("the_end"),
		]},
	]
