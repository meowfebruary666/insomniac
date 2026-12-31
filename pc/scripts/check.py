"""Uses the finished program on Windows like a person would, and takes pictures. check.py looks|options|hands|terminal|system|sound|speed"""
import ctypes, json, os, pathlib, subprocess, sys, time
from PIL import ImageGrab

here = pathlib.Path(__file__).parent.parent
exe, shots, home = here / "exe/insomniac.exe", here / "shots", here / "home"
shots.mkdir(exist_ok=True)
os.environ["INSOMNIAC_HOME"] = str(home)
# Songs have names in every alphabet.
sys.stdout.reconfigure(encoding="utf-8")


class Both:
    """What is printed is also kept next to the pictures."""
    def __init__(self, *outs): self.outs = outs
    def write(self, text): [out.write(text) for out in self.outs]
    def flush(self): [out.flush() for out in self.outs]


sys.stdout = Both(sys.stdout, open(shots / "log.txt", "w", encoding="utf-8"))
user = ctypes.windll.user32
user.SetProcessDPIAware()
wrong = []


def check(ok, what):
    print("ok   " if ok else "WRONG", what, flush=True)
    if not ok:
        wrong.append(what)


def do(*words):
    out = subprocess.run([exe, *words], capture_output=True, text=True, encoding="utf-8", timeout=40)
    return out.stdout.strip() + out.stderr.strip()


def shot(name):
    ImageGrab.grab((0, 0, 1500, 960)).save(shots / f"{name}.png")


def conf():
    time.sleep(0.9)
    return (home / "insomniac.conf").read_text(encoding="utf-8")


def spot():
    w, h, x, y = json.loads((home / "window.json").read_text())
    return x, y


def at(x, y):
    left, top = spot()
    user.SetCursorPos(int(left + x), int(top + y))
    time.sleep(0.08)


def click(x, y, kind="left", times=1):
    at(x, y)
    down, up = {"left": (2, 4), "right": (8, 16)}[kind]
    for _ in range(times):
        user.mouse_event(down, 0, 0, 0, 0)
        user.mouse_event(up, 0, 0, 0, 0)
    time.sleep(0.4)


def drag(x, y, to_x, to_y, hold=None):
    at(x, y)
    if hold:
        user.keybd_event(hold, 0, 0, 0)
    user.mouse_event(2, 0, 0, 0, 0)
    for n in range(1, 11):
        at(x + (to_x - x) * n / 10, y + (to_y - y) * n / 10)
    user.mouse_event(4, 0, 0, 0, 0)
    time.sleep(0.2)
    if hold:
        user.keybd_event(hold, 0, 2, 0)
    time.sleep(0.4)


def key(*codes):
    for code in codes:
        user.keybd_event(code, 0, 0, 0)
    for code in reversed(codes):
        user.keybd_event(code, 0, 2, 0)
    time.sleep(0.5)


def write(text):
    for letter in text:
        code = user.VkKeyScanW(ord(letter))
        shift = code & 0x100
        if shift: user.keybd_event(0x10, 0, 0, 0)
        user.keybd_event(code & 0xFF, 0, 0, 0)
        user.keybd_event(code & 0xFF, 0, 2, 0)
        if shift: user.keybd_event(0x10, 0, 2, 0)
        time.sleep(0.02)


home.mkdir(exist_ok=True)
(home / "window.json").write_text("[1400.0, 860.0, 40.0, 30.0]")
started = time.time()
app = subprocess.Popen([exe], stderr=open(shots / "errors.txt", "w"))
while time.time() - started < 40 and "state" not in (answer := do("status")):
    time.sleep(0.3)
print(f"answered after {time.time() - started:.1f} s: {answer}", flush=True)
time.sleep(2)
shot("first")
part = sys.argv[1]

if part == "looks":
    do("start"), do("play", "nujabes feather"), do("pause")
    time.sleep(4)
    shot("night")
    do("theme", "dusk")
    for desktop in ["pages", "endless", "tiles", "strip", "one", "bar", "taskbar"]:
        do("desktop", desktop)
        time.sleep(1.5)
        shot(f"desktop-{desktop}")
    do("desktop", "endless"), do("overview")
    time.sleep(1)
    shot("endless-out")
    do("desktop", "tiles"), do("drawer")
    time.sleep(1)
    shot("drawer")
    do("drawer"), do("overview")
    time.sleep(1)
    shot("overview")
    do("overview"), do("desktop", "pages")
    for theme in ["tide", "cherry", "moss", "paper", "terminal", "night"]:
        do("theme", theme), do("page", "2" if theme in ("tide", "paper") else "1")
        time.sleep(1.2)
        shot(f"theme-{theme}")
    do("theme", "dusk"), do("page", "1")
    for tab in ["add", "desktop", "theme", "background", "animations", "pages", "window", "mouse", "keys", "rules", "player", "app", "saved", "everything"]:
        do("tab", tab)
        time.sleep(1.4)
        shot(f"tab-{tab}")
    do("pick", "mini player")
    time.sleep(0.6)
    shot("tab-widget")
    do("customise")
    do("set", "window.solid = 0.4")
    time.sleep(1)
    shot("see-through-clear")
    do("set", "window.behind = blur")
    time.sleep(1)
    shot("see-through")
    do("theme", "paper"), do("set", "window.solid = 0.4")
    time.sleep(1.5)
    shot("see-through-paper")

if part == "options":
    do("start"), do("play", "kino gruppa krovi")
    time.sleep(8)
    print(do("status"), flush=True)
    do("--all")
    base = conf()
    sets = pathlib.Path(__file__).with_name("options.txt").read_text(encoding="utf-8").split("\n== ")
    for text in sets[1:]:
        name, _, lines = text.partition("\n")
        (home / "base.conf").write_text(base, encoding="utf-8")
        do("load", str(home / "base.conf"))
        answer = do("set", lines)
        check("no setting" not in answer and "=" not in answer, f"{name} can be set {answer}")
        do("page", "3" if "pages.3" in lines else "1")
        time.sleep(9 if "terminal" in lines or "toy" in lines else 1.6)
        shot(f"option-{name}")
    do("load", str(home / "base.conf"))
    for rice in ["panelki", "kovyor", "elektronika", "plakat", "doomer", "mocha", "ninety-five"]:
        do("rice", rice)
        time.sleep(1.6)
        shot(f"rice-{rice}")
    do("page", "1"), do("scheme", "nord")
    time.sleep(1)
    shot("scheme-nord")
    check("nord" in conf(), "a scheme can be put on")
    do("set", 'motion.widgets.1.play = "float"'), do("set", "motion.widgets.1.when = always"), do("set", "motion.widgets.1.times = 0")
    before = [w for w in range(6) if not time.sleep(0.15) and not shot(f"moving-{w}")]
    from PIL import Image, ImageChops
    different = {ImageChops.difference(Image.open(shots / "moving-0.png"), Image.open(shots / f"moving-{w}.png")).getbbox() for w in before[1:]}
    check(different != {None}, "widgets move")

if part == "hands":
    click(700, 480, "right")
    shot("menu")
    key(0x1B)
    do("start")
    do("customise")
    where = lambda text: (text.split("[pages.1.widgets.1]") + [""])[1].split("[")[0]
    before = where(conf())
    drag(120, 500, 260, 560)
    let_go, after = time.time(), before
    while after == before and time.time() - let_go < 6:
        after = where((home / "insomniac.conf").read_text(encoding="utf-8"))
        time.sleep(0.05)
    print(f"saved {time.time() - let_go:.1f} s after letting go")
    shot("dragged")
    check(before != after, "dragging moves a widget")
    key(0x11, 0x5A)
    check(where(conf()) == before, "ctrl+z puts it back")
    key(0x1B), key(0x1B)
    click(600, 80)
    write("aphex twin windowlicker")
    shot("typed")
    key(0x0D)
    time.sleep(3)
    shot("searched")
    check(json.loads(do("status"))["found"] > 0, "searching by typing finds songs")
    at(600, 500)
    user.mouse_event(0x800, 0, 0, -480 & 0xFFFFFFFF, 0)
    time.sleep(0.6)
    shot("scrolled")
    click(600, 500, "right")
    shot("widget-menu")
    key(0x1B)
    key(0x22)
    time.sleep(1)
    shot("page-2")
    key(0x21)
    do("desktop", "tiles"), do("customise")
    time.sleep(0.8)
    order = [line for line in conf().splitlines() if line.startswith("kind")]
    drag(500, 500, 900, 300)
    shot("swapped")
    check([line for line in conf().splitlines() if line.startswith("kind")] != order, "dragging a tile onto another swaps them")
    do("customise"), do("desktop", "endless")
    drag(700, 850, 300, 500)
    time.sleep(0.5)
    shot("looked-around")
    do("home")
    text = conf().replace("[theme]", "[theme]\nradius = 3", 1) if "[theme]" in conf() else "[theme]\nradius = 3\n\n" + conf()
    (home / "insomniac.conf").write_text(text, encoding="utf-8")
    time.sleep(1.5)
    shot("edited-file")
    check("radius = 3" in do("--all"), "the file is followed")
    before = spot()
    drag(500, 18, 620, 90)
    time.sleep(3.5)
    check(spot() != before, "the bar on top moves the window")
    click(1400 - 60, 19)
    time.sleep(1)
    shot("maximised")
    check("nothing" in do("theme", "nothing") or app.poll() is None, "still running")

if part == "terminal":
    out = home.absolute()
    os.environ["OUT"] = str(out)

    def line(text, wait=2.0):
        write(text), key(0x0D)
        time.sleep(wait)

    def said(name, tries=30):
        for _ in range(tries):
            if (out / name).exists() and (text := (out / name).read_text(encoding="utf-8-sig", errors="replace")).strip():
                return text
            time.sleep(0.3)
        return ""

    do("start")
    time.sleep(1)
    import re
    text = conf()
    last = max(int(n) for n in re.findall(r"\[pages\.1\.widgets\.(\d+)", text))
    text += f"\n[pages.1.widgets.{last + 1}]\nkind = terminal\nx = 0.1\ny = 0.1\nw = 0.8\nh = 0.8\noptions.terminal.alone = on\n"
    (home / "insomniac.conf").write_text(text, encoding="utf-8")
    time.sleep(9)
    shot("opened")
    click(700, 700)
    line("$PSVersionTable.PSVersion.ToString() | Out-File -Encoding utf8 \"" + str(out / "version.txt") + "\"")
    print("shell", said("version.txt"))
    check(said("version.txt")[:1].isdigit(), "a real shell runs in it")
    line("search kino gruppa krovi", 9)
    shot("search")
    line("found | Out-File -Encoding utf8 \"" + str(out / "found.txt") + "\"", 4)
    first = said("found.txt")
    check("soundcloud" in first, "a search is listed and goes through a pipe")
    line("more", 9)
    shot("more")
    line("found | Out-File -Encoding utf8 \"" + str(out / "found2.txt") + "\"", 4)
    print(len(first.splitlines()), "lines, then", len(said("found2.txt").splitlines()))
    check(len(said("found2.txt").splitlines()) > len(first.splitlines()) + 10, "more finds more")
    line("play 1", 5)
    print(do("status"))
    check(json.loads(do("status")).get("title"), "play 1 plays")
    for name, wait in [("now", 5), ("lyrics", 6), ("player", 5), ("fetch", 3), ("bonsai", 4), ("conf corner", 3), ("help", 3)]:
        line("cls", 1), line(name, wait)
        shot(name.split()[0])
        if name in ("lyrics", "player", "bonsai"): key(0x51)
    line("cls", 1), line("conf theme.radius 3", 3)
    check("radius = 3" in conf(), "a setting can be changed in it")
    write("ping -n 30 localhost"), key(0x0D)
    time.sleep(3), key(0x11, 0x43), time.sleep(1)
    line("echo still-here | Out-File -Encoding utf8 \"" + str(out / "here.txt") + "\"")
    check("still-here" in said("here.txt"), "ctrl+c stops a program")
    line("cls", 1), line("Get-ChildItem C:\\Windows | Select-Object -First 300", 3)
    shot("list")
    line("alone", 3)
    shot("together")
    check("alone = on" not in conf(), "the rest can come back")
    key(0x11, 0x10, 0x45), time.sleep(2)
    shot("customise")

if part == "speed":
    from PIL import ImageChops, ImageStat

    def settle(what, *order):
        """When the picture of the editor last jumped after an order."""
        grab = lambda: ImageGrab.grab((1070, 90, 1440, 880)).convert("L")
        old, start = grab(), time.time()
        do(*order)
        told, last = time.time() - start, 0
        while time.time() - start < 4:
            new = grab()
            if ImageStat.Stat(ImageChops.difference(old, new)).mean[0] > 1.2:
                last = time.time() - start
            old = new
        print(f"{what}: answered {told:.2f} s, drawn {last:.2f} s", flush=True)

    do("start"), do("customise")
    time.sleep(3)
    for theme, lens in [("night", 26), ("night", 0), ("dusk", 26), ("dusk", 0)]:
        do("theme", theme), do("set", f"theme.lens = {lens}")
        time.sleep(2)
        for tab in ["desktop", "theme", "pages", "theme"]:
            settle(f"{theme}, bend {lens}, {tab}", "tab", tab)

if part == "system":
    # What a desktop has around its windows: launcher, lock, menus, pop-ups, keys one after the other, start-up.
    do("start"), do("scheme", "gruvbox dark medium")
    count = conf().count("[keys.")
    do("set", """[popups]
volume = on
page = on
look = on
[lock]
hint = "press any key"
[menus.1]
name = "power"
shape = ring
middle = "power"
[menus.1.items.1]
name = "lock"
[menus.1.items.1.steps.1]
action = lock
[menus.1.items.2]
name = "next"
[menus.1.items.2.steps.1]
action = next
[menus.1.items.3]
name = "sleep"
symbol = "moon"
[menus.1.items.4]
name = "snow"
symbol = "snowflake"
[menus.1.items.4.steps.1]
action = set
name = "effects.snow = 0.4"
[exports.1]
kind = windowsTerminal
[exports.2]
kind = own
exportName = "mine.txt"
template = "accent {accent}"
""")
    keys = len([l for l in conf().splitlines() if l.startswith("keys = ")])
    do("set", f"""[keys.{keys + 1}]
keys = "ctrl+x r"
says = "corners"
[keys.{keys + 1}.steps.1]
action = set
name = "theme.radius = 7"
[keys.{keys + 2}]
keys = "g"
mode = "colours"
[keys.{keys + 2}.steps.1]
action = scheme
name = "nord"
""")
    time.sleep(1.5)
    check((home / "colours/windows-terminal.json").exists() and "accent #" in (home / "colours/mine.txt").read_text(), "colours are written for other programs")
    at(700, 430)
    do("launcher"), time.sleep(0.8), write("dracula"), time.sleep(0.8), shot("launcher"), key(0x0D)
    check('name = "dracula"' in conf(), "the launcher puts on colours")
    do("launcher"), time.sleep(0.8), write("theme.radius = 3"), time.sleep(0.6), key(0x0D)
    check("radius = 3" in conf(), "the launcher changes a setting")
    do("launcher"), time.sleep(0.8), key(0x1B), time.sleep(0.4), shot("launcher-closed")
    key(0x11, 0x58), time.sleep(0.6), shot("keys"), key(0x52)
    check("radius = 7" in conf(), "two keys, one after the other")
    do("mode", "colours"), time.sleep(0.6), shot("mode"), key(0x47)
    check('name = "nord"' in conf(), "keys of a mode")
    key(0x1B)
    do("menu", "power"), time.sleep(0.8), shot("ring"), key(0x34), time.sleep(0.6)
    check("snow = 0.4" in conf(), "a menu of my own does things")
    do("set", "effects.snow = 0")
    for look in ["line", "column", "blocks", "ring", "number", "letters"]:
        do("set", f"popups.show = {look}"), do("quieter", "7"), time.sleep(0.5), shot(f"popup-{look}")
    do("lock"), time.sleep(1.2), shot("lock"), key(0x41), time.sleep(0.8), shot("unlocked")
    do("set", '[lock]\nshow = bounce\nbig = "DVD"\nwith = word\nword = "cat"\n[lock.back]\nkind = scene\nscene = blocks')
    do("lock"), time.sleep(1.5), shot("lock-word"), write("dog"), key(0x0D), time.sleep(0.6), shot("lock-wrong"), write("cat"), key(0x0D), time.sleep(0.8), shot("lock-open")
    do("set", "[effects]\nduo = 1\nlevels = 5"), time.sleep(0.8), shot("duo")
    do("set", "[effects]\nduo = 0\nlevels = 0\n[symbols]\nthick = 1\nends = square\n[symbols.swaps.1]\nname = \"play\"\nto = \"cat\"\n[controls]\nswitches = check\nsliders = block\nhints = on")
    do("set", '[sounds.list.1]\nwhen = click\ntone = bell\n[sounds.list.2]\nwhen = asked\ntone = old\nname = "hey"'), do("sound", "hey")
    do("tab", "app"), time.sleep(0.8), shot("editor-app"), do("tab", "theme"), time.sleep(0.8), shot("editor-theme"), do("customise")
    # It starts again, this time with a list of what starts.
    do("set", "[boot]\nshow = log\nseconds = 6"), conf(), do("close"), time.sleep(2)
    app = subprocess.Popen([exe], stderr=open(shots / "errors2.txt", "w"))
    for n in range(6):
        time.sleep(1), shot(f"boot-{n}")
    time.sleep(5), shot("booted")
    check("state" in do("status"), "it starts with a start-up screen")

if part == "sound":
    do("start")

    def listen(name, seconds=45):
        start, last = time.time(), {}
        while time.time() - start < seconds:
            last = json.loads(do("status"))
            if last["time"] > 5:
                break
            time.sleep(1)
        shot(name)
        print(json.dumps(last), flush=True)
        return last

    # A copy-protected song, with nothing to fall back on. Whether it plays depends on the computer, so this only tells.
    do("set", "habits.otherUploads = off"), do("set", "habits.anyUpload = off"), do("set", "habits.youtube = off")
    print(do("play", "a-ha take on me"))
    print("protected:", listen("protected", 15).get("time", 0) > 5, flush=True)
    do("set", "habits.otherUploads = on"), do("set", "habits.anyUpload = on"), do("set", "habits.youtube = on")
    for source in ["soundcloud", "youtube"]:
        do("set", f"habits.soundcloud = {'on' if source == 'soundcloud' else 'off'}")
        do("set", f"habits.youtube = {'on' if source == 'youtube' else 'off'}")
        for song in ["petit biscuit sunset lover", "kevin macleod monkeys spinning monkeys"]:
            print(do("play", song))
            last = listen(f"{source}-{song.split()[0]}")
            check(last.get("time", 0) > 5, f"{song} plays from {source} (really {last.get('source')})")
    do("page", "2")
    time.sleep(1.5)
    shot("playing")
    # The line being sung has to change while the song goes on, and the lyrics have to move with it.
    for song in ["rick astley never gonna give you up", "a-ha take on me"]:
        do("set", "habits.soundcloud = on"), do("play", song)
        listen(song.split()[0])
        lines, start = [], time.time()
        while time.time() - start < 45:
            now = json.loads(do("status"))
            if now["line"] and now["line"] not in lines:
                lines.append(now["line"])
                shot(f"lyrics-{song.split()[0]}-{len(lines)}")
            if len(lines) > 3:
                break
            time.sleep(0.7)
        print(json.dumps(now, ensure_ascii=False), flush=True)
        print(now["lyrics"], round(now["time"]), lines, flush=True)
        check(len(lines) > 2, f"the lyrics of {song} follow it")
    do("page", "1"), do("set", "habits.soundcloud = on")
    now = json.loads(do("status"))["url"]
    do("next")
    after = listen("next")
    check(after["url"] != now and after["time"] > 5, "next goes on")
    do("set", "habits.otherUploads = off")
    do("set", "habits.anyUpload = off")
    print(do("play", "daft punk something about us"))
    listen("youtube-alone", 25)

check(app.poll() is None, "it never crashed")
print(open(shots / "errors.txt").read())
do("close")
time.sleep(1.5)
check(app.poll() is not None, "it closes")
sys.exit(bool(wrong))
