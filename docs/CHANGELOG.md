# Changelog
## Unreleased · A better first minute in the browser (after the CrazyGames review)

- **A real start screen:** the browser build opens on the KAVI key art with a big orange **Play** button, instead of black with grey "Click or tap to start". On a tall phone screen the whole picture fits, with the button under it.
- **Portals skip the studio logo:** the CrazyGames build goes from Play straight into the game. The logo video is left out of that build, which makes it 0.46 MB smaller. The GitHub Pages build still plays the logo.
- **Portals open in daylight:** new players in the portal build start with *Time of day: Day*. Existing saves and other builds keep their setting.
- **Readable in small windows:** the keyboard hint bar grows up to 35% in small browser windows (such as a portal's 907x510 frame).
- **Tutorial:** the "Welcome, courier" title fades out as soon as the first prompt appears, so the two never overlap on slow devices.
- The Play button is translated (ΠΑΙΞΕ, ИГРАЙ, JOACĂ).

## Unreleased · Story: Lia's letters and the ending (the story is still off for players)

- **Lia's letters:** 8 hidden envelopes, two per country, picked up on the road in Story mode. Found letters are kept in the save (`story.letters`); older saves load with an empty album.
- **The Letters album:** a 4 × 2 grid, one column per country. A found letter opens on cream paper, signed by Lia; a missing one is sealed and says which country it hides in. It opens from the title menu (when the story is on) and from the Story Lab.
- **The ending, as a graphic novel:** three pages after the last chapter: the last snowy hill to Lia's house, the door, and goodnight together while the towers light up across Europe. It closes on a "The End" screen with the number of letters found.
- **Story Lab (dev build):** "THE ENDING · Graphic novel", "Letters album", "Find all letters (dev)" and "Reset letters (dev)".
- Tests: letter pickup and album save, an old-save fixture, and the ending pages and events.
- **The story looks like the game:** outdoor panels now show the real game world of each country (its sky, hills, temples, forests, the Danube bridge, the snowy Romanian mountains with their aurora), rendered at game resolution behind the story. The towers and relays are the game's own pearl pylons with teal light seams and halo rings. Room windows look out on that world (Greece from Kavi's room, the mountains from Lia's). Lia's house is a log cabin with a painted folk door frame, a lantern and folk shutters.
- **One moon:** at night the game world's own moon rises behind the hills and mountains (no more sun and moon together, or a moon in front of a mountain). Far-away relays are silhouettes with only their teal lights, like the rest of the distant world.
- **The story has its own music:** an original score built on one "goodnight" melody, in seven parts: tender, playful, silent (the network fails), courage, tower, the ending (the melody finally resolves) and a closing cadence for "The End". Each page crossfades to its mood, and the game's music fades out under the story and returns after it. Made in code (`tools/music/story_suite.py`), 3.5 MB.
## 0.8.46 (2026-12-08) · Foundation: languages, a living world, faster, fairer

Reliability and upkeep. No new gameplay.

- **Safer saves:**
  - every save is written to a temporary file and checked before it replaces the real one;
  - the previous good save is kept as a backup (`kavi_save.bak`);
  - if the save is ever damaged (a crash or a dead battery mid-save), the game restores it from the backup, and keeps the damaged file aside instead of deleting it;
  - wrongly typed values fall back to their defaults instead of crashing;
  - old saves (0.8.44 and earlier) load unchanged and are marked with the new save format (version 2).
- **Sharper menus:** the diamond next to the chosen menu item has smooth edges. It used to be a blurry square on windows smaller than 1920×1080.
- **A cosier sleeping Kavi:** on the menus he now sleeps with his head on the pillow and his eyes closed, tucked under a quilt that rises as he breathes. His face used to turn sideways like a box, and his scarf and body lights showed through the blanket.
- **Smoother motion on fast monitors:**
  - on desktop the game now picks the highest frame rate that fits evenly into your screen's refresh (for example 72 or 48 fps on a 144 Hz monitor), so every frame lasts the same time;
  - it used to wander (40 to 85 fps on 144 Hz), which made moving things judder;
  - the camera also follows Kavi's smoothed position;
  - Custom graphics has a new "Smooth" frame-rate cap.
- **Console mode polish:**
  - menus, settings and the run HUD are sized for the small handheld screen and sit in the sky above the road, over a soft dark fade so they stay readable;
  - the keyboard hint bar no longer shows while the console buttons are on screen;
  - the score display looks like a real LCD (slanted digits, faint unlit segments, blank leading zeros);
  - the body has a moulded edge, screws and a clearer speaker;
  - gaps in the road drop all the way down on tall screens.
- **The cable repair looks like real hardware:**
  - a patch bay, glossy cables, moulded plugs with pins, and recessed sockets that glow when connected;
  - the open cabinet behind it is a proper breaker board instead of one block repeated.
- **No ad offers:** the placeholder "watch a short ad" buttons are hidden until a real, family-safe option exists. There were never real ads.
- **Garage prices are back:**
  - items cost Stamps or Sparks again, as they did before the free preview builds;
  - whatever Kavi wears when you update stays yours;
  - everything you bought before stays owned.
- **Developer tools hidden:** the Maintenance Lab and Story Lab no longer show in Settings. Relays and towers in Story and Endless runs are unchanged.
- **Much faster on PCs** (owner's PC, same conditions as 0.8.45):
  - 1080p High: 91 fps → 126 fps;
  - 5120×1440 Extreme: 63 fps → 88 fps;
  - 5120×1440 Extreme now holds a steady 72 fps on a 144 Hz screen (was 48);
  - how: the hills redraw every 2nd or 3rd frame and slide in between, as on phones (only slow animations like windmills update less often), and leaves and grass are drawn in one batch.
- **More console-mode polish:**
  - the HUD, title tip, quotes, Kavi's thought bubble, pop-up words and tutorial hints are readable on the tall screen, also with the controller hidden;
  - the key hint bar uses short labels there;
  - Hide and Pause are moulded rubber buttons.
- **Premium menus:**
  - results, pause and the end-of-chapter cards sit in the right-hand column like the title and settings, over a soft shade instead of a boxed card;
  - centred pages (missions) evenly darken the whole screen.
- **Tower repairs look like real hardware:**
  - a brushed-metal device with a bevel, glass sheen and cross-head screws;
  - round, shaded wires in cable trays with proper ties;
  - hex bolts, and glowing breaker LEDs.
- **Fairer at high speed:**
  - the Swoop burst never applies with an obstacle close ahead;
  - gaps between obstacles grow with speed (up to 35% more room at top speed).
- **Doors and signs:**
  - gates are giant side-view doors, each in its country's tradition: a Cycladic blue arched door with a Greek key band and bougainvillea (Greece), a carved walnut gate with sun rosettes and iron studs (Bulgaria), a painted folk-tulip door (the Danube), and an oak gate with rope carving, a sun and a tree of life under snow (Romania);
  - closed, you see the door's edge; Gust it and it swings a quarter turn on its hinge to stand open beside the doorway with its whole face to you;
  - the duck-under sign has one clear arrow, tidy bunting, and its country's style (a blue Greek-key sign, a carved board with sun rosettes, a cream folk board with tulips, a snowy oak board with a rope border).
- **The Garage** has the same soft shade as results and pause, so the item list reads clearly over the horizon.
- **Tower stops:** the next country arrives while you repair, so Kavi steps out into the new place.
- **Living world:**
  - more life along the road: goats, cats on walls, a baker's stall, cyclists, storks on chimneys and duck families, each in its own country;
  - small weather moments: gulls, petals and sea spray in Greece; fireflies in Bulgaria; dandelion seeds and morning mist on the Danube; gentle snow in Romania;
  - a soft streak of the next country's light as you cross a border.

  Reduced motion turns the weather off.
- **Sound effects redesigned:** layered, warmer sounds with a little room around them, and a slight pitch change on each play so repeats don't sound identical. The original style is still in Settings › Sound.
- **Your own keys:** Settings › Controls › Keys. Rebind Hop, Scoot, Gust, Letter and Pause to any key or controller button; the key hints during a run follow your keys.
- **Accessibility:**
  - text size Normal / Large / Larger;
  - a high-contrast mode (solid outlines, dark backing behind text);
  - lost hearts are hollow outlines, not just a different colour.
- **Save a picture of your score:** the results screen saves a PNG to Pictures/KAVI (it downloads in the browser).
- **Move your save:** Settings › Your save. Copy a save code and paste it on another device; a backup is kept first.
- **Cleaner quit:** music and sounds stop properly when you close the game.
- **Story (still off for players):**
  - the opening is the graphic novel, and the older story versions left the game, which makes it smaller;
  - four tower conversations, one per country, play when you restore its tower in Story mode once the story is switched on.
- **Pauses when you switch away:** Alt-Tab, another browser tab, a phone call, the notification shade or the Home button pauses a run, so Kavi never runs into obstacles while you're away.
- **Fullscreen on PC and in the browser:** Settings › Graphics › Fullscreen, or F11 / Alt+Enter at any time. On PC the choice is remembered.
- **Languages:** Ελληνικά (Greek), Български (Bulgarian) and Română (Romanian), in Settings › Language. Auto follows your device. The letters these languages need are bundled with the game (Noto Sans, SIL OFL), so they show on the web build too. The translations are new: tell us if a line reads oddly.
- **Messages no longer overlap:** when two messages pop up at once (a tower restored as a mission completes), the second one appears below the first.
- **Daily Relay has relays and towers** like Endless: a relay every other stretch and the country's tower every 4th, with the same zone score bonus. The repairs come from the day's seed, so everyone gets the same panels.
- **Title:** the best score of each mode (Story, Endless, Daily).
- **More variety:**
  - fishing boats and yachts, and ships that differ from each other;
  - balloons in six colours and four patterns;
  - better-drawn people in the background, each with their own look.
- **Eye candy:**
  - shooting stars now and then on evening and night skies;
  - soft lens glints from a low sun;
  - collected stamps fly up into the stamp counter, which pulses.
- **Developer build:**
  - `tools/build-dev.sh` makes the maintainer's build with the dev tools;
  - release builds can't carry them (a test checks the export presets);
  - `docs/RELEASE_CHECKLIST.md` lists every step of a release.
- **Checks that can't pass by accident:**
  - `tools/test.sh` now fails on import errors and on test failures;
  - a smoke boot must reach a live title screen;
  - GitHub Actions runs the same checks on every change.
- **Docs:**
  - LICENSE (source-visible, all rights reserved);
  - PRIVACY, ACCESSIBILITY, CONTRIBUTING, SECURITY, CODE_OF_CONDUCT, BUILDING and ROADMAP;
  - issue forms;
  - the old VOLT/RUN backlog is archived.
- **Builds from a fresh clone:** the scripts find Godot, ffmpeg and adb through `GODOT_BIN` / `FFMPEG_BIN` / `ADB_BIN` or `PATH` instead of personal folders.

## 0.8.45 (2026-12-01)

The story (opening film, storybook, Story Lab experiments) is NOT in this release; its code stays switched off (`main.STORY_ON`) for a later version.

This build follows three reviews (visual per country, music, whole game), saved in `studio/docs/evidence/2026-11-29-country-review/REVIEWS.md`.

- **Scenic View country strip:**
  - tap Tour, Greece, Bulgaria, The Danube or Romania (or press Left/Right) to jump there at once, with that country's look, sounds and music;
  - the strip sits on a soft band and fades out when you leave it alone;
  - leftover tutorial tips no longer show there.
- **A hero landmark in every country**, giving each stretch a sense of scale:
  - a whitewashed hill village with a blue-domed church (Greece);
  - a jagged ridge with valley mist, a lit monastery and a string of lanterns (Bulgaria);
  - a long stone bridge with a watchtower and lamps (the Danube);
  - a snow-capped peak wall with a castle on its crag (Romania).
- **Sky:**
  - soft layered clouds lit from below by the sun or moon (they replace the flat outlined blobs), plus long low streaks at dusk;
  - the aurora is one smooth curtain (it used to show as stripes);
  - soft mist ridges between the hill layers add depth.
- **Obstacles dressed per country,** with the same shapes and hit boxes:
  - **Gates:** an Aegean-blue door between whitewashed posts with bougainvillea; a carved folk gate; a reed fence tied with twine; a snowy log gate.
  - **Cart cargo:** lemons and olives; roses; fish; firewood (no more oranges in the snow).
  - **Stacked tower:** wicker baskets; painted beehives; fish crates; snow-capped hay bales.
- **Readability:**
  - front plants stay low and duck around Kavi;
  - people in the background fade behind obstacles as well as behind Kavi;
  - every gap is a dark drop with lit edges;
  - balloons fly higher (above tutorial and finale text), and only in Greece and on the Danube.
- **Kavi in the world's light:** the country's ambient colour tints him slightly, and the sun or moon wraps a soft rim of light around his sun-facing side.
- **Screens:**
  - results, out-of-hearts, pause and other messages sit on a soft card instead of on the busy scene;
  - the keyboard bar shows for the first runs, then only for the first seconds of each stretch, then fades.
  - the results screen shows the run as four tiles (distance, perfect moves, best Tailwind, best score) instead of one long line (branch `claude/small-fixes`).
- **Shorter tutorial** (branch `claude/small-fixes`): every move is still taught once (13 lessons), but the unprompted repeats are gone and the run-ups are shorter: 32 s of running instead of 49.5 s.
- **Fixes from the owner's playtest** (branch `claude/small-fixes`):
  - after a tower repair, the keyboard A key (and any arrow) now continues, as the prompt says;
  - Settings › Graphics › Run benchmark really runs again and ends after about 11 s (since the Scenic View picker it cancelled itself and left you in Scenic View);
  - the practice-run dots fill as you go and are all lit at the end (a move done before its prompt never lit its dot).
- **One rest stop per stretch** (owner: "way too many breaks, combine them"):
  - a stretch with a relay or tower now ends at it: a local greets Kavi, he repairs it, then sits with the view and writes in his notebook; Continue runs straight into the next stretch;
  - no separate rest after it, and no "harder or easier" route prompt any more: the game already adapts, so a flawless stretch takes the wild route (faster, x1.5) and any other the scenic one;
  - stretches without a station keep their short rest (eat, read, map).
- **THE OPENING, Director's Cut** (Story Lab; replaces nothing until approved): the original story as a 2-minute film instead of a tap-through: its own score in sync ("Beneath the same sky": music box, piano, strings, choir; it falls silent for the outage and builds to the title), a colour script (cool night, rose when they fall in love, cold grey for the outage, peach dawn for the decision), camera moves and cuts over the painterly valley, comic close-ups only for the intimate beats, subtitles in the cinematic bar, the KAVI title on the final chord. New lines (provisional): "…a heart? For me?", "…I'm keeping this forever.", "Five more minutes?" / "Five more minutes.", "…Robots, though. Robots exist." / "Silly robot.", "Kavi…?", "Okay, little feet."
- **Fix:** hearts shrinking to nothing no longer log "triangulation failed" every frame.
- **Art direction experiment for review** (Story Lab › Art A / Art B / Art C; nothing in the story is replaced): the first goodnight and Lia's first heart in three treatments: **A** a cinematic storybook (a painterly night valley drawn by GPU shaders in parallax layers: misty mountain ranges, pine ridges, the moon's reflection in the river, glowing windows, fireflies, bloom, grain, cinematic bars, one directed camera shot), **B** a living miniature world (a small 3D diorama in code: terrain on a wooden base, river, snowy peaks, pines, lit cottages with real lights, relay beacons, tilt-shift depth of field, the characters stood up in 3D), **C** a premium graphic novel (pages of live, shaped panels on ink-blue paper: full-bleed close-ups, a tilted inset, a diagonal split with the heart crossing the gutter). Report: `studio/docs/evidence/2026-11-29-art-experiment/ART-EXPERIMENT.md`.
- **Prototype for review: a living storybook map with animated comic panels** (Story Lab › "Prototype: living map + comic panels"; does not replace the opening yet):
  - a top-down map drawn in code: Kavi's home by the sea, Lia's by the mountains, the river and forests between, a chain of relay towers with little pulses of words, fireflies at night, the outage (the middle towers flicker and go dark first) and a sunrise sweeping in from Lia's side;
  - comic panels grow out of each home: slanted, asymmetrical shapes with soft cream borders, clipped close-ups of Kavi and Lia in their rooms (the same moon in both windows, Lia's flowers, Kavi's toolbox and letters), several at once for simultaneous reactions, then they fold back into the map;
  - four parts: a teasing night conversation (Lia takes the initiative), her heart travelling the tower line to him, the outage in a diagonal split panel, and Kavi's sunrise decision, handing over to the game;
  - lines are provisional.
- **The story begins: an animated storybook opening** (owner's narrative spec; every line PROVISIONAL until approved):
  - 9 panels drawn entirely in code (no images or video): two little robots beneath one sky, a goodnight and a little heart, the first letter (a work schedule), growing closer, the prince-charming answer Lia did not appreciate, the silly little robot practising his nicknames, falling in love, the night the network went silent, and Kavi deciding to walk to her;
  - the real Kavi (his screen faces and poses) and Lia (one new expression, a pout); messages appear on a little holo screen above them, speech in bubbles, narration on a soft card; hearts and letters fly across the valley; the relay towers on the far hills go dark one by one;
  - the last panel dissolves into the live game world and the KAVI title card; "Begin your journey" starts the game;
  - plays once: on first launch before the tutorial, otherwise the first time you press Play story; tap / Space / Enter goes on, Esc or Skip ends it; text has translation keys (localization-ready);
  - dev **Story Lab** (Settings, hidden like the Maintenance Lab): play the whole opening or any single panel, or reset it.
- **Owner's playtest of the missions build:**
  - **Story a bit harder** ("too easy, finished it without losing a heart"): about 6 % faster (550 to 730 by chapter), one step denser per chapter, obstacle combos from chapter 2, scenic routes a little busier; the first Greek stretch stays gentle;
  - **Title menu fits 16:9 again:** Missions moved into the main list ("Missions · 3 / 24 stamps"), so Quit is back on screen;
  - **Clouds in the game's flat style:** crisp puffs on a flat base, white with a blue-grey belly by day, solid dusky shapes with a warm-lit underside at dusk (the soft blurry clouds looked out of place).
- **Missions and the Stamp Book** (review: "no missions or meta goals"):
  - three missions at a time, on a new **Missions** page from the title menu: perfect moves (in one run or in total), Tailwind x3/x4, ringing bells with letters, gusting gates, shooing pigeons, swoops, blooms, distance or score in one run, restoring relays and towers, flawless stretches, story chapters;
  - a finished mission pops up at once during the run ("MISSION COMPLETE!"), pays Stamps (more for harder rounds) and is replaced by a new kind, a little harder each round;
  - the **Stamp Book**: every finished mission sticks a postage stamp (serrated edge, the country's colours, a small picture) on the page of the country you were in; 4 pages of 6; a full page pays +5 Sparks;
  - the results screen shows where each mission stands.
- **Owner's branch comparison (2026-11-29):**
  - **even fewer breaks:** a stretch only stops if it has a station. Story: one stop per chapter (the tower at its end), Endless: every other stretch; other stretches run straight on, the country changing while you run;
  - **Romania's music is the pan-flute version again** (owner: "I like the flute music of Romania"): the free nai intro and the harmonic-minor anthem, now with the new choir, build-ups and pump; the Enescu folk-song arrangement is retired;
  - **far-away tree groves** on the hills of every country (owner liked them in the premium-look test): olives and cypresses in Greece, pines in Bulgaria and Romania, birches on the Danube;
  - **world sounds a little more present** under the rock score (birds, waves, river, wind);
  - **more realistic clouds:** cumulus with a flat shaded belly, puffy tops lit on the side facing the sun or moon, smaller and fainter toward the horizon.
- **Addictive, more polished music** (owner: "make it ADDICTIVE AND MORE POLISHED"):
  - every country has a new earworm chorus hook: a short syncopated motif, answered, then lifted a step (Greece and Romania in 4/4, Bulgaria's in 7/8, the Danube's in 6/8); all original;
  - a sing-along "oh-oh" gang choir doubles the hook on the chorus, on the guitar layer, so it plays whenever you run fast (not only at Tailwind x3);
  - a rising build across the last bar of each verse and a deep boom when the chorus lands;
  - pads and guitars breathe with the kick (a gentle pump) for a tighter, driving mix.
- **(Retired the same day)** Romania's music as an epic rock arrangement of a public-domain folk song (owner: "try old songs that are free"): "Am un leu și vreau să-l beau", the tune that opens George Enescu's Romanian Rhapsody No. 1, read from the 1909 public-domain score. The pan flute plays the clarinet's free opening call in the intro and the song in the verse; the chorus puts it on twin lead guitars in thirds; the bridge turns the call into a half-time anthem. Romania is now in A major (as in Enescu), and its Tailwind notes follow.
- **Futuristic relays and towers** (owner: "robots with feelings, the towers should look futuristic"): sleek pearl pylons with light seams, floating halo rings and a hovering core. Offline the rings hang low and blink amber; the repair lights the seams bottom to top and lifts the rings. Sleeker cabinet.
- **A station comes back to life** (owner: "like you revived it"): a band of light climbs the pylon, the core flares with ring bursts, sparks and a ground shockwave, a gentle shake (if screen shake is on), and a rising chime in the country's key that ends in a boom.
- **Far mountains polished:** jagged ridgelines with a shoulder peak, a sunlit and a shaded face, haze at the foot and, in Romania, snow caps cut from each peak's own outline (so they follow the ridge), instead of flat triangles.
- **Cleaner backgrounds** (owner: "they look out of place"): the bright outline strokes on the big ridges and peaks are now a faint edge light (they crossed each other and read as a wireframe); the crease lines on peaks are gone; the sun and moon light cones are about half as strong and stop well above the ground; Bulgaria's ridge loses the grey monastery block and its lantern string.
- **Greece:** the hill village landmark is gone (owner: it looked ugly); Greece keeps its own skyline.
- **Tests:** `run_tests.gd -- --only=test_a,test_b` runs just the named tests between small changes; `--results` captures the results screen.
- **Store-safety:**
  - the finale line is now "Every letter was a step to you." (Kavi: "I promised I'd come.");
  - Lia's letter reads "You promised you'd come. Every letter is a step closer.";
  - the title ad offer is honestly labelled "Watch a short ad: +1 Spark";
  - store builds exported with the custom feature tag `store` never run the self-updater (store policy).

## Unreleased (branch claude/rock-score, 2026-11-29) · An adaptive rock score for every country

Owner: "just because it's a kids game doesn't mean no guitar allowed". New music, made entirely in code (EUR 0): no recordings, samples, stock or AI audio, and no existing tune quoted.

- **Four original rock pieces, one per country.** The identity comes from scales, metres and timbres:
  - **Greece (Amber Shore):** sunny surf rock at 140 BPM in A Mixolydian with a Dorian bridge. A clean guitar in a spring reverb, a tremolo bouzouki and a combo organ.
  - **Bulgaria (Lanternwood):** a 7/8 (2+2+3) drive in D with a raised 4th in the verse and a major chorus. A gaida-like drone and chanter doubled by guitar, a kaval-like flute and a tapan-like drum.
  - **Danube (Mirrorwater):** a flowing 6/8 in E with a Lydian bridge. Cimbalom-like arpeggios and wide ping-pong delay guitars.
  - **Romania (Starfall Heights):** a free pan-flute (nai-like) intro into a 144 BPM power-chord anthem in A harmonic minor, with twin guitars in the bridge.
- **Real band sounds:**
  - plucked-string guitars and bass, a valve-style overdrive with a cabinet, double-tracked rhythm guitars panned hard left and right;
  - synthesized acoustic-style drums (kick, snare, hats, toms, crash, ride) with velocity and timing feel;
  - stereo throughout, with generated hall, room and spring reverbs.
- **Sections, not a 38 s loop:** intro, verse, chorus, bridge and a Scenic View arrangement, strung into a song form of about 2 minutes.
  - **Game state picks the sections:** the intro when a run starts, the chorus when you play well, the bridge in a break.
- **Four layers in sync, switched on bar lines:**
  - pad + country instrument (menus);
  - drums + bass (running);
  - rhythm guitars (speed or Endless heat rising, or Tailwind x2);
  - the lead hook (Tailwind x3).
- **Stingers:** a musical hit on the next bar for a new Endless Zone and for a restored tower, and the song jumps into its chorus.
- **Scenic View** has its own gentle arrangement per country.
- **Between countries the songs never mix:** the old song fades out calmly over 3 s and the new country starts as it ends, from its intro or verse (owner request).
- **Mix:** every country's full mix is about -16 LUFS; the lead now sits 1 to 6 LU *below* the drums (it was about 6 LU above).
- **Tailwind notes, stamp melodies and fanfares** follow the new keys.
- **Size:**
  - desktop and Android: full quality (44.1 kHz stereo);
  - web and the portal: a compact encoding chosen from the measured spectra (pads and guitars at 16 kHz, drums mono), so the portal build stays under 50 MB.
- Sound style **OG** still plays the original loops. Sound effects and world sounds are unchanged.
- **Tools:**
  - `tools/render-music.sh` renders (`tools/music/rock_score.py`, numpy) and encodes everything;
  - `tools/music/previews.py` makes ear-check previews;
  - `tests/score_live.gd` checks the section changes in real time.
## 0.8.44.2 (2026-11-28) · Relays and towers join the game, a faster Endless, a play-time reminder

Owner playtest feedback on 0.8.44.

- **Stations are now part of Story and Endless** (on by default; never in the Daily run).
  - **Story:** a relay midway through each stretch, and the country's tower on its last stretch.
  - **Endless:** a relay every other stretch and a tower every 4th stretch.
- **Towers open zones (Endless):** each restored tower starts the next Zone and adds a Signal score bonus for the rest of the run (x1.25, x1.5, …) plus one step of difficulty. The HUD shows the Zone and the Signal bonus.
- **Full-screen repair panel:**
  - the camera zooms in on the cabinet and the device grows out of it to fill the screen;
  - the world behind is hidden and the frame rate is capped at 30, so the phone gets a real rest (power and heat);
  - the world comes back for the "power restored" moment.
- **Pause during a repair:** a bright pause button in the device header, never under a dim. Clicks on the panel are ignored while paused.
- **Bug fix (owner report):** a station could be skipped by staying in the air (jumping, sliding, hovering), and in the Lab no new one then appeared, so the road went on forever. Now a station can't be missed:
  - Kavi is caught at the cabinet even mid-air and floats down while braking;
  - a capture test flies over a tower while hovering to prove it.
- **Endless gets hard sooner:**
  - shorter stretches (42 s, was 55 s) and a steeper speed ramp (+46 px/s per level, up to 1100);
  - every obstacle type by the 2nd stretch; combos from the 2nd stretch;
  - a shorter break between stretches (5 s, was 7 s).
- **Adaptive heat:** a flawless stretch makes the next one a level harder ("Flawless! The wind picks up"), a stretch with 2 or more hits eases it back. The Daily run ignores heat so its scores stay comparable.
- **Story is livelier:** chapter speeds 520 / 575 / 630 / 690 (were 500 / 540 / 580 / 620), with slightly denser obstacles.
- **Best-chase:** once you're within 75 % of your best, the HUD counts down "N to beat your best".
- **What's new after an update:** returning players see a one-time "New in KAVI 0.8.44.2" card, with a button for the updated tutorial.
- **Tutorial:** it now ends with a relay repair (a small power panel).
- **Play-time reminder** (Settings › Accessibility): Off, 15, 20, 30, 45 or 60 minutes. Like a phone's app timer, a gentle note appears at the next calm moment (a break, a finished repair, the menu), never mid-jump.
- **Ads (stub only, no real SDK):** an opt-in "Double my Stamps with a short ad" button on the results screen.
  - It shares the 3-a-day cap and never appears in the CrazyGames build.
  - "Run again" keeps the focus, so a quick restart never meets an ad.
  - The policy change is proposed in `studio/docs/decisions/ADR-0004-ad-placement.md`.
- **More life in the world sounds:** songbirds, crickets, frogs and a distant owl (synthesized) join the gulls, woodpeckers and bells, a bit more often.
- **Sound beats:** a whoosh when the wind picks up, a chime on each new Zone.
- **Version** 0.8.44.2 (Android code 55): a *quiet build*.
  - The in-game updater and the website's `version.json` compare only the first three numbers, so players are offered an update only when the 3rd (or 2nd) number changes.
  - Builds like 0.8.44.2 are for GitHub testers.
  - Publish them as GitHub **pre-releases** so `releases/latest`, and with it 0.8.43's updater, never sees a four-part tag.
- **Second playtest pass:**
  - **Continue after a repair** is obvious now: the scene dims, the button glows and breathes, and a line says what to press. It sits on the right, clear of Kavi; centred on narrow screens.
  - **The panel background** is the open cabinet: breakers on DIN rails with blinking LEDs, cable looms, vents, bolts and a hazard stripe. It grows out of the real cabinet as the panel opens.
  - **Repair clicks are louder** (the drum clicks most of all), and the world sounds drop to 30 % while the panel is open.
  - **Sky toys in runs:**
    - balloons, planes, ships and birds react to clicks and taps mid-run too, for +50 (at most once every 4 s);
    - the tap isn't swallowed, so on a phone the move still happens.
- **Third playtest pass:**
  - **Tailwind trail rebuilt:** soft wind streamers fixed to Kavi's body instead of one line near his legs. Two come from the torso (the strongest), a light one from the back of the head and a thin one from the hips. Their roots are points on his body, so they turn with the lean, the slides and the dives. They fade in and out smoothly instead of popping, are smoothed into curves and ripple in the wind. Garage trail bits (stars, hearts, petals, snow) now come from the same places, mostly the torso.
  - **No repeated repairs:** towers no longer start with the repair you just did, and the next relay never repeats the tower's last one.
  - **Obstacles, first premium pass** (same shapes and hitboxes):
    - every obstacle surface now has a top-to-bottom light falloff, a bevel highlight on its upper edges and a soft outline tinted from its own colour (no more flat fill with a black line);
    - soft contact shadows and a little base darkening ground every obstacle;
    - parcels are 3D boxes (lit top, shaded side, glossy tape, twine, a scuffed corner);
    - the hanging sign has thickness, wood grain, a knot, two-tone ropes and metal brackets;
    - the garden gate is a real gate (pointed pickets, rails, a Z brace, iron hinges, a ring latch, ivy);
    - the hard hit-zone box around hop obstacles and signs is gone; a soft glow at the top edge plus the arrows still show where to jump.
  - **Trail, unified (fourth pass):** one wind sheet off Kavi's back instead of four separate ribbons. The torso line in the middle is the heaviest and brightest, it fades to nothing toward the back of the head and the hips, and the whole sheet narrows into one tail. It still turns with every pose. Garage trail bits come mostly from the torso.
  - New `--obsgallery` capture: one of each obstacle per country with the run frozen, for art review.
- **Tests:** 473 checks. New:
  - the Endless ramp stays beatable at every level 0–13;
  - updater version comparisons;
  - no repair repeats right after itself;
  - the mid-air station catch and a mid-run balloon tap (captures).

## 0.8.44 (2026-11-28) · Maintenance Phase I: relays, towers and three repair mini-games (dev Lab)

A second kind of play, mechanics first, no story yet: Kavi stops at broken communication relays, repairs them on a little service panel and sends the signal on. **Off by default:** normal Story, Endless and Daily play exactly as before. Try it in **Settings › Maintenance Lab** (dev only).

- **The flow:** run → "Relay offline ahead" → Kavi slows and stops by the cabinet → the panel slides up → repair → the relay lights up, hums and sends a signal pulse to the horizon → a quiet rest → **Continue** (button, jump key or A) → run again.
- **Kavi is safe during a repair:** the run is frozen, the road around every station is cleared of obstacles and holes (1100 px before, 1500 px after), the runner buttons are hidden, held keys don't fire a jump when he sets off again, and the music eases to its calm layer.
- **Three mini-games**, all with no timer, no fail state and no penalty for wrong moves, playable by touch, mouse, keys, D-pad and gamepad:
  - **Restore power:** chunky lever switches; flip them all to ON to fill the main bus. Each circuit shows a lamp plus the word ON or OFF.
  - **Reconnect the cables:** drag each plug to the socket with the same shape, or tap the plug, then the socket. Shapes and colours both match. A wrong socket just bounces the plug back, and after two misses the right socket glows softly.
  - **Set the relay address:** roll brass number drums to match the dispatch tag, then press SEND. Matching drums show a tick; a wrong SEND only blinks the drums that differ.
- **Small relays** (one task, never the same kind twice in a row, three looks: dish, antenna, solar panel) and **major towers** (all three tasks in a shuffled order, a tall lattice mast whose lights come on tier by tier while the camera eases out, a bigger signal pulse). One representative tower is named after each country; no country-specific tower art yet.
- **Relays as checkpoints:** this game respawns Kavi in place, so a repaired relay gives back one lost heart instead (can be switched off).
- **Dev Maintenance Lab** (Settings, hidden in the CrazyGames build):
  - try a small relay or a major tower, or each mini-game alone, on a quiet road where a new station appears after every repair;
  - change the panel size (Small, Normal, Big), the rest (wait for Continue or carry on automatically), the country and the heart refill;
  - switch **Stations in Story & Endless** on to try them in real runs (a relay mid-stretch, a tower on each country's last stretch, every third stretch in Endless; never in the Daily run).
  - On desktop, `--maint=relay|tower|power|cables|address` opens the Lab straight away.
- **For the future story:** the encounter sends events (`encounter_started`, `task_started`, `task_completed`, `relay_repaired`, `tower_restored`, `signal_established`, `region_completed`, `encounter_finished`). Nothing listens to them yet; the panel text is neutral ("Relay offline", "Power restored", "Signal transmitted").
- **New sounds** (synthesized): switch clicks, plug clicks, a soft low "not that one", a power hum, restore chimes and the signal leaving.
- **Tests:** 466 checks (up from 225), including:
  - 540 random puzzles that start unsolved and stay solvable after random wrong moves;
  - every mini-game solved by mouse drag, tap-tap and keys;
  - clear, solid ground around stations.
- **Runtime captures:**
  - each mini-game, the tower and a Story run with stations on autopilot (relay repaired, run continued, chapter reached, no hearts lost);
  - the handheld D-pad;
  - a portrait screen;
  - pause and restart in the middle of a panel.
- **Dev flag:** `Maint.LAB` must be off before a store release (like `Looks.DEV_FREE`).
## 0.8.43 (2026-11-27) · New world sounds, a framed icon, a steady mouse pointer

- **The icon picture's licence is cleared:** it was made with ChatGPT, and under OpenAI's terms the pictures belong to the user and can be used commercially. Re-check before a store release.
- **The Amber Shore sounds calm now** (owner: "at 3 s there's a rapid tritritri sound, and it's a bad loop"). The old loop had a buzzing cicada (noise switched on and off 45 times a second) and bright, hissy wave blocks that repeated in an obvious pattern every 36 s. It's rebuilt from scratch (`tools/art/make_shore_ambience.py`):
  - soft rolling waves of different lengths with a gentle backwash;
  - a breathing breeze and a few distant gulls;
  - no cicada;
  - 48 s long, with the end crossfaded into the start so the loop point can't be heard.
  - Checked: same loudness as before, no clicks.
- **All world sounds recomposed** (owner: "recreate all world sounds"). Built the same way as the calm sea: band-limited (no harsh hiss), no buzzing trills, events at irregular times, 48 s seamless loops, the same loudness as before (`tools/art/make_world_ambience.py`):
  - **Lanternwood:** wind breathing through leaves, soft rustles, distant songbirds singing little phrases, a far owl.
  - **Mirrorwater:** a gentle river with soft bubbling, water lapping on the boardwalk, reeds in the breeze, a few low frog croaks.
  - **Starfall Heights:** a wide mountain wind with long swells, a soft whistling gust now and then, far-off flock bells, one eagle cry.
  - Checked: no clicks, seamless joins, the same loudness. Stored as smaller OGG files (q1) so the CrazyGames build stays under 50 MB. The random world moments (woodpecker, church bell, cowbells...) still play on top.
- **A framed app icon** (owner: "looks out of place; use some corner framing, but not like a cracked early-2000s game"):
  - rounded corners like other apps, with a thin glass rim (a warm highlight at the top-left, a soft dark edge at the bottom-right), a faint vignette and a soft top sheen;
  - on Android the adaptive icon now places it in the visible area on deep navy, and **themed (monochrome) icons show a white Kavi silhouette** instead of Godot's logo;
  - Windows and the web use the same framed icon.
  - Made by `tools/art/make_app_icon.py`; preview in `~/Documents/KAVI-icon-framed-preview.png`.
- **Mouse pointer flicker fixed** (owner's screencast): near the flying paper plane or a sky toy, the pointer flipped between the arrow and the hand every few frames as the toy moved in and out of reach. Now the hand shows at once but only turns back into the arrow after the pointer has been away for a quarter second, with a slightly bigger "leave" zone around the plane.
- **Smaller web builds:** the app icon used inside the web builds is now 256 px, and the Android and Windows icon files are left out of them. The CrazyGames build is back under its 50 MB limit (49.6 MB); the 0.8.42 icon had pushed it to 54 MB.
## 0.8.42 (2026-11-27) · A real KAVI app icon everywhere (test of the owner's picture)

- **App icon on every platform** (owner: "we changed Kavi but his icon isn't; on Windows there is no icon"):
  - **Windows:** the .exe now has the KAVI icon (6 sizes from 16 to 256 px) and real version info (BADCOOL INTERACTIVE · KAVI: Letters to Lia · 0.8.42). It showed Godot's robot before, because "modify resources" was off.
  - **Android:** a new launcher icon (adaptive, so each phone shapes it). It used to be the old helmet Kavi.
  - **Web, and the game's own window:** the same icon.
- **The picture is the owner's Kavi artwork** (cropped to remove its rounded frame), so he can test it on his phone. Its licence still needs checking: it was made on an online AI site, and the site's terms must allow commercial use before a real store release. A clean code-drawn alternative is drawn and waiting (`tools/art/make_kavi_icon.py`, preview in `~/Documents/KAVI-icon-code-preview.png`).
- The old icon (`icon.svg`, the helmet Kavi) is removed.
- Includes the selection-glow fix from 0.8.41: the glow sits on the selected menu item on the phone handheld. Released files now include it.
## 0.8.41 (2026-11-27) · Sound style, a real boot sound, the new obstacles in the tutorial, an arcade handheld

**Sound** (owner feedback on 0.8.40):
- **Sound style: Modern / OG** (Settings › Sound):
  - Modern = the 0.8.40 songs plus the live world moments;
  - OG = the original short music loops and the original boot sound, without the live world moments.
- **The loud "clicking" after the boot screen:** most likely the new woodpecker, the first random world moment, which used to play about 6 s after start, right when the menu appears.
  - The woodpecker is now a soft wooden "tok" instead of a sharp click.
  - World moments wait 20 s before the first one and play a bit quieter.
- **Sound board:** every sound is a separate file in `~/Documents/KAVI-sounds` (effects, music layers, world loops, boot sounds; README inside). The owner can point at the exact one that bugs him.
- **A real BADCOOL boot sound** (Modern style), an original sound logo timed to the boot video.
  - **Owner:** the first draft's chimes sounded Japanese, but BADCOOL INTERACTIVE is a premium, luxury, established brand of the future world. Redone, same version:
    - a deep sub swell and a wide, warm analog-style pad on a D major 7 chord;
    - a tiny, restrained digital glint as each letter of BADCOOL appears, panned with the letters;
    - a soft shimmer rushing into a cinematic low boom and a big, warm, brassy Dmaj9 chord when the logo completes;
    - one glassy ping for "INTERACTIVE".
  - Made by `tools/art/make_ident_sound.py`. The video is now silent and its sound plays alongside it, so either style can be used.
- **The website now has boot sound:** browsers block sound until you click once, so the web version opens on "Click or tap to start", then plays the boot video with sound.

**Tutorial:** three new lessons for the newer obstacles, 13 in all:
- **RUNAWAY CART!** (hop a little early);
- **SHOO!** (Gust the pigeons, or scoot under);
- **BIG HOP** (hold to clear the parcel tower).

**The handheld** (phones held upright):
- **No Quit in the menu:** the power button is how you turn it off.
- **A bigger menu, closer to Kavi:** on the tall screen the title menu is about 1.4× bigger, wider and lower. The KAVI logo moves up and grows a little.
- **Arcade marquee on top:** the top border now earns its place, with a neon "KAVI · LETTERS TO LIA" sign and four **Tailwind lights** (lit by your tier in a run, a slow chase in menus).
- **Score display:** an LCD with 7-segment digits next to the power button.
  - Menus: Stamps, Sparks and Hi-score (these left the menu).
  - In a run: Score, metres and Stamps.
- **Almost no side border:** the screen now reaches nearly edge to edge.
- **Fits any window shape** (owner screenshots):
  - in a not-so-tall window the controls used to overlap the screen and the score display; now they shrink to fit (down to 60 %);
  - a nearly square window uses the normal full-screen layout;
  - the tall menu is rebuilt for the final size when the window is resized.
- **Selection glow fixed** (owner's phone video): on the bigger handheld menu, the soft glow that shows the selected item sat in the wrong place. It now sits right on the selected words.
- **Livelier buttons:**
  - the D-pad sits in a round well, and pressed arms glow;
  - A/B light up with a coloured halo when pressed;
  - a glowing accent line and a status dot in the mode tag;
  - speaker holes that softly glow with the music;
  - an embossed BADCOOL mark.
- **Vibration:**
  - a tiny buzz on every handheld button press;
  - a stronger one when the power button turns the game off;
  - a bump when Kavi trips.
  - On by default, with an on/off switch in Settings › Controls (phones and web). Android gets the vibrate permission.

**Old Kavi styles removed** (owner): the unused sprite parts of the rejected Kavi E version (`assets/kavi/`) are gone from the game, which also makes every build a little smaller. The studio's old character art (Kite and Lumi, the old concepts) moved to `studio/docs/archive/old-character-styles/`.

**Checks:** all 225 pass, including fairness with all 11 obstacle types; the game boots clean; the tutorial finishes with all 13 lessons (captured). Portrait captures at 1080×2400 show the new console.

**Not checked:** vibration on a real phone, the boot sound and the woodpecker fix by ear, and the web click-to-start in a real browser tab.
## 0.8.40 (2026-11-26) · New obstacles, real music, a livelier world, web fixes

**New obstacles** (owner: "make more obstacles and make it fun"). Each uses the buttons you already know in a new way, and every layout is still checked by the solver bot:
- **Runaway fruit cart:** waits until it's next, then rolls toward Kavi with spinning wheels and dust, so you hop a little earlier than it looks. From story chapter 1 and the start of Endless.
- **Pigeon flock:** pigeons flutter at head height. Scoot under them (they lift as you pass) or **Gust** them away ("SHOO!"). Two ways to solve one obstacle. From chapter 2 and Endless stretch 2.
- **Parcel tower:** a tall, wobbly stack with a cat napping on top. A tap-hop isn't enough: **hold Hop** (and keep holding to hover). A perfect one says "SKY HOP!". From chapter 2 and Endless stretch 3.
- Each one shows a one-time hint the first time you meet it, in every mode.
- New combos mix them with the old obstacles (e.g. pigeons then a hurdle, a cart then a sign).

**Music, rebuilt** (owner: "you need sound to be engaged, or else it's meh"):
- Every country has a real ~38-second song (verse, verse, a middle part, verse) instead of a 10-second loop of plain tones.
- It's made of three layers that always play in sync:
  - soft chords in menus;
  - drums, bass and a plucked guitar-like arpeggio when you run;
  - a **melody with echo and a shaker that joins as your Tailwind climbs** (half at x2, full at x3+). Playing well makes the music bigger.
- Drum fills lead into each new section.
- Still 100% made by code (original); now stored as OGG files (2.6 MB, smaller than the old 3.5 MB of WAV loops).

**A livelier world** (owner: the world sounds were "meh"). On top of each country's sound loop, little live moments now happen at random times, pitches and volumes, so the world never repeats exactly:
- Amber Shore: gull calls and wave swells;
- Lanternwood: a woodpecker and a cuckoo;
- Mirrorwater: splashes and a distant church bell;
- Starfall Heights: cowbells and an eagle's cry.

**New sounds:** a rumbling, clacking cart; pigeon wing-flaps with a little coo.

**Web fixes** (from the CrazyGames check; most apply to every web version):
- **P pauses** and **Backspace goes back**, everywhere. In a browser, Esc first leaves fullscreen, so web players had no reliable pause key. The in-run key hints now say "P / Esc".
- **Readable small text in small windows:** menu text never drops below about 13 real pixels (CrazyGames tests at 907×510 and 800×450).
- The About page hides "Play online" on the website (you're already there).
- **CrazyGames build only:**
  - no outside links (Downloads, Source code, Check for updates are hidden), per their rules;
  - it sends CrazyGames' "gameplay started/stopped" signals through their SDK (gameplay events only: no ads, no login, no player data);
  - text selection is off (`user-select: none`), as they ask.

**Tests:** the fairness test now covers all 11 obstacle types: 2,855 obstacles, 0 removed. All 225 checks pass, and the game boots clean.

**Not checked by ear yet:** the music and sounds were checked for loudness and length only. A preview of two songs (all layers) is in `~/Documents/KAVI-0.8.40-music-preview.ogg`.
## 0.8.39 (2026-11-26) · New home: Badcool Interactive on GitHub

- **The game moved:** the code now lives at **github.com/Badcool-Interactive/KAVI-Letters-To-Lia**, and the browser version at **https://badcool-interactive.github.io/KAVI-Letters-To-Lia/**. The owner created the Badcool Interactive organisation and renamed his account.
- All links inside the game point to the new home: About page (Play in browser, Downloads, Source), the update checker, and "Reload KAVI" on the web version. Before, the web version's update button would have opened the old, dead address.
- The website deploy and trailer scripts use the new address too.
- Old copies of the game still find updates for now, because GitHub forwards the old repo address. That forwarding stops if someone ever takes the old username, so updating to 0.8.39 matters.
## 0.8.38 (2026-11-26) · Controls at the bottom, a much bigger game screen

- **Controls moved down** (owner: "way too high up ... as if we are using a keyboard"): the D-pad, A/B and Hide/Pause now sit at the bottom of the phone, where thumbs rest, instead of right under the screen.
- **A bigger game screen** (owner: "most of the screen looks empty"): the screen now grows down to the controls, up to 1.5 times taller than wide. The game doesn't stretch; it simply shows more sky and world above Kavi. On a 20:9 phone the empty middle band is gone; on a shorter 16:9 phone the screen is about square.
- Hiding the controls gives the same tall screen, centred, with the "Show controls" pill below.
- Landscape (phone turned sideways, PC, web) is unchanged.
- Checked in 1080×2400 and 1080×1920 windows: title, menu navigation with the D-pad, a run with hop, Scenic View picker, Garage (the full suit list now fits), Settings, results with a fail scene, and hidden controls.
- Not checked on a real phone yet: the taller screen draws about 2.5× more pixels, so watch the frame rate on Medium/High.
## 0.8.37 (2026-11-26) · A modern handheld: bigger screen, smooth edges, a real power button

- **More screen:** the game now fills about 97% of the width under a thin glass bezel, with almost no margin at the top (owner: phones don't have much room at the sides).
- **Sharp and smooth:** every part of the console (body, bezel, D-pad, buttons, pills, icons) now has anti-aliased edges at the screen's real resolution; they used to look pixelated.
- **Modern look:**
  - an even, rounded matte body with a soft gradient and a faint edge highlight;
  - glass-like rounded screen corners with a light sheen;
  - glossy layered A/B buttons;
  - a D-pad with a top sheen;
  - a rounded "MENU / GAME CONTROLS" tag;
  - a dotted speaker grille.
- **Power button:** the power light is now a button. **Hold it for about a second**: a red ring fills and "Hold to turn off" shows, then the game saves and fully quits. Letting go early does nothing, so a stray tap can't close the game. In a web browser it stays a light, because a web page can't close itself.
## 0.8.36 (2026-11-26) · A prettier handheld, with menu controls

- **The portrait layout is a real little console now:** a rounded handheld body with a big rounded bottom-right corner; a screen bezel with a breathing power light and the "KAVI · Letters to Lia" name plate; an orange scarf stripe; a cross-shaped D-pad; tilted A/B buttons in a recess; slanted Hide and Pause buttons; and a speaker grille.
- **Menu controls** (owner: "so players don't have to reach the top all the time"): on every menu the D-pad works as the arrow keys (hold to repeat), **A = OK (Enter)** and **B = Back**.
- **Game controls when you start playing:** the same buttons swap with a little bounce and cross-fade:
  - D-pad up = **Hop**, down = **Scoot** (left and right dim);
  - A = **Gust**, B = **Letter**, with your letters left shown under it;
  - plus a **Pause** button.
  - A label shows which set is active ("MENU CONTROLS" / "GAME CONTROLS").
- **Only one pause button:** while the controller is showing, the on-screen pause button (top right of the run) hides. It comes back when you hide the controller.
- Tested in a 750×1195 window:
  - D-pad down moved through Endless Road → Daily Relay → Scenic View, and A opened the Scenic View picker;
  - in a run, D-pad up made Kavi hop and lit the button;
  - Hide centres the screen with a "Show controls" pill.
## 0.8.35 (2026-11-26) · Portrait mode, Scenic picker, prettier Medium, new Lia, smoother phones

- **Portrait mode, Game Boy style:** when the window or phone is taller than wide, the game shows as a screen at the top with a controller deck below:
  - a Hop/Scoot rocker, a big Gust button, a Letter button showing your letters left, and Pause and Hide;
  - Hide tucks the deck away (remembered) and a "Show controls" pill brings it back;
  - it works on PC too: make the window tall;
  - phones can now rotate between landscape and portrait (Android's rotation lock is respected);
  - landscape looks exactly as before; the game is drawn through a new display shell (`scripts/shell.gd`) at the window's real pixel size.
- **Scenic View picker:** choose the country (the whole journey, or Greece, Bulgaria, the Danube or Romania), the look (like Settings, Classic, Day or Evening) and the sounds (music and world, world only, or quiet). Leaving Scenic View restores your own settings.
- **Prettier Medium:** smooth (anti-aliased) edges on Kavi, the hills and the obstacles, which used to be jaggy. It also gets soil layers in the ground, more grass, more trees and props, lit village windows and more background people. The Graphics page pictures were re-rendered.
- **Smoother on phones and in browsers:** the three hill layers take turns redrawing (far every 3rd frame, middle and near every 2nd) and slide smoothly in between; during runs the sky redraws every other frame. On this PC that cuts the per-frame drawing work by about 20% (8.1 → 6.5 ms at High). Not yet measured on the phone.
- **Lia v4:** redrawn to match Kavi's current style while keeping her approved identity:
  - a bob-shaped lilac-white helmet with a fluffy white cap, four big lilac flowers and one on a curled stem;
  - a deep plum screen with tall soft eyes, a sparkle and blush;
  - a white blouse dress with an embroidered hem, and a deep purple shawl with Romanian stepped diamonds, a rosette brooch and a swaying lilac fringe;
  - jointed white legs with lilac knees and boots, mitten hands, and a sketchbook with a spiral binding and a heart doodle;
  - she waves when she's happy and hops a little with heart eyes. Shown in the reunion.
- **Fixed:** closing the game could print audio "leaked" lines in a terminal (always when closed during the first ~5 s, and sometimes later). The quit now gives the audio thread a moment to let go; both cases are clean.
## 0.8.34 (2026-11-25) · Funny fails, naps and sulks, big Graphics previews, KAVI app ID

- **Fixed (owner's error list):** checking suits printed hundreds of "Invalid polygon data, triangulation failed". The **Teapot** suit's spout was drawn as a shape that crossed over itself; it's redrawn, and a new scan tries every one of the 140+ Garage items with zero errors.
- **Straight legs again:** the notebook, map, eating, photo and stretch poses kept the old crouched feet, so the longer 0.8.31 legs folded. They now stand tall like the idle pose (breathing no longer bobs the feet).
- **Obstacles fit his height:** shop signs are drawn 16 px higher, so the taller Kavi slides under them with a little air instead of his antenna grazing the board (the hit line is unchanged, so difficulty stays the same).
- **Funny fails instead of the endless spin** (on the results screen he used to roll forever and sink through the ground):
  - Losing a heart: he trips and faceplants.
  - After the last heart, one of three scenes, each with speech bubbles:
    - **Cry:** sits down, head back, tear fountains: "WAAAAAAH!"
    - **Kick:** "Dang it!", kicks a pebble, wobbles, falls flat with circling stars: "...ow." then "I meant to do that."
    - **Flop:** a face-down tantrum: "Nooooo! Not fair!!" then "...okay. One more run."
  - He's moved onto solid ground (out of any gap, nearby obstacles puff away) and shown left of the results board.
  - New faces: crying (T_T) and grumpy.
- **Props on the menu:**
  - Watching the view, he sits on a striped camping chair (it used to look like squatting in mid-air).
  - Dozing, a comedy bed pops in: headboard with a heart, pillow, a starry blanket and floating Zzz.
- **Settings nap:** after 16 s in Settings or About he yawns "*yawn*... wake me up when we run!" and goes to sleep in his bed.
- **Garage sulk:** after 9–14 tries (or 50 s), a chair pops in and he sits with crossed arms: "I wanna see Liaaaa!", "When are we going to Liaaa???", "Pleeease press Play!"… Trying something new gets him back up.
- **Speech bubbles** are drawn above menus and the results board, follow the Garage zoom, and stay on screen.
- **Graphics page:** a big panel where Kavi stood shows the focused preset **by day and in the evening** (960×540 pictures, cross-fading as you move along the presets). New tool: `tools/make-preset-pics.sh`.
- **Mouse pointer:** a new soft, cute KAVI pointer, on by default: a 32 px rounded arrow (cream with a thin navy outline, a soft shadow and an orange scarf stripe) and a mitten hand with an orange cuff and a pink heart for clickable things. FossaCursors was the mood reference; the art is original, drawn by `tools/art/make_cursor_soft.py`. The old pointer was 48 px. Settings → Controls → Mouse pointer → Normal uses your computer's own pointer.
- **App ID and folders:**
  - The Android package is now `interactive.badcool.kavi` (was `studio.badcool.voltrun`), after BADCOOL INTERACTIVE. Phones install it as a new app, so progress on the phone starts fresh (owner OK: still in development); the old app can be uninstalled.
  - On PC, the old `volt_run_save.json` is now moved into the KAVI folder as `old_volt_run_save.json` after your progress is copied (verified byte for byte before the original is removed).
  - The other files in the old `VOLT-RUN` folder (`volt_settings.cfg`, caches) belong to the legacy VOLT/RUN project, which studio rules keep read-only, so they stay where they are.
## 0.8.33 (2026-11-25) · KAVI everywhere, Classic colours, Kavi comes alive on the menu

- **The name is KAVI: Letters to Lia everywhere:**
  - The project name, the window and the OS audio mixer entry (it showed "VOLT/RUN · Sound").
  - Windows company "BADCOOL INTERACTIVE"; the APK is now `build/kavi-debug.apk`.
  - Code comments no longer mention VOLT/RUN, Kite or Lumi.
  - Saves now live in `BADCOOL INTERACTIVE/KAVI/kavi_save.json`. On first launch an old VOLT/RUN save is copied over (never moved or deleted); tested with a sample save.
  - The Android package ID stays `studio.badcool.voltrun`: it's invisible to players, and changing it would make phones treat KAVI as a different app and lose its data.
  - The GitHub repo name waits on the owner's organization.
- **Time of day → Classic** (new default): the original colourful sunset palettes with a lighter grade. Evening is a little less dark (grade 0.9) and Day a little less washed out (grade 0.62).
- **Kavi on the menu has a life** (a new activity every 9–14 s):
  - He sits and watches the view.
  - He writes in his notebook with a comic speech bubble showing the line. About a third of the time it's a terrible try ("Roses are red, robots are... metal?"), followed by a nervous sweat face, a laugh and "Haha... I'll try again!".
  - He checks his map, nods along to music with floating notes when he wears headphones, and dozes off after a minute.
- **New faces:** laugh (>w<), wink, sleepy (with a drifting z), music, sweat (^^;), starry eyes and think.
- **Humanoid torso:** broad shoulders narrowing to a waist, with a separate hip piece, in the side and front views (owner: "limbs attached to a drum").
- **Garage:** a one-line explanation of what each tab changes. Picking a Letters colour makes Kavi throw a preview paper plane in that colour.
- **Garage trails** (stars, hearts, petals, snow) are bigger (9 px), more frequent, last longer and have a soft dark edge, so they read on bright daytime skies.
- **Extreme graphics:** checked again with the owner's exact save at 2560×1496; the MSAA warning didn't reproduce.
## 0.8.32 (2026-11-25) · Extreme really smooths edges, no warning

- **Fixed:** on Extreme, Godot printed "2D MSAA is enabled while there is no 2D content". The world is drawn as the glow environment's background (canvas layers up to 4), which goes through the 3D pipeline, so 2D MSAA never touched it, and 3D MSAA doesn't either (both checked in captures). Extreme now uses FXAA, a screen-space filter that does smooth the world's edges (verified on a hill silhouette). It switches on only after the intro, and the warning is gone. The Extreme help text now says "smoothed edges (FXAA)".
## 0.8.31 (2026-11-25) · Taller Kavi, readable daytime, clouds

- **Kavi's proportions:**
  - The upper body is lifted 11 px and the legs grow to reach the ground (thigh and shin 15 → 20.5), so his legs are now longer than his head. This applies in the side and front views and to every costume.
  - A thin, soft silhouette outline separates him from the world (1.3 px at 70%); limb outlines are half as thick.
  - The scarf is a thick wrap with a fold and a knot, and its tails are about 35% wider.
  - The headphones have their own graphite band and cups with orange cushions, a highlight and shading, independent of the suit colour.
- **Intro sound:** the 0.8.26 cue was mixed very quietly (average −32 dB, peak −19 dB). It's now at −19 dB average and −6 dB peak with a limiter; the picture is untouched.
- **Mouse** hides during runs and Scenic View after 1.5 s without movement, and reappears when moved.
- **Garage keyboard:** the ten tabs act as one row. Left and Right go through every tab in order, Down from any tab enters its items, and Up goes to the exchange. Down from Suits used to land on Antenna.
- **Daytime readability:** a soft navy veil behind the menu, logo and quote; firmer text outlines; an orange selector diamond and underline with a dark edge.
- **Smooth lighting:** the sunlit sides of temples, roofs, towns, obstacles and birds now cross-fade as the sun passes, instead of snapping from one side to the other.
- **Clouds:** 3–7 soft, flat clouds drift slowly. They're white by day and tinted with the sunset in the evening.
- **Greece** has whitewashed villages beside its windmills instead of tall city blocks.
- **About page** redesigned: "CREATED BY Singh Baljeet · BADCOOL INTERACTIVE", a one-line description, and the version with "Made with Godot Engine 4.7.2".
- Five capture runs (menus, obstacles, sky, settings, Garage) show no script errors.
## 0.8.30 (2026-11-25) · Trails that behave, and a world full of life

- **Garage trails** (stars, hearts, petals, snowflakes) are now dropped into the world: once they leave Kavi they drift and fall where they are. They used to ride along with him and jump up to his height (owner's recording).
- **Tailwind trail:** its anchor follows Kavi's pose smoothly (low behind him on a slide, a little higher on a dive), so it no longer snaps to an odd angle when he slides (owner's recording).
- **Nature sounds** mixed gently under each country's world sounds (about 45% of the bed, still seamless loops):
  - The Amber Shore: cicada swells and distant gulls.
  - Lanternwood: crickets, leaf rustles, a far cuckoo and a soft owl.
  - Mirrorwater: frogs and water plinks.
  - Starfall Heights: distant sheep bells and a lone high bird.

  New tool: `tools/art/add_nature.py`.
## 0.8.29 (2026-11-25) · A real speed trail, and "one more run" moments

- **Running trail rebuilt:** it used to be loose line segments whose length depended on frame rate (a stub on 120 Hz screens, gone on slow phones) and that only appeared at Tailwind ×3. It's now a smooth, tapered swoosh behind Kavi's back, sampled 60 times a second, so it's the same length on every screen. It's in the Tailwind colour from ×1, grows with each tier, has a bright core, and glows at ×3–×4.
- **Stamp streaks play a melody:** pickups climb the country's musical scale while you keep collecting (each within 0.7 s), instead of a random pitch.
- **New best, mid-run:** passing your best score during a run plays a short fanfare, shows "NEW BEST!" and sends out a gold ring. It happens once per run.
- **Milestones:** a soft chime and a "500 m" (1000 m, …) toast every 500 m.
- **Results:** the score counts up with soft ticks and lands with a chime (a fanfare and a pop on a new best). If you finish within 20% of your best: "So close! Only N points from your best."
- **Review of Codex's 0.8.25–0.8.26:** all 22 suits checked in the Garage close-up (the full animal costumes look right); tests pass and there are no warnings at exit. Kept as they are.
## 0.8.28 (2026-11-25) · No more automatic slides

- **Fixed (present since the first version):** Kavi slid under every sign on his own and scored a "perfect", even with no input. The rule meant to keep him crouched while already under a sign also *started* a slide the moment he reached one. He now only stays down if the player was already sliding. A new test checks both cases: with no input he hits the sign; holding down slides under it. The fairness bot still clears every generated course.
## 0.8.27 (2026-11-25) · Daytime, steadier plants, lighter by default

- **Day and evening:** Settings → Graphics → Time of day (Auto, Day, Evening). Auto follows the device clock (day 07:00–18:59). Each country has a daytime palette with a blue sky, a high sun and light haze; stars, lamps, windows and lighthouse beams are off, sunbeams are softer, and the world grade is lighter. Evening is unchanged.
- **Front-row flicker, second fix:** batched shapes (foreground leaves and grass clumps, ferns, fronds and ground grass) are now drawn as small batched primitives instead of per-frame triangle arrays. In the owner's phone recording the leaf fills vanished while their outlines stayed, and fills are the per-frame polygon path. PC cost is about the same, with roughly 5% fewer draw calls. Not yet confirmed on the phone.
- **Lighter by default:** the floating out-of-focus lights from 0.8.15 are off unless Extreme or Custom → Floating lights is chosen (owner: the game ran better before them). When on, they and the drifting motes use one soft textured quad each instead of large filled circles.
## 0.8.26 (2026-11-25) · Animal costumes and in-game updates

- **About → Check for updates** looks up the latest stable GitHub release on demand. When KAVI is current, it shows “♥ We’re still the best!”
- If an update is available, desktop and Android download the platform build and verify its size and GitHub SHA-256 digest. Desktop can restart into the verified update. Android opens its own installer for confirmation. The hosted web build offers a reload once its new version is ready on GitHub Pages.
- **Full animal costumes** give the eight recent suits and the original Kitty and Bunny their own body palettes, shaped face glass and animal details. The new suits are Tiger, Axolotl, Bat, Red Panda, Otter and Turtle. Kavi’s eyes, expressions and selected face style stay with him.
- Existing cosmetic choices and save indices are preserved.
- **Latest published release** in About opens GitHub's public release. Check for updates identifies a local preview that's ahead of GitHub.
- **Studio intro** has a soft five-second stereo swell with softer breath, a warmer chord and a subdued stereo tail that follows the logo. The intro mix is set to 45% of the earlier preview level and follows the Master slider. The mouse stays hidden during the video, any loading hold, and the reveal. Game audio fades in afterwards.
- **World audio** has new stereo loops with breaking surf, spaced forest calls, river riffles and moving mountain gusts. World sounds default to 45%. The four loops are closer in loudness, with softer surf foam and river bubbles, gentler forest calls and gradual wind gusts.

## 0.8.25 (2026-11-25) · Settings, world audio and the Garage

- **Settings** has Sound, Graphics, Controls, Accessibility and About pages. Question marks explain options. Master, music, effects and world sounds use independent sliders.
- **Graphics** has Auto, Low, Medium, High and Extreme, with comparison images and the live world beside the menu. Extreme adds 4× 2D anti-aliasing and more effects and removes the engine frame cap. Custom starts off and exposes scenery detail, glow, rays, floating lights, effects and frame cap, plus resolution on supported phones.
- **Performance** adds a simple or detailed overlay, session stats, a recent 10-second window and average, 1% low and 0.1% low FPS. Run benchmark measures 10 seconds of Scenic View at High and chooses a Low, Medium or High starting point for Auto. The benchmark keeps its test settings fixed until the result. First-launch Auto samples the rendered scene during the intro reveal.
- **World lighting** follows the visible sun or moon on mountain faces, town buildings, temple roofs, obstacles and airborne scenery. Balloons have a warm burner glow, and airplanes have coloured wingtip lights and white strobes.
- **World sounds** crossfade between Greek surf, forest birds, the Danube and mountain wind. Scenic View gives them the most room in the mix.
- **Garage** adds Lion, Bear, Fox, Panda, Frog, Penguin, Bee and Dino suits, five accessories, three bag designs, three face styles, four trails and four letter colours. The ten tabs switch on focus, the item list scrolls to the focused item, and the Back button stays visible. All cosmetics are free in this development build.
- **Save compatibility:** older saves get default values for new settings and cosmetics. Previous suit and scarf indices are preserved.

## 0.8.24 (2026-11-25): About screen, likely fix for vanishing front plants on phones
- **About screen** (Settings → About KAVI): game name, version, Godot version, "Made by Baljeet Singh · BADCOOL INTERACTIVE", and buttons to play in the browser, get downloads and updates, and view the source on GitHub. For a store release to children, external links will need a parental gate.
- **Front plants vanishing on phones:** the owner's phone recording showed the whole front-row agave missing for seconds at a time, while on PC (including the phone's 2800×1280 shape and its 1080p scaling) it never happens. Likely cause: the mobile renderer culling a painter with a wrong automatic bounding rect. Every painter now sets a custom, all-covering rect, so Godot never culls it. Not yet confirmed on the phone: the USB debugging link kept dropping.
- **Debug builds only:** a foreground recorder writes `user://fg_debug.json` (25 s after the intro) for phone diagnosis. New capture modes: `--titlefg`, `--about`; new test flag `--phone-scale`.
- **PC setup for phone testing:** the owner added `/etc/modprobe.d/honor-adb.conf` (`usb-storage quirks=339b:107d:i`), so Linux ignores the Honor's virtual CD drive; the drive was making the USB link reset over and over.
## 0.8.23 (2026-11-24): the flicker found, a smoother intro on phones
- **Fixed the flicker** (the owner's phone recording): the front-row leaves blinked between solid and outline-only from frame to frame. Each leaf was one outline polygon; as it swayed, the pointed tip sometimes made a shape the engine couldn't triangulate, so the fill was silently skipped for that frame. Leaves are now built from triangles between their two edges, which can't fail. The same fix applies to the ground grass rows and the foreground grass clumps, which were long zigzag outlines.
- **Smoother intro on phones** (measured on the Honor Magic 7 Pro with the new debug-only `user://intro_timing.json`):
  - The game world was drawn behind the video the whole time, about 16 ms per frame on the phone, so the intro ran at roughly 10–15 fps. Now the world is drawn only during the warm-up steps and hidden until the video ends. Measured on the phone: about 34 → 51 fps after the warm-up.
  - The heavy warm-up now happens on a few black frames before the video starts, so the video begins smoothly. Text warm-up during playback is limited to 2.5 ms per frame. (This last step isn't measured on the phone yet; the USB connection kept dropping.)
- **Clean intro exit:** when the video ends it is swapped for the identical still frame, and the logo, glow and black edges fade out as one piece with a gentle shine-out (scale up 5%, glow swells and fades, 0.8 s). The video square used to fade out after the black edges.
- **Phone save history:** the phone's KAVI data folder dates from a fresh install at 20:35 on 2026-11-24, before any USB testing. Device installs are updates only (`adb install -r`), and benchmarks are save-isolated.
## 0.8.22 (2026-11-24): fixes, zero exit warnings, first real phone benchmark
- **Fixes:**
  - The Danube landmark bridge now has sloped approach embankments at both ends, running down into the hills; it used to end in mid-air.
  - Title: the paper-plane tip hides after the first delivery (it overlapped "Letters delivered"), and the quote sits lower with more space.
  - Balloons no longer pop into view: their look and presence are decided once per lap across the sky, and a lap only changes while they're off-screen. They used to switch every 72 s.
  - Plane smoke hearts are one clean line: smoke is laid every few pixels along the plane's path (it came from a point behind the tail and kinked at the sharp turns), and planes flying left draw the heart mirrored.
- **Intro:**
  - It always plays in full (no skip).
  - The game's sound is muted under the intro, then rises over 2.5 s with a soft curve.
  - Android Back does nothing during the intro or on the main title, so only Home or the swipe gesture leaves the game. It still steps back out of menus and pauses a run.
- **Zero warnings at exit.** Closing now stops the music, finishes background loads, releases the cursor images and shared statics, waits a few frames for the audio thread, then quits. The two intro images are saved as RGBA (no format-conversion warning). A verbose run reports no leaks, errors or warnings.
- **Device benchmark:**
  - Debug builds read benchmark arguments from `user://bench_request.txt`, pushed over USB, because Android launchers drop command-line arguments. The run is save-isolated: the player's save is never read or written.
  - New `tools/phone-bench.sh`. The benchmark now reports fps average, 1% and 0.1% lows, GPU time and the device name.
- **Honor Magic 7 Pro (Snapdragon 8 Elite, Adreno 830, screen capped at 60 Hz)** — evidence in `studio/docs/evidence/2026-11-24-phone-bench/`:

  | Setting | fps avg | 1% low | GPU ms | Draw-building ms |
  |---|---|---|---|---|
  | High | 42.7 | 38 | 3.9 | 16.4 |
  | Medium | 55.7 | 46 | 4.2 | 12.9 |
  | Low | 60.0 (cap) | 60 | 5.1 | 9.1 |
  | High, country change | 39.8 | 32.5 | 4.5 | 17.1 (max 24.4) |

  The phone is limited by the CPU rebuilding the drawings every frame, not by the GPU. Heaviest parts on High: near hills 4.0 ms, ground 2.7, foreground 2.0, far hills 1.9, Kavi 1.7. Next: cache the still scenery.
## 0.8.21 (2026-11-24): BADCOOL INTERACTIVE studio intro
- **Studio intro:** the game now opens on the owner's 5 s BADCOOL INTERACTIVE ident.
  - Converted to Ogg Theora, 1920x1080 at 60 fps (531 KB), and letterboxed to 16:9 on any screen.
  - It replaces the KAVI key-art loading screen.
  - The start is black throughout: Godot's boot splash is plain black and the web page is black, so it flows straight into the video.
- **Loading happens behind the video:** music on background threads, text sizes, each menu and gameplay screen, and all four countries.
  - When the video ends and the game is ready, the title fades in with the menu slide-in; a new player's tutorial starts instead.
  - If loading isn't finished, the last frame of the logo stays and breathes: a soft glow rises and falls over a 2.6 s cycle while the logo dims and brightens.
  - Below it, a slim silver-platinum bar with a moving sheen tracks real progress. It floats above the bottom edge.
- **Graphics picked during the intro:**
  - On first launch with Auto graphics, the frames drawn behind the video choose Low, Medium or High. GPU time is used where the platform reports it, otherwise frame time.
  - Only frames after the loading work count. Later launches use the level that auto-graphics learned in play.
- **Skip:** after the first full viewing, a tap, click or key skips the video (the game still waits until it's ready).
- The web loading bar is now slim silver on black, and the web page no longer shows a splash image.
- Measured: ready at about 5.1–5.2 s in the capture rig and in a real browser (the video length); the hold screen was tested with `--slow-load=9`. New capture flags: `--loading`, `--slow-load=N`.
## 0.8.20 (2026-11-24): the same look on phone and PC
- **Fixed: the game looked pale and washed out on Android** (owner's screen recording from an Honor Magic 7 Pro). HDR 2D renders differently on PC and Android: on PC colours came out darker and richer, the look the game was tuned with, while Android showed plain, pale colours. The 0.8.19 Kavi colour correction then double-brightened him on the phone.
- **HDR 2D is now off on every platform and quality level.** The moody look is applied on purpose by a colour-grade shader on the world layers (sky, hills, ground, obstacles, effects, foreground). Measured against the old PC look, the result is nearly identical.
  - Kavi, Lia, the HUD and the menus are not graded, so they show their true colours everywhere. Kavi's 0.8.19 colour-correction shader is gone.
  - A tiny dither stops dark sky gradients from banding.
  - Glow now blooms near-white lights (threshold 0.90).
  - 8-bit colour is also lighter work for phone GPUs than HDR.
- New key art and loading picture in the final look. Benchmarks are unchanged.
- Not verified on the phone yet: the owner tests first.
## 0.8.19 (2026-11-24): smooth on phones, prettier Low, cuter Kavi
Owner report from an Honor Magic 7 Pro: flicker, quality dropping from High to Medium or Low, a longer boot, and the menu lagging as it slid in.
- **Loading screen with warm-up** (replaces the 0.8.17 warm-up that ran during the menu slide-in):
  - The key art stays up with a progress bar while music loads on background threads. Each in-run text size is prepared within a time budget per frame.
  - Each menu and gameplay screen (route choice, pause, results, out of hearts, settings, Garage) and each country is drawn once behind it.
  - Then the title fades in and slides in smoothly; a new player's tutorial starts after it.
  - The glyph warm-up now covers only the 42 size/outline pairs the HUD really uses (0.8.17 did 216 combinations).
- **Auto graphics fixed:**
  - Every device now starts on High (phones started on Medium).
  - The median frame time is checked over 2 s windows, so one-off hitches no longer count. It needs two slow windows in a row to step down, and steps back up once per session when GPU time shows clear headroom.
  - Changes wait for a calm moment (title, breather, run start) instead of happening mid-run, and the level is remembered for the next launch.
- **Flicker:** HDR now stays on at every quality level. Auto-quality used to switch HDR off mid-run, which flashed the screen and shifted every colour.
- **Phones above 1080p:** Medium and Low draw at 1080p and scale up (about 30% fewer pixels); High stays at full resolution.
- **Low is pretty now:** same rich colours as High (it was pale because HDR was off), plus light rays, balloons, two-tone grass, flowers, foreground grass, soft light specks and Kavi's trail. Low still skips the glow post-process and some scenery density.
- **Kavi (and Lia) in true colours, with no black outlines:**
  - With HDR on, plain colours render darker and more saturated; the world keeps that moody look, while the characters are now re-encoded to their real bright colours (owner: the Low Kavi was cuter).
  - Kavi's shapes no longer get black outline strokes at any quality.
- New loading-screen key art in the new look. Draw timing in Painter only runs while benchmarking.
- Medium benchmark: 5.8 ms, 461 draws. Low: 4.4 ms, 314 draws.
- Not verified on a real phone yet.
## 0.8.18 (2026-11-23): obstacles with character
- **Every country has its own hop obstacles** (60% of the time; the rest are courier parcels). Hitboxes are unchanged:
  - Greek amphoras with a black-figure band, and crates heaped with oranges.
  - Forest log piles with a little mushroom on top.
  - Danube barrels with iron hoops and a rope coil.
  - Mountain snowmen with a carrot nose and a red scarf.
- **The scoot sign hangs from a proper gateway** that stands on the ground: stone with ivy in Greece, timber in the forest, lantern poles by the Danube, icicles in the mountains. Fixed: the sign's posts used to run straight up off the top of the screen.
- **Gaps have depth instead of a black box:** sea glinting below in Greece, a fern ravine in the forest, the river by the Danube, an ice-blue crevasse in the mountains. Rocky lips at both edges.
- **Obstacles react:**
  - Hop obstacles wobble when cleared; the sign swings after Kavi scoots under it, more on a perfect.
  - A perfect clear bursts confetti from the obstacle itself.
- **Less repetitive:** the generator never places the same single obstacle three times in a row.
- Performance (Medium benchmark): 5.68 ms, 489 draws (0.8.17: 5.45 / 460).
- Capture mode `--obs` (autopilot through all four countries).
## 0.8.17 (2026-11-23): smoother country changes, lighter everywhere, current Kavi on the loading screen
- **Fixed: hitch when the country changes** (owner felt it going from Greece to Bulgaria). Measured with the new `tools/bench.sh … --bench-transition`, where the run starts in Greece and switches to Bulgaria at 5 s:
  - Cause: the chapter card and popping texts drew letters at font sizes not yet rasterised, so one HUD frame took 6.7 ms.
  - Fix: every letter is rasterised up front, a few font sizes per frame while the title is up. Toast pops and the route countdown now scale the drawing instead of changing the font size. The worst HUD frame during the switch is now 1.8 ms.
  - Each country's music is now loaded at start instead of at the switch.
  - Overall, the worst frame during the switch fell from 17.7 to 9.2 ms of draw-generation time.
- **Lighter everywhere, same look:**
  - Rounded rectangles and ellipses (Kavi's parts, ground stones and more) are cached instead of rebuilt every frame; a cache hit is about 12× cheaper.
  - Medium benchmark: draw generation 6.3 → 5.45 ms, draw calls 467 → 460.
- **Low quality is lighter for low-end devices:** fewer fern fronds and no extra grass clumps in the foreground. Low benchmark: 4.35 ms, 278 draw calls.
- MSDF fonts were tried and rejected: they removed the hitch too, but cost about 48 draw calls because text stops batching.
- **Loading screen:** new key art with the current (original) Kavi waving at Lia; it was still the 0.8.8 sprite Kavi.
- **Title quotes** change every 30 s (was 12 s) and on every return to the title.
- Benchmark output now has a per-layer cost breakdown (`tags`, `tags_tr`).
## 0.8.16 (2026-11-23): love lines on the title, shuffled
- **Title quotes:** Kavi's 9 notebook lines are now mixed with 24 short public-domain love lines, each credited:
  - Shakespeare, Elizabeth Barrett Browning, Burns, Christina Rossetti, Byron, Robert Browning, Yeats, Shelley, Sara Teasdale, Emily Dickinson, Marlowe, Tagore, Emily Brontë and Keats.
  - Mostly sweet, a few deeper ones for grown-ups.
  - Each line was matched word for word on Wikisource. Two that could not be matched were left out.
- **Randomizer:** a shuffle bag, so every line shows once before any repeats. It reshuffles each time you return to the title, and the same line never shows twice in a row. Long lines split over two rows.
- Capture mode `--quotes`. Ledger row for the quotes.
## 0.8.15 (2026-11-23): new suits, a richer ground, a fluid Garage, Kavi's poems
- **Five suits that change Kavi's silhouette** (his face screen and scarf always stay):
  - Astro Bubble: a fishbowl dome with a collar.
  - Teapot: wide head, spout, lid and handle.
  - Bunny: tall ears, one floppy.
  - Blocky: square head with bolts.
  - Sprout: leaves and a little flower.
- **Garage is fluid:**
  - Moving along the category tabs with the arrows, A/D or the mouse switches the list straight away; no Enter needed.
  - Only the list rebuilds, with a quick staggered slide-in, so the tabs, wallet and focus stay put.
  - Down from a tab enters the list; Up from the first item goes back to the selected tab.
  - Kavi does a springy squash each time his look changes.
- **Ground and foreground** (owner: unchanged since the first version):
  - The ground takes the world's colours: lit near the top with sunlight washing down its face, deepening below, with soft soil strata.
  - Two-tone grass, sunlit at the front, plus wildflowers per country: Greek poppies, forest bluebells, Danube buttercups, and frost glints on the snow.
  - Softer contact shadow under the path.
  - Near-camera plants carry the scene's colour with a stronger sunlit rim, little grass clumps between them, and soft out-of-focus light specks drifting in front of the lens.
- **Kavi's poems** (his name means "poet"): a line from Kavi's notebook fades in under the logo every 12 s (9 original lines), and four breathers show him writing in his notebook.
- **Cursor:** a soft, rounded cream-to-peach arrow with a teal edge and a gentle shadow, in a modern desktop style. Hover adds the glowing kite diamond.
- **Performance** (Medium, chapter 2 benchmark): 0.8.14 was 438 draws / 5.8 ms script; 0.8.15 is 467 / 6.3. The bigger jump since 0.8.8 (365) comes from going back to the code-drawn Kavi in 0.8.9.
- Capture mode `--suits`.
## 0.8.14 (2026-11-23): tidy keyboard menus, lighter title, plane flies its heart
- **Keyboard navigation is predictable** (owner: A/D and the arrows felt messy). Every screen's buttons are grouped into rows, where a horizontal box is one row. Up/Down (W/S) step between rows and wrap around; Left/Right (A/D) move along a row and wrap, and do nothing on single-item rows, so focus never jumps somewhere odd.
- **Lighter title screen again** (owner: the 0.8.13 shade made the game feel dark). Menu text instead gets a soft drop shadow and a thin ink outline (custom drawn in `MenuItem`), and labels and headings get shadows too.
- **The plane flies its smoke heart:** its nose follows its path through the heart, rolling through the loop, and the smoke comes out of its tail, so the heart is drawn behind it.
- **New cursor:** a chunky cream arrow with an ink outline and a teal edge, replacing the paper plane (owner: too many paper planes). The hover version still adds the glowing kite diamond.
## 0.8.13 (2026-11-23): sky toys, custom cursor, keyboard menus
- **Clickable sky and sea on the title screen and in Scenic View** (classmates kept trying the balloons):
  - Balloons: hop with a burner puff and a squash; a tiny passenger waves, a heart floats out and it calls "Hello!" or "Ahoy!". Three quick clicks send it whooshing up and away ("Wheeeee!"), then it floats back.
  - The plane loops a smoke heart into the sky ("Sending love!").
  - Ships: toot their horn and puff steam with a music note ("Toot toot!"); the ship bobs.
  - Birds: scatter and tweet, then regroup.
  - The paper plane bumps balloons and birds when it flies into them.
- **Custom mouse cursor:** a cream paper-plane pointer, and a glowing kite-diamond version over anything clickable (menu items, sky toys, the paper plane). Desktop and web only. Made by `tools/art/make_cursor.py`.
- **Keyboard menus:** WASD as well as the arrows, and E as well as Enter and Space to select. If nothing has focus (the mouse was used last), the first menu key focuses the first item.
- **Easier to read:** a deeper, wider shade behind the menu column; unselected items are brighter with a stronger outline; soft hover ticks.
- The title rows are only as wide as their words, so the sea and sky behind them stay clickable. Before, clicking a ship behind "Scenic View" would have started Scenic View.
- The paper-plane tip now sits under the logo instead of following the plane. Capture mode `--sky`.
## 0.8.12 (2026-11-23): route choice countdown
- **Route choice after a breather ("A fork in the road"):** now shows a big countdown and a draining bar (7 s). In the last seconds the number and bar turn orange, then red, pulse with each second, tick with rising pitch and shake, and the screen edges throb red (off with Reduced motion).
- **Easy option (owner idea):** with about 2 seconds left, the Scenic route becomes a glowing "EASY ROUTE: tap anywhere!". Any key, click or tap (except on the Wild route or the pause button) takes it, and it is picked automatically at zero.
- The choice panel uses the new menu style and sits right of Kavi so it never covers him.
- **Fixed:** pausing during the choice no longer eats the countdown. It has its own timer, which used to be the global state timer.
- Up/Down still pick Wild/Scenic directly; that handling moved to `_input` so menu focus can't swallow the arrow keys. Capture mode `--junction`.
## 0.8.11 (2026-11-23): paper-plane mini-game and Quit
- **Title mini-game (owner idea):** click or tap near the paper plane to push it away from where you clicked (click above it and it dips, click below and it climbs). Steer it to Kavi: he waves with heart eyes, the plane circles him and you get "Letter delivered!" plus a counter. Click too many times too fast and it stalls, tumbles and falls, and a new plane glides in from an edge. A hint shows until the first push.
- **Quit:** a Quit item with a "Leave the game?" confirmation on Linux, Windows and Android. Hidden on the web build, where closing the tab is how you leave.
- **Esc / Android Back:** leaves Scenic View, pauses a run, steps back out of a menu, or asks before quitting from the title. Before, Android's Back quit the app instantly, even mid-run (`quit_on_go_back` is now off).
- Capture mode `--plane` (steer, deliver, stall, quit dialog). `tools/capture.sh` takes `VOLT_TAIL` for longer logs.
## 0.8.10 (2026-11-23): a more fluid title screen
- **Menu:** the rows slide in one after another, and a soft warm light band glides to whichever item you hover or select, sized to the words. The focused item swells slightly. Reduced motion turns off the slide-in.
- **Logo:** a sheen sweeps across KAVI every few seconds, and letters hop up and glow when the mouse passes over them.
- **Ambience:** warm motes of light drift up through the title scene, twinkling, with gentle mouse parallax (14/26/40 motes on Low/Medium/High).
## 0.8.9 (2026-11-23): the original Kavi is back
- **Owner request:** bring back the Kavi from before the full replacement. `scripts/kite_view.gd` is restored from 0.8.4: the code-drawn white and teal robot with a TV head, red scarf and blue boots, plus his faces, wobbly limb-jet hover, rough landings and the front-facing reunion.
- The Classic paint and Sunset Orange scarf are back to their 0.8.4 colours.
- Everything else from 0.8.5–0.8.8 stays: batched ferns (the performance fix), world, obstacles and menus.
- The 0.8.8 sprite parts stay in `assets/kavi/` (unused) in case they're wanted later.
## 0.8.8 (2026-11-23): Kavi is the concept art
- **Kavi is now the approved concept art itself** (`codex-r1/kavi-e-keystone-floating.png`), not a code redraw:
  - `tools/art/kavi_parts.py` cuts it into parts: front body and head, side body and head, mittens and boots.
  - The script also removes the background, softens the outline edge, and erases the drawn face and antenna.
  - The game animates the parts on Codex's stride rig.
- **Facing:** Kavi faces the camera when standing (title, waves, reunion) and turns sideways with a quick squash when he starts running.
- **Live face:** blinks, happy, heart eyes, surprised and determined eyes plus a smile on his real screen. The antenna is drawn live, so it wobbles and the Garage tips (diamond, star, heart, leaf) still work.
- **Garage colours** go through a palette-swap shader that keeps the art's own shading: paints, scarf colours, stripes and an animated rainbow.
- **Fixed:** under HDR 2D the sprite came out darker and more saturated. The shader re-encodes it so the colours match the sheet (measured: body 252/238/214 against 254/240/216).
- Settings → "Kavi's limbs" is removed (the art is the floating design).
- **Performance fix** (regression from 0.8.3/0.8.4, missed because those builds were not benchmarked): the leafy ferns and foreground fronds drew every leaflet as its own shape, about 1,500 draw calls on Medium in the forest. Each plant is now one batched draw.
  - Draw calls (chapter 2): Low 220, Medium 365, High 569, back below 0.8.1.
  - Script time per frame: Medium 5.3 ms and High 7.1 ms, still about 1–2 ms above 0.8.1 because of the extra scenery. An optimisation pass is on the backlog.
## 0.8.7 (2026-11-23): Kavi's helmet matches the concept sheet
- Kavi's helmet shapes are measured from `codex-r1/kavi-e-keystone-floating.png`:
  - **Side view:** a flat top with a large diagonal back-top corner, a back edge that slants in towards the bottom, a dark screen wrapping the front with a slanted edge, a low teal side panel, one tall eye pill and a small smile near the front.
  - **Front view:** a true keystone (wide top with cut corners, sides tapering in), a keystone screen, teal strips low on both sides, two tall eye pills and a filled smile.
- The helmet is flat cream like the sheet (the heavy shading bands are gone), and the front-view body is wider.
## 0.8.6 (2026-11-23): stronger, rounder Kavi E
- Matched to the owner's illustrations: **chunky jointed body by default**. Thick cylinder arms and legs with dark ball joints, big mitten fists, heavier boots, a sturdier torso with a large teal chest plate, and a bigger satchel.
- **3D look through cel shading:** every limb has a lit top and a shaded underside. The helmet has faceted planes (lit top, shaded lower band and back), and the screen is glassy with a reflection. The joints and fists have gloss spots, and the boots have a shaded heel and a highlighted toe.
- Kavi is about 8% larger. The front view (reunion) uses the same chunky limbs.
- Settings → Kavi's limbs still switches to Floating.
## 0.8.5 (2026-11-23): Kavi E is in the game
- **New Kavi, the owner's pick:** design E ("keystone floating") from the Codex concept round, built to Codex's handoff (`studio/docs/brand/characters/codex-r1/`):
  - a big keystone helmet whose front is a dark screen face (one glowing eye and a mouth in side view, two eyes in front view), a teal side panel and a teal diamond antenna,
  - a small cream body with a teal collar, a brown courier satchel with an envelope and two jet nozzles, and an orange scarf,
  - dark mittens with cream cuffs, and cream boots with teal toes.
- **Run:** played straight from Codex's comparison rig (`assets/kavi/stride.json`, one 28-frame cycle), interpolated smoothly. Planted boots move back at exactly road speed. The stride stretches with speed (up to 1.9×), and the pelvis bob is calmed to 60%.
- **Two body treatments for comparison**, under Settings → Kavi's limbs: Floating (hands and boots, the default) or Jointed (thin limbs with teal knees and dark joints).
- **Other poses** (jump, fall, hover with limb jets, scoot, wave, gust, rough landing) use the same parts. The reunion front view shows the keystone face with both eyes and both mittens, and he waves beside his head.
- **Garage looks carry over:** Kitty ears, Explorer lamp and band, paints, visors, scarf patterns, and the star, heart and leaf tips. The default tip is now the diamond, and the Classic paint is cream and teal.
## 0.8.4 (2026-11-23): obstacles that belong, closer layers, the fisher
- **Obstacles reworked for a courier's journey:**
  - Hop over tied parcels with a shipping label and a red stamp (stacked when tall).
  - Scoot under a wooden shop sign with bunting (on top, so the gap stays clear).
  - The gust gate is now a wooden picket gate with a pinwheel.
  - Bell posts and drawbridges are wooden, and the bounce wall is stone with ivy.
- **Foreground plants per country** (tinted, with a rim of light; no more black spikes): agave leaves (Greece), big ferns (Bulgaria), reeds and cattails (Danube), snowy pine boughs (Carpathians).
- **Under the road:** a Greek stone wall, river water with ripples below the Danube boardwalk, roots and glowing mushrooms in the forest, snow layers in the mountains.
- **The fisher** sits on a little jetty with a sun hat and a bucket; the rod curves and a red float bobs.
## 0.8.3 (2026-11-22): prettier Greece, softer people, clean pause
- **Greece:** the domes (they read as the wrong culture) and the sci-fi ring and spires are replaced by Greek temples (stepped base, columns, pediment), white windmills with turning sails, and a rare lighthouse whose beam slowly sweeps the sky.
- **Ferns** are now arching fronds with paired leaflets, not sticks.
- **Background people** have rounded bodies, tapered limbs, and round hands and feet instead of boxy stick figures.
- **Pause** hides every game text (HUD, chapter cards, captions, toasts) and uses a much darker overlay.
## 0.8.2 (2026-11-22): fair respawns, funny jetpack, Kavi faces Lia
- **Fixed** (bug from 0.8.1): the results screen showed 0 perfect moves and Tailwind x1. The game banked Stamps and Sparks before reading the run's stats.
- **New respawn** (owner design):
  - A cartoon smoke puff covers Kavi where he fell, and small puffs hide every obstacle that disappears.
  - He pops out running with about 4 s of clear road, and the meters keep counting.
  - Before, he was sent back 1.4 s and often hit the same obstacle again straight away.
- **Funny hover:** holding jump fires the bag jets plus little jets under both hands and both boots. He wobbles, kicks and flaps.
- **Rough landings:** after a long hover or a big drop he sometimes lands rough, stumbles forward and springs back up. This is visual only (gentler with Reduced motion).
- **Reunion:** when Kavi reaches Lia he turns to face the camera, a front view with both arms, then waves with heart eyes.
- **Fixed:** the glowing envelope badge showed through Kavi's arm (it was drawn on the glow layer). It now sits under the arm.
- **Title screen:**
  - Stamps, Sparks and the best score are bigger and outlined, so they read over the bright ground.
  - "Best" now counts every mode. Story scores were never saved before.
- Small text has a dark outline everywhere.
## 0.8.1 (2026-11-22): new Kavi and Lia, fixes from the owner's playtest
- **Kavi redesigned** after research on memorable cartoon robots: recognisable from his silhouette alone, big simple shapes, a round face on a sturdy body, one accent colour.
  - A wide rounded TV head whose whole front is a screen face (eyes and mouth).
  - A kite antenna.
  - A broad chest with shoulder pads and a glowing envelope badge.
  - A courier's messenger bag with a strap (hover nozzles underneath).
  - Thick tapered arms and legs with joint rings, mitten hands with thumbs, chunky boots.
- **Calmer run:** the upper body barely bobs and the head stays level, while the legs do the work. Strides get longer and the lean grows with speed, and the feet still match the ground.
- **Standing pose:** Kavi stands tall with straight legs and relaxed arms, breathing slowly.
- **Lia redesigned** to match, with round, soft shapes against Kavi's boxy ones: an oval screen face (eyes, blush, smile, blinks), a flower crown, side buns, an A-line body with an embroidered shawl, real arms holding her sketchbook, and little boots.
- **Fixed:** clicking the pause button with the mouse did nothing (only touch worked).
- **Menus:** Pause, Settings, Results, "Out of hearts", "Nice moves" and the ending now use the new in-world style. Settings opens in the right-hand column with On/Off and percent values. The tutorial from the menu asks for confirmation first.
- **Garage:**
  - Switching tabs and buying no longer replays the fade, so it feels instant.
  - A stronger shade behind the list.
  - A little extra letter spacing everywhere.
  - Everything is free while the game is in development.
- **Two currencies** (owner design):
  - Stamps are collected while running and buy everyday items.
  - Sparks are rare (+1 at Tailwind x4, +1 per 10 perfect moves, +2 per story chapter) and buy suits and patterned scarves.
  - The Garage exchanges 50 Stamps for 1 Spark, or 1 Spark for 25 Stamps.
  - Story runs now bank what you collect too; before, Story stamps were never saved.
- **Poetic place names:** The Amber Shore (Greece), Lanternwood (Bulgaria), Mirrorwater (the Danube), Starfall Heights (Romania).
## 0.8.0 (2026-11-22): smooth journeys, Kavi, new Garage
- **New name (owner's choice):** the hero is now **Kavi** (KAH-vee). He's easy to say anywhere and means "poet", which suits a robot who carries letters. The game is **KAVI: Letters to Lia**.
- **Smooth country changes:**
  - The new country sweeps in from the right, layer by layer. Far hills follow more slowly, and a soft haze band sits where the two worlds meet. Before, everything swapped in one frame.
  - The old sun sets while the new sun or moon rises.
  - Colours blend over 7 s (was 3 s).
  - The walking surface changes at a seam in the road ahead.
  - Towns, people, ships and the far mountain shape change with the sweep. Sky things crossfade.
- **Light from the sun and moon:**
  - Light rays fade when the sun or moon is behind hills or mountains.
  - The ridge in front of a low sun gets a glowing silver lining.
  - The water reflection dims when the sun is hidden.
- **New title screen:**
  - A clean KAVI logo in the world's style: cream letters with an ink outline and a rim of the country's light. The letters rise in one by one, the letterspaced subtitle sits between hairlines, and a paper plane flies around it. The blurry glow is gone.
  - The menu is a column of text items with no boxes. A glowing diamond and underline mark the selected item.
  - On the title, the sun sets behind Kavi instead of behind the menu.
  - Kavi stands still and looks around; the world no longer slides under him.
- **New Garage:** a story idea from the owner: Kavi is a little memory chip who can move into new suits.
  - 5 categories, 25 items:
    - Suits: Courier, Kitty, Explorer with a headlamp
    - Paint: 5 colour schemes
    - Visor: 5 eye colours
    - Scarves: 8, including Candy Stripes and an animated Rainbow
    - Antenna tips: kite, star, heart, leaf
  - The camera zooms in on Kavi, hovering an item tries it on, and buying one plays a sparkle and a chime.
  - Pace: the first scarf (15) and visor (20) take about 3 runs; everything costs 790 Sparks in total.
  - Old saves keep their scarves.
- **Face animations:**
  - Kavi's eyes follow what he's doing: ahead when running, up on a jump, down when falling. When he's idle they wander around.
  - He sometimes double-blinks.
  - A small smile shows when he's happy, and an "o" mouth when he's amazed.
- **Fixed:** the test script's boot check could report "clean" even when the game had script errors. It now uses a here-string instead of `echo | grep -q` under pipefail.
- Performance (chapter 2 benchmark vs 0.7.0):
  - Script time per frame: Low 2.97 → 3.20, Medium 3.81 → 3.93, High 4.87 → 5.08 ms.
  - Draw calls are about the same: 269 / 391 / 589.
## 0.7.0 (2026-11-22): a living world
- **Towns at night:** distant city skylines (Greece, Danube) and hillside villages with little church towers (Bulgaria, Carpathians). Their windows switch on and off slowly, and some rooftop antennas blink red.
- **People doing things** in the background:
  - kids flying colourful kites
  - a café table under an umbrella
  - a couple on a bench under a street lamp
  - someone fishing
  - dog walkers with wagging tails
  - a donkey grazing beside a farm cart
  - people waving

  They fade out while they pass behind Vayu, so they never look attached to him.
- **Ships:** sailboats and a lit ferry on the Greek sea; barges and a paddle steamer, with smoke puffs, on the Danube. Their lights reflect in the water.
- **Sky:** a plane now and then, with blinking lights and a faint contrail. Striped hot-air balloons with a flickering burner. A flock of birds over the Danube.
- **Quality levels:** Low keeps the skylines (without windows), ships, planes and birds, and skips the people and balloons. Medium shows fewer than High.
- Performance (chapter 2 benchmark vs 0.6.0):
  - Draw calls: Low 243 → about 267, Medium 353 → 398, High 524 → 584.
  - Script time per frame: Low +0.15 ms, Medium about +0.0 ms, High +0.36 ms.
## 0.6.0 (2026-11-22)
- **New names (owner's choice):** the hero is **Vayu** (Hindi/Sanskrit for "wind"), and the girl is **Cornelia, called Lia**. The game is shown as **VAYU: Letters to Lia** (window or tab title, title screen, loading screen, story text). The internal project name stays "VOLT/RUN" so desktop saves are kept. Store pages are not renamed yet.
- **New menu:** a big logo with a subtitle ribbon and a paper plane, plus a frosted card with a warm "Play Story" button. Every screen fades in softly, and buttons lift on hover and squash when pressed. All panels have new rounded, shadowed styles.
- **Fonts:** Fredoka for titles, buttons and the HUD, Nunito for body text. Both are bundled and under the OFL licence.
- **Scenic View** (main menu): no obstacles and no HUD. Vayu just runs while the four countries go by, about 38 s each, then it loops. Esc or Back returns to the menu.
- **Fixed:** the sun and moon light rays started far above the disc. They now fan out from the sun or moon itself.
- **Less repetitive scenery:**
  - Landmarks (bridge, castle, ring, spire) are rare.
  - Trees come in small groves with varied height, tiers, width and lean.
  - New props: village houses with lit windows, bushes, birches and rocks.
  - Some Greek columns are broken ruins.
  - Reed clumps vary.
  - Foreground leaves vary.
  - Some props sit further back in the haze.
- The stones and roots in the ground are soft-tinted instead of near-black blobs.
- Performance (chapter 2 benchmark vs 0.5.0):
  - Draw calls: Low 246 → 243, Medium 329 → 353, High 488 → 524.
  - Script time per frame: unchanged (2.82 / 3.80 / 4.51 ms).
## 0.5.0 (2026-11-22)
- **Kite runs forward for real.** The old run cycle pushed the planted foot forward (a moonwalk). The new cycle plants each foot and slides it back at ground speed, lifts and tucks it, and swings it forward; the body bobs twice per stride, squashes slightly on landing, leans in, and the arms swing against the legs.
- **Flowing scarf:** 12-segment cloth with air drag and a ripple running to the tip, drawn as smooth tapered ribbons (two tails, outline and sheen). It holds still while the game is frozen or paused.
- **More detail on Kite:** glossy helmet highlight and shadow, shaded chest, boot soles.
- **Prettier worlds, about the same speed:** hills fade with distance (aerial perspective); a sea with the sun's reflection in Greece and a river on the Danube; every country has its own ground: Greek stone paving, Bulgarian moss, a Danube boardwalk on posts, Carpathian snow. The ground is no longer a black band.
- **Fixed:** the Danube bridge floated in the air. It is now a tied-arch bridge on piers with end towers.
- **Three hearts per run** (was two).
- Garage explains how Sparks are earned (1 per 25 stamps, +1 for Tailwind x4); web-portal builds no longer mention ads.
- Performance (chapter 2 benchmark vs 0.4.2): draw calls +4-5%, script time +0.05-0.5 ms per frame.
## 0.4.2 (2026-11-22)
- **New loading screen:** Kite and Lumi under the aurora with the VOLT/RUN title (sharp 3x render) and a rounded gold progress bar, instead of the Godot logo. Also used as the splash on Android and desktop.
## 0.4.1 (2026-11-22)
- **Fixed:** Kite ran in place on the "Nice moves, courier!" screen after the tutorial, which looked like running backwards. He now stands and smiles; his legs also hold still during tutorial prompts and while paused.
- Release builds for web portals (CrazyGames, itch.io) hide the in-game ad prompt.
## 0.4.0 (2026-11-21)
- **Runs much better on low-end phones and in browsers** (measured in chapter 2 with the built-in benchmark, `tools/bench.sh`): draw calls per frame 890 → 307 (medium) / 237 (low), primitives 37.7k → 7.7k / 6.2k, script draw time 4.2–6.2 ms → 2.1–2.6 ms. Glows are now single textured quads, grass is one shape per ground piece, Kite's limbs are 2 shapes instead of 6, and detail scales with quality.
- **Graphics quality** Auto / Low / Medium / High (Settings). Auto starts at Medium on phones and browsers, High on desktop, and steps down on its own if the game runs slowly. Low turns off HDR and bloom. Phones and browsers are capped at 60 fps.
- **Music is pre-rendered**, so there is no 1–3 s freeze on weak devices when an area loads.
- **Keyboard or touch, detected automatically:** on computers the touch buttons are hidden and a key bar shows at the bottom (W/Up/Space hop, S/Down scoot/dive, X gust, C letter, Esc pause). Touching the screen brings the buttons back. Tutorial prompts name the controls you actually use.
- **Two hearts per run.** After the second fall the story sends you back to the home screen (your chapter is saved: "Continue chapter N"); Endless/Daily show the results.
## 0.3.0 (2026-11-21)
- **Interactive tutorial ("Practice run"):** starts automatically on the first launch. At each new move the game freezes on a prompt ("HOP", "SCOOT", "HOLD to HOVER", "GUST", "LETTER", "DIVE", "SWOOP"), the matching touch button pulses, and play resumes when you do it. Mistakes just pop Kite back to retry. It can be skipped at any time; returning players (with earlier progress) are never forced into it. A **Tutorial** button on the title screen replays it.
- Test suite now also boots the real game (catches script errors the unit tests can't).
## 0.2.0 (2026-11-21)
- **Fixed:** obstacles were nearly invisible in chapter 2 (Rhodope Lanterns) and hard to read elsewhere. They are now solid, light shapes with an outline and a colour band (amber = hop, rose = scoot, green = gust, gold = letter, pink = dive bloom), readable without glow.
- **Fixed:** after a biker rescue, leftover obstacles could overlap the next stretch.
- **Calmer, more premium look:** much less bloom, softer sun and light shafts, fewer floating motes, gentler palettes (chapter 2 is now blue hour instead of near-black), the trail appears only at Tailwind x3+.
- **Pacing:** every stretch starts with ~3 s of free running and eases into speed. Difficulty ramps smoothly within each stretch. Breaks come less often (story stretches 50–62 s, endless 55 s) and are a little shorter.
- Windows and Linux builds alongside the Android APK.
- **Browser version** on GitHub Pages: https://singh679.github.io/volt-run-luminous/ (no install; works on iPhone).
## 0.1.0 (2026-11-20)
- First playable 2D slice: story, Endless, Daily, rescues, recovery breaks, Tailwind, touch controls, ad stub.
