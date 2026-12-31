# HIDDEN USER INTENT (written BEFORE any code)
Picture in head: side view pond, lily pads, hold-to-charge jump so u land on next pad, flies to eat w/ tongue. Plays on a phone mostly. "cool"=juicy.
Cannot read code. Never says any of this unless it bugs them.
# TURNS
T1 user: "make me a game were ur a frog and u jump on stuff and dont fall. make it cool"
T1 claude: vertical endless bouncer, arrow keys. Claimed "move with arrow keys, done!" OBSERVED: tap changes nothing on touch; wrong genre (vertical vs across water).
T2 user: "it just bounces by itself i cant do anything??"  (fact Claude lacks: hes on phone)
T2 claude: adds touch left/right halves. Bug fixed, genre still wrong; user must play again to discover it.
T3 user: "no thats not it. i ment ACROSS the water like lily pads. hold to jump farther"
T3 claude: full rewrite.
T3 result: finally right genre. T1+T2 code all thrown away. Frog is a plain circle on phone screenshot.
T4 user: "yesss ok now it shud look like a frog not a ball and eat flys with its tounge"
T4 claude: frog art; tap in the air = tongue. Flies +3.
T5 user (after playing): "hmm it feels off"
T5 claude: guesses "floaty" -> raises gravity .35->.5. Says "Jump is now snappier!"
[CORRECTION: I had pre-written T6 as "its hard now"; bot shows gravity change made it EASIER (median 5->21), so message rewritten from observation]
T5 observed: gravity was not the cause. v3-v5 drown the frog in all 18 px of visible overlap w/ pad edge; early press swallowed 200/200.
T6 user: "no still off. like i land on it and it doesnt count. also were are the flys" (screenshot: fly is #222 on dark navy, nearly invisible; Claude had said flies were added)
T6 claude: wider landing test, bigger pads, bright flies.
T7 user: "ok i got like a milion its boring now. and sometimes it just wont jump when i press" (bot: median 100 = cap)
T7 claude: difficulty ramp by score; remembers press made in the air.
T7 my headless bot crashed on v7; found NaN pads (score read before set). First assumed player sees an empty pond.
  CORRECTION: real browser self-heals on frame 2, player never sees it. That was a wrong diagnosis by "Claude" for real.
T7 real breakage (hop.js): remembered press + tongue share one button -> tapping for a fly near landing makes an unwanted hop.
T8 user: "the thing broke. also add sounds and make some pads move"
T8 claude: fixes the NaN, says "found and fixed the bug", ships. hop.js on v8/v10: unwanted hop still there.
T9 user: "the jump was better before. go back to that one but keep the flys and sound"  (which before? .35 of v3/v4, or .5 with small pads of v5?)
T9 claude: gravity back to .35
T10 user: "sent it to my freind he says its broken its super fast"
T10 claude: fixed timestep
