import sys, subprocess, os, tempfile
from pathlib import Path

root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
import desktop,build

exe=Path(sys.argv[1]).resolve(strict=True)
sys.argv.append('--update-url=')
files=dict(desktop.desktop_files())
entry='scripts/overworld.gd'
src=files[entry].decode()
src=src.replace('func _ready() -> void:', '''func _ready() -> void:
	Run.ensure_loaded()
	Run.no_save = true
	Run.title_seen = true
	Run.data.gold = 50
	call_deferred("_night_test")''')
src+="""
func _night_test() -> void:
	await get_tree().create_timer(2.0).timeout
	var gate = lantern
	gate.enter()
	await get_tree().create_timer(0.5).timeout
	var h = gate.house
	h._click("bell")
	await get_tree().process_frame
	var totals := [0,0,0]
	for n in 100:
		h.bell.rng.seed=n+1
		h.bell.restart()
		for j in 6:
			if h.bell.stage == 2 and not h.bell.banner and j<5 and n%2:
				h.bell.choose(3)
			h.bell.choose(j%3)
			h.bell.choose((j+1)%3)
			if h.bell.ended(): break
			h.bell.choose(4)
		if not h.bell.ended(): return
		totals[0 if h.bell.stage<3 else (2 if h.bell.banner else 1)] += 1
	h.bell.choose(5)
	await get_tree().process_frame
	if h.mode!="lobby" or Run.data.gold!=50 or totals.has(0): return
	print("NIGHT six bells ",totals," wallet ",Run.data.gold)
	# Red and zero, through the real button: the stake leaves the purse at SPIN and is settled once.
	var fair = load("res://scripts/lantern_fair.gd")
	var book = load("res://scripts/lantern_book.gd")
	for n in [1,0]:
		h._click("wheel")
		h.table._press(Vector2(260,320))
		if h.table.balance!=Run.data.gold-1: return
		Engine.set_meta("night_pocket",n)
		h.table._action(3)
		var target := 51 if n==1 else 50
		if int(Run.data.gold)!=target: return
		h.room.spin_time=0
		h.spin_until=1
		h._process(0)
		h._process(0)
		if h.table.balance!=target or int(Run.data.gold)!=target: return
		h.back()
		await get_tree().process_frame
	print("NIGHT red and zero, lock and settle once")
	# A walk-out in a friend's hand. The host is all in; the guest goes; the host is paid by the cards, once.
	h.online_round = true
	h.round_id = fair.word()
	h.secret = "%032x" % 7
	h.answer = "0".repeat(16)
	h._play("P")
	h._deal()
	while h.game.actor in [1,3]: h.game.act("fold")
	if h.game.actor==0: h.game.act("allin")
	while h.game.actor in [1,3]: h.game.act("fold")
	h._changed()
	if h.game.street!=4 and h.game.actor!=2: return
	h._lost()
	for k in 40:
		h.bot_at=0
		h._process(0)
	print("NIGHT host after walkout ",Run.data.gold," stacks ",h.game.stacks)
	if h.game.street!=4 or int(Run.data.gold)!=30+int(h.game.stacks[0]) or h.game.stacks.reduce(func(x,y): return x+y)!=80: return
	if not book.audit(): return
	h.back()
	await get_tree().process_frame
	h.back()
	await get_tree().create_timer(0.5).timeout
	if hud.visible and hud.screen=="": print("NIGHT passed")
	get_tree().quit()
"""
files[entry]=src.encode()
wheel=files['scripts/roulette.gd'].decode()
assert wheel.count('rng.randi_range(0,36)')==1
files['scripts/roulette.gd']=wheel.replace('rng.randi_range(0,36)','int(Engine.get_meta("night_pocket",rng.randi_range(0,36)))').encode()
with tempfile.TemporaryDirectory(prefix='nightfall-') as d:
 p=Path(d)/'probe.pck'
 p.write_bytes(build.pack_files(sorted(files.items())))
 log=Path(d)/'test.log'
 args=['--headless','--audio-driver','Dummy','--main-pack',str(p),'--log-file',str(log),'--fixed-fps','60','--quit-after','700','--','--offline','--figures=mod']
 proc=subprocess.run([str(exe),*args],cwd=d,env=dict(os.environ,APPDATA=d,LOCALAPPDATA=d,HOME=d,XDG_DATA_HOME=d),creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0),timeout=140)
 lines=log.read_text('utf8').splitlines()
 for row in lines:
    if 'NIGHT ' in row or 'ERROR:' in row: print(row)
 if proc.returncode or 'NIGHT passed' not in lines or any('ERROR:' in row for row in lines):
    sys.exit('Nightfall check failed, process exit %d'%proc.returncode)
