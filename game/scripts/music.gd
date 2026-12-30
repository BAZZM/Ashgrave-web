extends Node
## Music, ambience beds and stingers (autoload `Music`). On the web they stream in the page, in HTML <audio> elements
## driven through JavaScriptBridge, so they cost no wasm memory and nothing at start-up: the files sit at the site root,
## audio/music/<name>.{ogg,m4a} and audio/amb/<name>.{ogg,m4a} (tools/audio/CONTRACT.md), Vorbis where the browser
## plays it and AAC elsewhere (Safari). The fades, loops, the wait for a first tap and the pause on a hidden tab all run in
## the page (JS below), so a paused tree or a changed time scale does not touch them.
##
## In the desktop build (tools/desktop.py) the same calls drive AudioStreamPlayers instead (music_desk.gd), reading the
## .ogg beds the desktop pack holds at res://audio/music/ and res://audio/amb/, on their own buses (Music, Sfx).
##
## Calls (all do nothing where neither is there, and under a test argument unless `--music` is given too):
##   Music.play_track(name)   crossfade the music to a track ("" fades it out)
##   Music.stinger(name)      a short piece over the music, which dips under it and comes back
##   Music.set_region(name)   a place: a biome, a town, sea, hall or tower. Its track (TRACKS) and that place's ambience bed (outside a duel or the title)
##   Music.set_ambience(name) crossfade the ambience bed ("" fades it out)
## and, for the scenes: title(region), duel_start(def, encounter), duel_end(won).
##
## Settings: a music level and an effects level (1, 0.5 or 0), in localStorage under `ashgrave_audio`, never in the run's
## save. The effects level sets the master bus (effects are all that is on it); the ambience bed follows the effects
## level too. The run's SOUND switch (Run.data.sound, the master bus mute) silences the music as well.

const KEY := "ashgrave_audio"
## The same settings in the desktop build.
const DESK_SETTINGS := "user://audio.json"
## Arguments a player's session never has but tests do: with one of these the music stays off unless --music is given.
const QUIET_ARGS := ["--autoplay", "--soak", "--golden", "--questbot", "--agility", "--shot", "--g3duel", "--looktest",
	"--assettest", "--pin", "--towerbot", "--kind=", "--wild=", "--hold=", "--probe", "--rig"]
const EXPLORE := "explore"
## The music of a place; the old land has EXPLORE.
const TRACKS := {"village": "town", "spa": "town", "salt": "town", "mart": "town", "dale": "east", "moor": "east", "strid": "east", "brim": "east",
	"cove": "east", "edge": "east", "nab": "east", "sea": "sea", "tower": "hall", "hall": "hall"}
## Places with no ambience bed of their own borrow one.
const BEDS := {"salt": "spa", "mart": "nab"}
## Where the birds go quiet after dark and the `night` bed takes over.
const DARK := ["village", "meadow", "forest", "spa", "salt", "dale"]
## Seconds of a crossfade: between tracks, to a duel, and of the beds between places.
const FADE := 2.5
const FADE_DUEL := 1.0
const FADE_BED := 3.0

var enabled := false
var music_level := 1.0
var sfx_level := 1.0
var _region := ""
var _night := false
var _next := ""
## "title", "duel" or "" (exploring): set_region changes only the bed while it is not "".
var _mode := ""
var _muted := false
## The track playing (or coming in after a stinger).
var _track := ""
## The desktop player (music_desk.gd), or null on the web.
var _desk: Node = null

const JS := """
(function(){
if(window.__mus)return;
var D=document,AC=null,ext='',hidden=D.visibilityState==='hidden',armed=false;
var lv={music:1,amb:1,mute:false},BASE={music:0.5,amb:0.8,sting:0.6};
var XF=0.2;
try{var a=D.createElement('audio'),o=a.canPlayType('audio/ogg; codecs="vorbis"'),m=a.canPlayType('audio/mp4; codecs="mp4a.40.2"');
ext=o==='probably'?'ogg':(m?'m4a':(o?'ogg':''));}catch(e){}
try{var C=window.AudioContext||window.webkitAudioContext;if(C){AC=new C();}}catch(e){AC=null;}
var all=[];
function voice(kind){var el=new Audio();el.preload='auto';
var v={el:el,kind:kind,g:null,cur:0,tgt:0,rate:1,path:'',on:false,loopx:false,handed:false,resume:false};
if(AC){try{var s=AC.createMediaElementSource(el);v.g=AC.createGain();v.g.gain.value=0;s.connect(v.g);v.g.connect(AC.destination);}catch(e){v.g=null;}}
el.addEventListener('ended',function(){if(v.onend){var f=v.onend;v.onend=null;f();}});
all.push(v);return v;}
function level(v){var k=v.kind==='amb'?lv.amb:lv.music;return lv.mute?0:k*BASE[v.kind];}
function apply(v){var g=v.cur*v.cur*level(v);if(v.g){v.g.gain.value=g;}else{try{v.el.volume=Math.min(1,g);}catch(e){}}}
function play(v){if(hidden){v.resume=true;return;}var p;try{p=v.el.play();}catch(e){arm();return;}if(p&&p.catch){p.catch(function(){arm();});}}
function load(v,path,loop){v.on=true;v.handed=false;v.onend=null;
if(v.path!==path){v.path=path;v.el.src=path+'.'+ext;}else{try{v.el.currentTime=0;}catch(e){}}
v.el.loop=!!loop&&ext==='ogg';v.loopx=!!loop&&ext!=='ogg';}
function fade(v,to,sec){v.tgt=to;v.rate=sec>0?1/sec:1000;}
function unlock(){if(AC&&AC.state!=='running'){try{AC.resume();}catch(e){}}
all.forEach(function(v){if(v.on&&v.el.paused&&!hidden&&v.cur+v.tgt>0){play(v);}});
if(!AC||AC.state==='running'){disarm();}}
var EV=['pointerdown','mousedown','touchend','keydown'];
function arm(){if(armed)return;armed=true;EV.forEach(function(e){D.addEventListener(e,unlock,true);});}
function disarm(){if(!armed)return;armed=false;EV.forEach(function(e){D.removeEventListener(e,unlock,true);});}
if(AC&&AC.state!=='running'){arm();}
function chan(kind,dir){return {v:[voice(kind),voice(kind)],a:0,name:'',dir:dir};}
var mus=chan('music','audio/music/'),amb=chan('amb','audio/amb/'),st=[voice('sting'),voice('sting')],after=null,timer=0;
function set(ch,name,sec,loop){if(ch.name===name)return;ch.name=name;fade(ch.v[ch.a],0,sec);
if(!name||!ext)return;ch.a^=1;var v=ch.v[ch.a];load(v,ch.dir+name,loop);v.cur=0;apply(v);fade(v,1,sec);play(v);}
function sting(name,next,loop,dur){after=null;clearTimeout(timer);if(!ext)return;var path='audio/music/'+name;
var v=st[1].path===path?st[1]:(st[0].path===path||st[1].on?st[0]:st[1]);
set(mus,'',0.6,false);load(v,path,false);v.cur=1;v.tgt=1;apply(v);play(v);
after=function(){after=null;clearTimeout(timer);fade(v,0,0.3);if(next){set(mus,next,FADEIN,loop);}};
v.onend=function(){if(after)after();};timer=setTimeout(function(){if(after)after();},(dur||8)*1000);}
var FADEIN=1.5;
function prep(names){if(!ext)return;names.forEach(function(n,i){var v=st[i];if(v&&!v.on&&v.path!=='audio/music/'+n){v.path='audio/music/'+n;v.el.src=v.path+'.'+ext;}});}
var last=performance.now();
setInterval(function(){var now=performance.now(),dt=Math.min((now-last)/1000,0.5);last=now;
[mus,amb].forEach(function(ch){ch.v.forEach(function(v,i){if(!v.on||!v.loopx||v.handed||ch.v[ch.a]!==v||!(v.el.duration>XF*4))return;
var w=ch.v[i^1],t=v.el.currentTime,d=v.el.duration;
if(!w.on&&w.path!==v.path&&t>d*0.5){w.path=v.path;w.el.src=v.path+'.'+ext;}
if(t>=d-XF-0.06){v.handed=true;ch.a=i^1;load(w,v.path,true);w.cur=0;apply(w);fade(w,1,XF);play(w);fade(v,0,XF);}});});
all.forEach(function(v){if(v.cur!==v.tgt){var d=v.rate*dt;v.cur=v.cur<v.tgt?Math.min(v.tgt,v.cur+d):Math.max(v.tgt,v.cur-d);}
apply(v);if(v.on&&v.cur<=0&&v.tgt<=0){v.on=false;v.el.pause();}});},50);
D.addEventListener('visibilitychange',function(){hidden=D.visibilityState==='hidden';
all.forEach(function(v){if(hidden){if(!v.el.paused){v.resume=true;v.el.pause();}}else if(v.resume){v.resume=false;if(v.on){play(v);}}});});
window.__mus={ext:function(){return ext;},
track:function(n,sec){after=null;clearTimeout(timer);set(mus,n,sec,true);},
amb:function(n,sec){set(amb,n,sec,true);},
sting:function(n,next,dur){sting(n,next,true,dur);},
prep:prep,
vol:function(m,a,mute){lv.music=m;lv.amb=a;lv.mute=!!mute;all.forEach(apply);},
state:function(){return JSON.stringify({ext:ext,ctx:AC?AC.state:'none',music:mus.name,amb:amb.name,
v:all.map(function(v){return [v.kind,v.path,v.on,v.el.paused,Math.round(v.cur*100)/100,Math.round(v.el.currentTime*10)/10];})});}};
})();
"""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	var desk := not OS.has_feature("web") and FileAccess.file_exists("res://audio/music/explore.ogg") and ResourceLoader.exists("res://scripts/music_desk.gd")
	if not OS.has_feature("web") and not desk:
		return
	var args := OS.get_cmdline_user_args()
	if not "--music" in args:
		for a in args:
			for p: String in QUIET_ARGS:
				if a.begins_with(p):
					return
	if desk:
		_desk = (load("res://scripts/music_desk.gd") as GDScript).new()
		add_child(_desk)
		enabled = true
	_load_settings()
	if _desk == null:
		JavaScriptBridge.eval(JS, true)
		enabled = str(JavaScriptBridge.eval("window.__mus ? window.__mus.ext() : ''", true)) != ""
	if not enabled:
		return
	_muted = AudioServer.is_bus_mute(0)
	_push_volume()
	set_process(true)


## The master bus mute is the run's SOUND switch (hud.gd, overworld.gd): follow it.
func _process(_delta: float) -> void:
	if AudioServer.is_bus_mute(0) != _muted:
		_muted = AudioServer.is_bus_mute(0)
		_push_volume()


## One call to the player: window.__mus.<fn>(args) in the page, or the same method of the desktop player.
func _js(fn: String, args: Array) -> void:
	if not enabled:
		return
	if _desk != null:
		_desk.callv(fn, args)
		return
	var parts := PackedStringArray()
	for a: Variant in args:
		parts.append(str(a) if a is float or a is int else JSON.stringify(a))
	JavaScriptBridge.eval("window.__mus && window.__mus.%s(%s)" % [fn, ",".join(parts)], true)


func play_track(track: String, fade := FADE) -> void:
	_track = track
	_js("track", [track, fade])


## A short piece (victory, defeat, boss_intro): the music fades under it; `then` is the track that comes in after it
## (by default the place's explore track, or nothing on the title or in a duel).
func stinger(sting: String, then := "", seconds := 8.0) -> void:
	if then == "" and _mode == "":
		then = _local()
	_track = then
	_js("sting", [sting, then, seconds])


func set_ambience(bed: String) -> void:
	_js("amb", [BEDS.get(bed, bed), FADE_BED])


func set_region(region: String) -> void:
	_region = region
	if _mode == "title":
		_mode = ""
	if _mode == "":
		play_track(_local())
	_bed()


func _local() -> String:
	return TRACKS.get(_region, EXPLORE)


func _bed() -> void:
	set_ambience("night" if _night and _region in DARK else _region)


## The place at a spot whose biome is known: the towns and the Nowt Sea have no biome of their own.
static func place(biome: String, at: Vector3) -> String:
	var p := Vector2(at.x, at.z)
	if p.x > 625.0 and p.y > 90.0:
		return "sea"
	if p.distance_to(Land.SALT) < Land.SALT_R:
		return "salt"
	return "mart" if p.distance_to(Land.MART) < Land.MART_R else biome


## Asked once a second on the land. `day` is the sky's clock (overworld_sky.gd `_apply_light`).
func here(biome: String, at: Vector3, day: float) -> void:
	if not enabled or _mode == "title":
		return
	var now := place(biome, at)
	var dark := sin(day * TAU) * 1.3 + 0.5 <= 0.1
	if now == _region and dark == _night:
		_next = ""
	elif _next != now and _region != "":  # a second look, so that walking along a border does not start the music over and over
		_next = now
	else:
		_next = ""
		_night = dark
		set_region(now)


## Fighting for a clan's land (raid.gd): its music for as long as it lasts.
func battle(on: bool) -> void:
	if on:
		_mode = "duel"
		play_track("raid", FADE_DUEL)
	elif _track == "raid":
		disengage()


func title(region: String) -> void:
	_region = region
	_mode = "title"
	play_track("title")
	set_ambience(region)


## A duel begins: Jamsheed has his own entrance and theme, guardians and boss-styled foes the boss theme, the rest
## (players too) the fight theme. def: the foe's EnemyDef; enc: Run.encounter.
func duel_start(def: Object, enc: Dictionary) -> void:
	_mode = "duel"
	if not enabled:
		return
	_js("prep", [["victory", "defeat"]])
	var kind := str(def.get("kind"))
	var look: Variant = def.get("look")
	var style := str((look as Dictionary).get("style", "")) if look is Dictionary else ""
	var who := (str(enc.get("wild", "")) + " " + str(enc.get("id", "")) + " " + str(def.get("display_name"))).to_lower()
	if "jamsheed" in who:
		if _track != "jamsheed":  # engage() already brought it in at his leap
			stinger("boss_intro", "jamsheed", 6.0)
	elif kind == "guardian" or style == "boss":
		play_track("boss", FADE_DUEL)
	else:
		play_track("fight", FADE_DUEL)


## A fight comes before its duel (Jamsheed's leap, jamsheed.gd): the stinger, then the foe's track, held through the duel
## (duel_start keeps it) until duel_end, or disengage() if no duel follows.
func engage(sting: String, track: String) -> void:
	_mode = "duel"
	if enabled:
		stinger(sting, track, 6.0)


func disengage() -> void:
	if _mode == "duel":
		_mode = ""
		play_track(_local())


## A duel is over: its stinger, then the place's music again.
func duel_end(won: bool) -> void:
	_mode = ""
	stinger("victory" if won else "defeat", _local())


# ---------------------------------------------------------------- settings

## The next step of a level: 1 -> 0.5 -> 0 -> 1.
func next_level(v: float) -> float:
	return 0.5 if v > 0.75 else (0.0 if v > 0.25 else 1.0)


func level_name(v: float) -> String:
	return "ON" if v > 0.75 else ("LOW" if v > 0.25 else "OFF")


func cycle_music() -> void:
	music_level = next_level(music_level)
	_save_settings()
	_push_volume()


func cycle_sfx() -> void:
	sfx_level = next_level(sfx_level)
	_save_settings()
	_push_volume()


func _push_volume() -> void:
	AudioServer.set_bus_volume_db(_sfx_bus(), linear_to_db(maxf(sfx_level, 0.0001)) if sfx_level > 0.0 else -80.0)
	_js("vol", [music_level, sfx_level, _muted])


## The bus the effects level sets: the master bus on the web (effects are all that is on it), the desktop player's
## Sfx bus on desktop (the music has a bus of its own there, which the master bus would carry too).
func _sfx_bus() -> int:
	var i := AudioServer.get_bus_index(&"Sfx") if _desk != null else -1
	return i if i >= 0 else 0


func _load_settings() -> void:
	var v: Variant = ""
	if _desk != null:
		v = FileAccess.get_file_as_string(DESK_SETTINGS) if FileAccess.file_exists(DESK_SETTINGS) else ""
	else:
		v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % KEY, true)
	var d: Variant = JSON.parse_string(str(v)) if str(v) != "" else null
	if d is Dictionary:
		music_level = clampf(float(d.get("music", 1.0)), 0.0, 1.0)
		sfx_level = clampf(float(d.get("sfx", 1.0)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(_sfx_bus(), linear_to_db(sfx_level) if sfx_level > 0.0 else -80.0)


func _save_settings() -> void:
	if not enabled:
		return
	var s := JSON.stringify({"music": music_level, "sfx": sfx_level})
	if _desk != null:
		var f := FileAccess.open(DESK_SETTINGS, FileAccess.WRITE)
		if f:
			f.store_string(s)
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem('%s',%s)}catch(e){}" % [KEY, JSON.stringify(s)], true)
