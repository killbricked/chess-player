#Requires AutoHotkey v2.0
#SingleInstance Force
; =====================================================================
;   F11       = mark the board: hover its TOP-LEFT corner, press F11,
;               then hover its BOTTOM-RIGHT corner and press F11 again
;   F12       = start / stop
;   F10       = automatic (it plays) / manual (it shows the move, you play it)
;   F8        = show more of the hint (manual)
;   F9        = auto queue: hover the Rematch button and press it (bot games only)
;   Ctrl+F12  = quit     Ctrl+F11 = show / hide the control panel
;   For games against bots, not real people.
;   Uses Stockfish (stockfish.exe in a "Stockfish" folder next to this script).
; =====================================================================

ThinkTime  := 3000    ; ms the engine thinks per move if no range is saved (more = stronger; it uses all CPU cores)
ThinkMin   := 3000    ; ms - shortest think time (each move picks a random time between Min and Max)
ThinkMax   := 3000    ; ms - longest think time
SkillLevel := 20      ; 0 (weak) .. 20 (full strength); the buttons are in SkillSteps
DragMoves  := false   ; true = drag pieces instead of click-click
ClickGap   := 80      ; ms between the two clicks of a move
StuckMins  := 5       ; auto queue: no move for this many minutes = the game is over   (0 = never)

DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"
UpdateNews := "https://api.github.com/repos/killbricked/chess-player/commits/main"      ; says which upload is the newest  (empty = goes straight to UpdateFrom)
ChessVer := "5.9.1"
PieceSet := [1, 1]                                              ; which drawing of the pieces white and black wear
UpdateFrom := "https://raw.githubusercontent.com/killbricked/chess-player/main/"      ; where new versions are put, ending in /  (empty = never looks)
Ini := A_ScriptDir "\Chess Player.ini"
Brd := {x: Number(IniRead(Ini, "Board", "X", 0)), y: Number(IniRead(Ini, "Board", "Y", 0))
    , w: Number(IniRead(Ini, "Board", "W", 0)), h: Number(IniRead(Ini, "Board", "H", 0))}
ThinkTime := Number(IniRead(Ini, "Settings", "ThinkTime", ThinkTime))
ThinkMin := Number(IniRead(Ini, "Settings", "ThinkMin", ThinkTime))
ThinkMax := Number(IniRead(Ini, "Settings", "ThinkMax", ThinkTime))
SkillLevel := SkillNear(Number(IniRead(Ini, "Settings", "Skill", SkillLevel)))
DragMoves := Number(IniRead(Ini, "Settings", "Drag", DragMoves))
UiTheme := IniRead(Ini, "Settings", "Theme", "Spotify green")
if (UiTheme = "Dark" && !IniRead(Ini, "Settings", "Look56", 0))      ; the old standard theme becomes the new one, once
    UiTheme := "Spotify green", IniWrite(UiTheme, Ini, "Settings", "Theme"), IniWrite(1, Ini, "Settings", "Look56")
LearnOn := Number(IniRead(Ini, "Settings", "Learn", 1))
Learned := "", LearnedDraw := Map(), LearnFile := A_ScriptDir "\Chess Learned.txt"      ; position|move|L or D
PlayStyles := ["Normal", "Aggressive", "Troll", "Armies", "Special"]
WinStyles := ["Normal", "Aggressive", "Troll", "Rook army", "Knight army", "Queen army", "Bishop army", "Speedrun", "Pacifist", "Humiliation", "Copycat"]      ; wins are counted for these
OldStyles := Map("Attack", "Aggressive", "Sacrifice", "Aggressive", "Checks", "Aggressive", "Pawn storm", "Aggressive", "King walk", "Troll", "Silly opening", "Troll")      ; what these count for
PlayStyle := IniRead(Ini, "Settings", "Style", "Normal")
; All but Normal come in kinds.
StyleKinds := Map("Aggressive", ["Mix", "Attack", "Checks", "Sacrifice", "Pawn storm"], "Troll", ["Mix", "Silly opening", "King walk", "Copycat"], "Armies", ["Rook army", "Knight army", "Queen army", "Bishop army"], "Special", ["Speedrun", "Pacifist", "Humiliation", "Random"])
KindNow := Map()
for name, kinds in StyleKinds
    KindNow[name] := IniRead(Ini, "Settings", "Kind " name, StyleNow(PlayStyle) = name && PlayStyle != name ? PlayStyle : kinds[1])
PlayStyle := StyleNow(PlayStyle)
PlayMode := IniRead(Ini, "Settings", "Mode", "Auto")
HintWins := [], DangerWins := [], BadgeWin := ""
StreamOn := Number(IniRead(Ini, "Settings", "Stream", 1))     ; 1 = others can see the coloured squares on a screen share
HintMode := Number(IniRead(Ini, "Settings", "Hints", 2))     ; 1 = piece first, 2 = whole move, 3 = nothing until F8
Extras := Number(IniRead(Ini, "Settings", "Extras", 3))      ; 1 = danger warning, 2 = move ratings, 3 = both, 0 = none
MouseSpeed := Number(IniRead(Ini, "Settings", "MouseSpeed", 2))
UiSize := IniRead(Ini, "Settings", "Size", "Normal"), UiFull := Number(IniRead(Ini, "Settings", "Full", 0))      ; 1 = it fills the screen
Fun := Number(IniRead(Ini, "Settings", "Fun", 3))            ; 1 or 3 = trash talk (2 was sounds, they are gone)
LastG := "", GameWin := "", ProWin := "", GamesIni := A_ScriptDir "\Chess Games.ini", MomIni := A_ScriptDir "\Chess Moments.ini"
BigWin := Number(IniRead(Ini, "Settings", "BigWin", 1))     ; the big CHECKMATE on the screen
StuckMins := Number(IniRead(Ini, "Settings", "StuckMins", StuckMins))      ; how long the auto queue waits
OpenW := IniRead(Ini, "Settings", "OpenW", ""), OpenB := IniRead(Ini, "Settings", "OpenB", "")      ; the opening it goes for: a name, Random, or nothing
PreOn := Number(IniRead(Ini, "Settings", "Premove", 1))      ; 1 = plays obvious moves before it's its turn
ClockMins := Number(IniRead(Ini, "Settings", "Clock", 0))     ; the chess clock: minutes for the whole game, 0 = off
Ck := {on: ClockMins > 0, left: ClockMins * 60000, at: 0, gave: 0, lag: 800}
BoardLook := IniRead(Ini, "Settings", "BoardLook", "Theme"), PieceLook := IniRead(Ini, "Settings", "PieceLook", "Classic")      ; how I draw the boards and pieces
QueueOn := Number(IniRead(Ini, "Settings", "Queue", 0))      ; 1 = start the next bot game by itself
QBtns := QueueLoad()
Themes := Map(
    "Dark", {bg: "0E1014", card: "171A21", line: "232733", txt: "E8EAF0", dim: "7D8496", two: "5A3CFF", acc: "4DF0A0", btn: "2A2F3B", btnH: "3A4152"
        , light: "F0D9B5", dark: "B58863", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265B), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Purple", {bg: "140E1F", card: "1E1530", line: "2E2147", txt: "F0E9FF", dim: "9A8BB8", two: "FF4FA0", acc: "C08CFF", btn: "33264D", btnH: "45336A"
        , light: "E8DDF7", dark: "8A6BBE", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265B), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Chess.com", {bg: "262421", card: "312E2B", line: "403D39", txt: "FFFFFF", dim: "A09D9A", two: "C98A2B", acc: "81B64C", btn: "3C3936", btnH: "4B4844"
        , light: "EBECD0", dark: "779556", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265F), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Lichess", {bg: "161512", card: "262421", line: "3A3835", txt: "DDDDDD", dim: "999999", two: "8A5CFF", acc: "3692E7", btn: "34322E", btnH: "44423D"
        , light: "F0D9B5", dark: "B58863", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265E), iconFont: "Segoe UI Symbol", go: "START", say: ""})
for name, ink in Map("Dark", "00170C", "Purple", "14062A", "Chess.com", "0F1A05", "Lichess", "FFFFFF")
    Themes[name].on := ink                                      ; the words on a button in the theme's colour
Themes["Spotify green"] := ThemeNew("0A0A0A", "151515", "262626", "1ED760", "000000", "DFE5E0", "4F6B58"), Themes["Discord blue"] := ThemeNew("1E1F22", "2B2D31", "3A3C43", "5865F2", "FFFFFF", "DFE1EE", "6871A8")
Themes["Plain white"] := ThemeNew("101010", "1B1B1B", "2B2B2B", "FFFFFF", "000000", "E2E2E2", "7A7A7A"), Themes["Deep red"] := ThemeNew("0F0B0B", "1A1414", "2C2121", "E5383B", "FFFFFF", "EADFDC", "8C4A46")
Themes["Soft gold"] := ThemeNew("100E0A", "1B1812", "2E291E", "E9B949", "1A1200", "EFE3C8", "94784A"), Themes["Hot pink"] := ThemeNew("100B0E", "1B1318", "2E2028", "FF5FA2", "1E0010", "F3DFE8", "A3617E")
ThemeNew(bg, card, btn, acc, ink, light, dark) => {bg: bg, card: card, line: Skin.Hex(Skin.Lite(btn, 0.06)), txt: "F3F3F6", dim: "9B9BA6", two: acc, acc: acc, on: ink, btn: btn, btnH: Skin.Hex(Skin.Lite(btn, 0.1)), light: light, dark: dark, title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265B), iconFont: "Segoe UI Symbol", go: "START", say: ""}
; A whole theme out of one colour. Too dark to see on black: a bit lighter then.
ThemeOwn(c) {
    c := Skin.Num(c), Lum_(v) => ((v >> 16) * 0.2126 + (v >> 8 & 255) * 0.7152 + (v & 255) * 0.0722) / 255
    while (Lum_(c) < 0.3)
        c := Skin.Lite(c, 0.06)
    Of_(base, k) => Skin.Hex(Skin.Mix(base, c, k))
    return ThemeNew(Of_("0C0C0D", 0.02), Of_("171718", 0.035), Of_("28282A", 0.06), Skin.Hex(c), Lum_(c) > 0.5 ? "000000" : "FFFFFF", Of_("E6E6E4", 0.08), Of_("6A6A6A", 0.4))
}
MyColor := IniRead(Ini, "Settings", "MyColor", "")               ; the colour of your own theme
if (MyColor ~= "i)^[0-9A-F]{6}$")
    Themes["Your own"] := ThemeOwn(MyColor)
ThemeOrder := ["Spotify green", "Discord blue", "Plain white", "Deep red", "Soft gold", "Hot pink", "Dark", "Purple", "Chess.com", "Lichess"]
Slide := ""
Gm := {running: false, openAs: "", board: [], moves: [], fen: "", first: "w", tpl: [], my: "w", flip: false, engName: "", last: "", mine: "", theirs: "", thD: 0, thK: 0, bgSet: "", loc: "", locM: "", locOk: "", stampN: 0, shape: false, why: "", found: 0, guess: Map(), hunch: Map(), played: false, tip: "", step: 0, rated: "", rateCol: "", marks: Map(), loop: false, quit: false, play: false, over: false, qFree: false, qHits: 0, games: 0, fxN: 0, talk: "", talkTill: 0, result: "", busy: false, resume: "", roll: "", rollAt: -1, clock: "", mark: false, ahead: "", noPre: false}
Upd := {req: "", new: "", win: "", no: "", seen: "", from: ""}
Eng := ""
Ui := ""
OnExit(ChessExit)
try ProfileStart()
BoardAt := "https://script.google.com/macros/s/AKfycbwNJqc6yJz0B8BWfV-rHVwY4YUB3cmKEHdVaeNDZfYXv3AO7hE5GsNcF_hggCMleNaU/exec"      ; the live leaderboard
Net := {key: IniRead(Ini, "Online", "Key", ""), state: IniRead(Ini, "Online", "State", ""), list: [], wait: [], queue: [], asked: Map(), open: true, owner: IniRead(Ini, "Online", "Owner", "0") = "1", req: "", win: "", bad: "", user: IniRead(Ini, "Online", "User", ""), id: "", feed: [], info: Map(), seen: Map(), inv: [], likes: "", view: "board", codes: false, heard: 0, looked: 0, pushed: 0, playing: false, tell: "", outs: [], msg: "", acts: [], fresh: 0, vip: Map(), gifts: [], boost: 0, boostNo: "", party: "", took: -1}
PerWin := "", LogWin := "", EdWin := "", AdmWin := ""
UiInit()
SetTimer QueueWatch, 1000
SetTimer ResumeRun, -200
SetTimer UpdateCheck, -2500
SetTimer () => Net.key != "" && Net.state != "" ? NetPush() : 0, -6000
SetTimer NetTick, 5000
SetTimer () => SetTimer(UpdateCheck, 90000), -5000

KeysSet(true)
#HotIf GameOpen() && WinActive("ahk_id " Ui.Hwnd)
Left:: ReplayTo(GameWin.at - 1)
Right:: ReplayTo(GameWin.at + 1)
Home:: ReplayTo(0)
End:: ReplayTo(999)
#HotIf

ChessExit(*) {
    Skin.Off()
    if IsObject(Eng)
        try Eng.Quit()
    if IsObject(Ui) {
        try UiPlaceSave()
    }
}

; ---------------------------------------------------------------- your keys
; Every key: its name in the settings, what it is normally, and what it does.
KeyList() => [["Mark", "F11", "Mark a corner of the board"], ["Run", "F12", "Start or stop"], ["Mode", "F10", "It plays / you play"], ["Hint", "F8", "Show more of the hint"], ["Queue", "F9", "Save a queue button"], ["Show", "^F11", "Hide or show this window"], ["Quit", "^F12", "Quit"]]
KeyDo(name) {
    static fns := Map("Mark", (*) => MarkCorner(), "Run", (*) => ToggleRun(), "Mode", (*) => SetMode(PlayMode = "Auto" ? "Manual" : "Auto"), "Hint", (*) => NextHint(), "Queue", (*) => QueueMark(), "Show", (*) => UiToggle(), "Quit", (*) => ExitApp())
    return fns[name]
}
KeyMap() {
    static now := ""
    if IsObject(now)
        return now
    now := Map(), seen := Map(), seen.CaseSense := "Off", twice := false
    for k in KeyList()
        v := IniRead(Ini, "Keys", k[1], k[2]), v := KeyWrong(v) = "" ? v : k[2], twice := twice || seen.Has(v), seen[v] := 1, now[k[1]] := v
    if twice                                                    ; two on one key can't work
        for k in KeyList()
            now[k[1]] := k[2]
    return now
}
KeysSet(on) {
    for k in KeyList()
        try Hotkey(KeyMap()[k[1]], KeyDo(k[1]), on ? "On" : "Off")
        catch as e
            Note("Key " KeyMap()[k[1]] ": " e.Message)
}
KeyText(name) => KeySay(KeyMap()[name])
KeySay(k) {
    RegExMatch(k, "^([\^!+]*)(.+)$", &m)
    return (InStr(m[1], "^") ? "Ctrl + " : "") (InStr(m[1], "!") ? "Alt + " : "") (InStr(m[1], "+") ? "Shift + " : "") (StrLen(m[2]) = 1 ? StrUpper(m[2]) : m[2])
}
; Why a key can't be used, "" when it can. It works in every program, so never a key you type with.
KeyWrong(k) {
    if (!RegExMatch(k, "^([\^!+]*)(.+)$", &m) || !GetKeyVK(m[2]))
        return "I don't know that key. Try another one."
    if (m[2] = "F4" && InStr(m[1], "!"))
        return "Alt + F4 closes windows. Try another one."
    if (m[2] ~= "i)^(F([1-9]|1\d|2[0-4])|Insert|Pause|ScrollLock|Numpad\w+)$")
        return ""
    if !(m[1] ~= "[\^!]")
        return "You type with that key. Use F1 to F12, or hold Ctrl or Alt with it."
    if (m[2] ~= "i)^(Tab|Space|Escape|Enter|Backspace|Delete|Up|Down|Left|Right|Home|End|PgUp|PgDn|LWin|RWin|CapsLock|PrintScreen)$" || m[1] = "^" && m[2] ~= "i)^[acfnpstvwxyz]$")
        return "Windows and other programs use that one. Try another one."
    return ""
}
; Puts another key on it. If something else had that key, the two swap.
KeyPut(name, k) {
    if (why := KeyWrong(k))
        return why
    all := KeyMap(), was := all[name], KeysSet(false)
    for n, v in all.Clone()
        if (n != name && v = k)
            all[n] := was, IniWrite(was, Ini, "Keys", n)
    all[name] := k, IniWrite(k, Ini, "Keys", name), KeysSet(true)
    return ""
}
KeysBack() {
    KeysSet(false)
    for k in KeyList()
        KeyMap()[k[1]] := k[2]
    try IniDelete(Ini, "Keys")
    KeysSet(true)
}
; Waits for one key and hands it to done, "" when it was Esc or nothing. The keys do nothing in the meantime.
KeyAsk(done) {
    static ih := ""
    if (IsObject(ih) && ih.InProgress)
        return false
    KeysSet(false), ih := InputHook("L0 T8"), ih.KeyOpt("{All}", "ES"), ih.KeyOpt("{LCtrl}{RCtrl}{LAlt}{RAlt}{LShift}{RShift}{LWin}{RWin}", "-E -S")
    ih.OnEnd := (h) => (KeysSet(true), done(h.EndReason = "EndKey" ? KeyFrom(h.EndMods, h.EndKey) : "")), ih.Start()
    return true
}
KeyFrom(mods, key) => key = "Escape" ? "" : (InStr(mods, "^") ? "^" : "") (InStr(mods, "!") ? "!" : "") (InStr(mods, "+") ? "+" : "") (StrLen(key) = 1 ? StrLower(key) : key)

; ---------------------------------------------------------------- controls
Say(msg) {
    if IsObject(Ui)
        UiStatus(msg)
    if PanelUp()
        return
    if Brd.w
        ToolTip msg, Brd.x, Max(0, Brd.y - 32), 1
    else
        ToolTip msg, , , 1
}

MarkCorner() {
    static first := ""
    MouseGetPos &mx, &my
    if !IsObject(first) {
        first := [mx, my]
        Say("Now hover the BOTTOM-RIGHT corner of the board and press " KeyText("Mark") "")
        return
    }
    Brd.x := Min(first[1], mx), Brd.y := Min(first[2], my)
    Brd.w := Abs(mx - first[1]), Brd.h := Abs(my - first[2])
    first := ""
    if (Brd.w < 80 || Brd.h < 80) {
        Brd.w := 0, Brd.h := 0
        Say("That board is too small - press " KeyText("Mark") " on the top-left corner again")
        return
    }
    Say("Finding the squares...")
    Gm.mark := true
    try {
        if PanelSeen()
            Sleep 80
        snapped := SnapBoard(), FixMark()
    } finally
        Gm.mark := false
    for k in ["X", "Y", "W", "H"]
        IniWrite Brd.%k%, Ini, "Board", k
    Gm.bgSet := ""
    ShowGrid()
    Say(snapped ? "Board found. Press " KeyText("Run") " to start." : "Couldn't find the square edges - using your mark as it is. " KeyText("Run") " to start.")
    SetTimer () => ToolTip(, , , 1), -2500
}

ShowGrid() {
    gg := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")
    gg.BackColor := "FF3030"
    rg := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", 0, "int", 0, "ptr")
    Loop 9 {
        i := A_Index - 1
        x := Min(Round(i * Brd.w / 8), Brd.w - 2), y := Min(Round(i * Brd.h / 8), Brd.h - 2)
        for r in [[x, 0, x + 2, Brd.h], [0, y, Brd.w, y + 2]] {
            t := DllCall("CreateRectRgn", "int", r[1], "int", r[2], "int", r[3], "int", r[4], "ptr")
            DllCall("CombineRgn", "ptr", rg, "ptr", rg, "ptr", t, "int", 2)
            DllCall("DeleteObject", "ptr", t)
        }
    }
    gg.Show(Format("x{} y{} w{} h{} NoActivate", Brd.x, Brd.y, Brd.w, Brd.h))
    DllCall("SetWindowRgn", "ptr", gg.Hwnd, "ptr", rg, "int", 1)
    SetTimer () => gg.Destroy(), -1500
}

ToggleRun() {
    global Eng
    if FriendOn()
        return
    if (Gm.running || Gm.loop) {
        Gm.running := false, Gm.quit := true
        Say("Stopped. " KeyText("Run") " to start again.")
        return
    }
    if Locked()
        return LockNow("Log in or sign up first, then press START.")
    if !Brd.w {
        Say("Mark the board first: hover its TOP-LEFT corner and press " KeyText("Mark") "")
        return
    }
    if !IsObject(Eng) {
        Say("Starting the engine...")
        Eng := MakeEngine()
        if !IsObject(Eng)
            return
        UiInfo()
    }
    Gm.running := true, Gm.quit := false
    try UiClear()
    UiRun()
    if PanelSeen()                                              ; out of my own pictures before the first one
        Sleep 80
    SetTimer GameLoop, -1
}

GameLoop() {
    Gm.loop := true, Gm.games := 1, empty := 0
    Loop {
        Gm.play := true, Gm.over := false, Gm.stuck := false, Gm.qFree := false, Gm.qHits := 0, Gm.played := false, msg := ""
        try PlayGame()
        catch as e
            msg := "Stopped: " e.Message, Note("Stopped: " e.Message " (line " e.Line ") " Gm.why), Say(msg)
        Gm.play := false, Gm.busy := false, ClockStop()
        try LearnFromGame()
        try KeepGame()
        catch as e
            Note("Looking back failed: " e.Message)
        empty := Gm.played ? 0 : empty + 1
        if (Gm.quit || !QueueOn || !QBtns.Length || empty > 2)
            break
        Gm.running := true
        while !QueueNext(msg = "" ? 120000 : 20000, msg) {
            if !QueueWait()
                break 2
            msg := ""
        }
        Gm.games++
    }
    Gm.running := false, Gm.loop := false
    UiRun(), PanelSeen()
}

; ---------------------------------------------------------------- auto queue: the next bot game by itself
; Each button is kept as a small picture of the middle of it, and is only clicked while that picture is on the screen.
QGrab(x, y, w, h) => Capture(x, y, w, h)
QClick(x, y) {
    Settle(x, y)
    Click
}
QLum(v) => ((v >> 16 & 255) * 3 + (v >> 8 & 255) * 6 + (v & 255)) / 10

QueueMake(x, y, px) {
    sum := 0, dev := [], sq := 0
    for v in px
        sum += QLum(v)
    for v in px
        d := QLum(v) - sum / px.Length, dev.Push(d), sq += d * d
    return {x: x, y: y, px: px, dev: dev, norm: Sqrt(sq), clicks: 0}
}

QueueLoad() {
    out := []
    Loop 5 {
        p := StrSplit(IniRead(Ini, "Queue", "B" A_Index, ""), "|"), px := []
        if (p.Length != 3 || StrLen(p[3]) != 1008)
            break
        Loop 168
            px.Push(Integer("0x" SubStr(p[3], A_Index * 6 - 5, 6)))
        out.Push(QueueMake(Integer(p[1]), Integer(p[2]), px))
    }
    return out
}

QueueToggle() {
    global QueueOn := !QueueOn
    IniWrite QueueOn, Ini, "Settings", "Queue"
    UiQueue()
    if (QueueOn && !QBtns.Length)
        QueueHelp()
    else
        Say(QueueOn ? "Auto queue on: I start the next bot game myself." : "Auto queue off.")
}

QueueHelp() => Say("When a game ends, hover its Rematch button and press " KeyText("Queue") ". More clicks needed? " KeyText("Queue") " on each one, in order.")

QueueClear() {
    global QBtns := []
    try IniDelete Ini, "Queue"
    UiQueue(), QueueHelp()
}

QueueMark() {
    if (QBtns.Length >= 5)
        return Say("That is 5 buttons already. Press SET BUTTONS to start over.")
    MouseGetPos &mx, &my, &win
    if (IsObject(Ui) && win = PanelHwnd())
        return QueueHelp()
    MouseMove mx, my > 200 ? my - 150 : my + 150, 0             ; a button looks different with the mouse on it
    Sleep 400
    px := QueuePatch(mx, my)
    MouseMove mx, my, 0
    b := QueueMake(mx, my, px)
    if (b.norm < 80)
        return Say("I can't see anything to remember there. Hover the words on the button and press " KeyText("Queue") ".")
    hex := ""
    for v in px
        hex .= Format("{:06X}", v)
    QBtns.Push(b)
    IniWrite mx "|" my "|" hex, Ini, "Queue", "B" QBtns.Length
    global QueueOn := 1
    IniWrite 1, Ini, "Settings", "Queue"
    UiQueue(), Note("Auto queue: button " QBtns.Length " at " mx "," my)
    Say("Button " QBtns.Length " saved, auto queue is on. If another click comes after it, press " KeyText("Queue") " on that one too.")
}

QueuePatch(cx, cy) {
    cap := QGrab(cx - 36, cy - 14, 72, 28), px := []
    Loop 7 {
        r := A_Index - 1
        Loop 24
            px.Push(NumGet(cap.bits, ((r * 4 + 2) * 72 + (A_Index - 1) * 3 + 1) * 4, "uint") & 0xFFFFFF)
    }
    return px
}

; Is this button on the screen, within 8 pixels of where it was?
QueueSeen(b) {
    static order := [0, -4, 4, -8, 8]
    cap := QGrab(b.x - 44, b.y - 22, 88, 44)
    for dy in order
        for dx in order {
            sum := 0, sq := 0, cross := 0, off := 0
            for i, want in b.px {
                r := (i - 1) // 24, c := Mod(i - 1, 24)
                v := NumGet(cap.bits, ((r * 4 + 10 + dy) * 88 + c * 3 + 9 + dx) * 4, "uint"), l := QLum(v)
                sum += l, sq += l * l, cross += l * b.dev[i]
                off += Abs((v >> 16 & 255) - (want >> 16 & 255)) + Abs((v >> 8 & 255) - (want >> 8 & 255)) + Abs((v & 255) - (want & 255))
            }
            n := b.px.Length, var := sq - sum * sum / n
            if (var > 1 && off / n / 3 < 40 && cross / (b.norm * Sqrt(var)) > 0.85)
                return true
        }
    return false
}

; During a game: the button turning up means it is over, even if I never saw how (they gave up, or time ran out).
; A button that is there all game long says nothing, so it has to have been gone first.
QueueWatch() {
    static was := "", since := 0
    if (!QueueOn || !Gm.play || !Gm.running || !QBtns.Length) {
        was := ""
        return
    }
    at := Gm.games "|" Gm.moves.Length "|" Gm.last
    if (at !== was || !Gm.played || PlayMode = "Manual")
        was := at, since := A_TickCount
    else if (StuckMins > 0 && A_TickCount - since > StuckMins * 60000) {
        Note("Auto queue: no move for " StuckMins " minutes, so I take it the game ended")
        was := "", Gm.stuck := true, Gm.over := true, Gm.running := false
        return
    }
    seen := false
    for b in QBtns
        if QueueSeen(b) {
            seen := true
            break
        }
    if !seen
        Gm.qFree := true, Gm.qHits := 0
    else if (Gm.qFree && Gm.played && ++Gm.qHits >= 6 && Gm.play)
        Note("Auto queue: the game ended"), Gm.over := true, Gm.running := false
}

; A new game on the board: everything at the start, or only white's first move made.
QueueFresh() {
    static after := ""
    raw := ReadPieces()
    if (raw = "")
        return false
    start := StartBoard()
    if (TurnRound(raw, false) == Letters(start) || TurnRound(raw, true) == Letters(start))
        return true
    if !IsObject(after) {
        after := Map(), after.CaseSense := "On"
        for m in StrSplit("a2a3 a2a4 b2b3 b2b4 c2c3 c2c4 d2d3 d2d4 e2e3 e2e4 f2f3 f2f4 g2g3 g2g4 h2h3 h2h4 b1a3 b1c3 g1f3 g1h3", " ")
            after[Letters(ApplyMove(start, m))] := 1
    }
    return after.Has(TurnRound(raw, true))
}

; Clicks through to the next game. True once a new board is there.
QueueNext(limit, msg) {
    t := A_TickCount, last := 0, lastAt := 0, seen := 0, seenAt := 0, fresh := 0
    for b in QBtns
        b.clicks := 0
    if (msg = "")
        Sleep 1200                                              ; time to read who won
    while (Gm.running && QueueOn && A_TickCount - t < limit) {
        now := 0
        Loop QBtns.Length {
            i := Mod(last + A_Index - 1, QBtns.Length) + 1
            if QueueSeen(QBtns[i]) {
                now := i
                break
            }
        }
        if (now != seen)
            seen := now, seenAt := A_TickCount
        if (now && now != last)
            fresh := 0
        else if !QueueFresh()
            fresh := 0
        else if !fresh
            fresh := A_TickCount
        else if (A_TickCount - fresh > (last ? 700 : 2000) && (last || !now)) {
            Note("Auto queue: new game"), Say("New game " Chr(0xB7) " game " Gm.games + 1)
            return true
        }
        if (now && !fresh && A_TickCount - seenAt > 500 && (now != last || A_TickCount - lastAt > 5000) && !GetKeyState("LButton", "P")) {
            b := QBtns[now]
            if (++b.clicks > 3) {
                Note("Auto queue: button " now " did nothing"), Say("Stopped: I clicked button " now " 3 times and nothing happened.")
                return false
            }
            Say("Auto queue: clicking button " now "...")
            Note("Auto queue: clicked button " now), QClick(b.x, b.y)
            last := now, lastAt := A_TickCount, limit := Max(limit, A_TickCount - t + 60000)
            Sleep 200
            QueueStepAside()
        } else if (msg = "" && A_TickCount - t > 6000 && !last && !now)
            Say("Auto queue: waiting for your Rematch button...")
        Sleep 150
    }
    if (Gm.running && QueueOn)
        Say(msg != "" ? msg : "Stopped: I can't find " (last ? "a new game" : "your Rematch button") ". Start one yourself, or press SET BUTTONS."), Note("Auto queue: gave up")
    return false
}

; The auto queue gave up: wait a while, then it may try again. A new game on the board ends the wait.
QueueWait() {
    t := A_TickCount
    if (StuckMins > 0 && Gm.running && QueueOn)
        Say("Auto queue: nothing yet. I try again in " StuckMins " minutes. " KeyText("Run") " = stop"), Note("Auto queue: trying again in " StuckMins " minutes")
    while (StuckMins > 0 && Gm.running && QueueOn && QBtns.Length) {
        if (A_TickCount - t > StuckMins * 60000 || QueueFresh())
            return true
        Sleep 1000
    }
    return false
}
; A mouse left on the board lifts or lights up a piece, so it goes just outside.
QueueStepAside() {
    MouseGetPos &x, &y
    if (x < Brd.x || x > Brd.x + Brd.w || y < Brd.y || y > Brd.y + Brd.h)
        return
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (x < l || x >= r || y < t || y >= b)
            continue
        if (Brd.x + Brd.w + 40 < r)
            MouseMove Brd.x + Brd.w + 40, y, 0
        else if (Brd.x - 40 > l)
            MouseMove Brd.x - 40, y, 0
    }
}

; ---------------------------------------------------------------- the game
LearnedMoves(key) {
    global Learned
    if !IsObject(Learned) {
        Learned := Map()
        try                                                     ; what it learned before it was closed
            Loop Parse FileRead(LearnFile, "UTF-8"), "`n", "`r" {
                p := StrSplit(A_LoopField, "|")
                if (p.Length = 3 && p[2] ~= "^[a-h][1-8][a-h][1-8][qrbn]?$")
                    LearnAdd(p[1], p[2], p[3] = "D")
            }
    }
    if !Learned.Has(key)
        Learned[key] := []
    return Learned[key]
}

HasValue(arr, v) {
    for x in arr
        if (x == v)
            return true
    return false
}

LearnFromGame() {
    if (Gm.moves.Length < 2 || !Gm.HasProp("start") || !LearnOn)
        return
    board := Gm.start, side := Gm.first
    for m in Gm.moves
        board := ApplyMove(board, m), side := side = "w" ? "b" : "w"
    Eng.Position(Gm.moves, Gm.fen), legal := Eng.Legal()
    res := legal.Length ? "*" : !KingInCheck(board, side) ? "1/2-1/2" : side = "w" ? "0-1" : "1-0"
    lg := Gm.HasProp("log") ? Gm.log : []
    how := DrawKind()
    if (how != "")
        LearnDraw(lg, how, BoardFen(board) " " side)
    else if lg.Length && (res = (Gm.my = "w" ? "0-1" : "1-0") || res = "*" && lg[lg.Length][3] <= -600) {
        k := 0, kMax := 1, drop := -99999
        Loop lg.Length {
            nxt := A_Index < lg.Length ? lg[A_Index + 1][3] : res != "*" ? -10000 : lg[A_Index][3]
            if (!k && lg[A_Index][3] > -300 && lg[A_Index][3] - nxt >= 100)
                k := A_Index
            if (lg[A_Index][3] - nxt > drop)
                drop := lg[A_Index][3] - nxt, kMax := A_Index
        }
        k := k ? k : kMax
        LearnKeep(lg[k][1], lg[k][2], false)
    }
}
LearnAdd(key, m, draw) {
    if HasValue(LearnedMoves(key), m)
        return false
    Learned[key].Push(m)
    if draw
        LearnedDraw[key " " m] := 1
    return true
}
LearnKeep(key, m, draw) {
    if !LearnAdd(key, m, draw)
        return
    try FileAppend(key "|" m "|" (draw ? "D" : "L") "`n", LearnFile, "UTF-8")
    Note("Learned from a " (draw ? "draw" : "loss") ": not " m " in " key)
}

; Is the game drawn on the board as it is now? The site ends it then, but only stalemate leaves no moves.
DrawKind() {
    board := Gm.start, side := Gm.first, quiet := 0, seen := Map(), k := Letters(board) side, seen[k] := 1
    for m in Gm.moves {
        quiet := board[Sq(SubStr(m, 3, 2)) + 1] != "." || board[Sq(SubStr(m, 1, 2)) + 1] = "p" ? 0 : quiet + 1
        board := ApplyMove(board, m), side := side = "w" ? "b" : "w", k := Letters(board) side, seen[k] := seen.Has(k) ? seen[k] + 1 : 1
    }
    left := RegExReplace(Letters(board), "[.Kk]")
    Eng.Position(Gm.moves, Gm.fen)
    if !Eng.Legal().Length
        return KingInCheck(board, side) ? "" : "stalemate"
    return seen[k] >= 3 ? "repeated" : quiet >= 100 ? "50 moves" : left = "" || left ~= "i)^[nb]$" ? "no pieces left" : ""
}
; Which move to blame for a draw: the one that gave a good position away. In an even game it's the last one
; before the position repeated, or the one that cost the most. A draw from a worse position is a good result.
LearnDraw(log, how, last) {
    lg := log.Clone()
    if (lg.Length && lg[lg.Length][1] == last)                  ; thought about after it was over
        lg.Pop()
    if !lg.Length
        return
    k := 0, kMax := lg.Length, drop := 0
    Loop lg.Length {
        d := lg[A_Index][3] - (A_Index < lg.Length ? lg[A_Index + 1][3] : 0)
        if (!k && lg[A_Index][3] >= 100 && d >= 100)
            k := A_Index
        if (d > drop)
            drop := d, kMax := A_Index
    }
    if (!k && lg[lg.Length][3] < -50)
        return
    k := k ? k : how = "repeated" ? lg.Length : kMax
    LearnKeep(lg[k][1], lg[k][2], true)
}
; The moves that are left when it leaves out what went wrong here before; empty = any. Something else is only
; played while it isn't much worse: a draw is better than a loss.
LearnAllowed(key, legal, &skip) {
    skip := [], bad := LearnedMoves(key), rest := ""
    if !bad.Length
        return ""
    for m in legal
        if !HasValue(bad, m)
            rest .= " " m
    rest := Trim(rest)
    if (rest = "")
        return ""
    top := Eng.Rate(100), other := Eng.Rate(100, rest), limit := LearnedDraw.Has(key " " top.m) ? 60 : 150
    if (HasValue(bad, top.m) && Min(top.val, 2000) - Min(other.val, 2000) > limit)
        return ""
    skip := bad
    return rest
}

PlayGame() {
    played := false
    if IsObject(Gm.resume)
        played := ResumeGame()
    else
        Gm.roll := "", Gm.rollAt := -1, SetupGame(), Gm.clock := ""
    Gm.openAs := "", GameStyle(), ClockNew(Gm.clock), Gm.clock := "", Gm.ahead := "", Gm.noPre := false
    Gm.last := "", Gm.mine := "", Gm.theirs := "", Gm.played := played, Gm.rated := "", Gm.fxN := Gm.moves.Length, Gm.talk := "", Gm.result := "", Gm.gain := 0
    UiBoard(), UiMoves(), UiInfo()
    Say((PlayMode = "Manual" ? "You are " : "Playing ") (Gm.my = "w" ? "white" : "black") ". " KeyText("Run") " = stop")
    while Gm.running {
        Gm.busy := false
        Eng.Position(Gm.moves, Gm.fen)
        legal := Eng.Legal()
        if !legal.Length {
            res := !KingInCheck(Gm.board, Turn()) ? "Draws" : Turn() = Gm.my ? "Losses" : "Wins"
            if Gm.played                                        ; not when I was started on a finished board
                AddResult(res), GameEnded(res), Note("Game over: " res)
            Say((res = "Wins" ? "Checkmate, you won!" : res = "Losses" ? "Checkmate, you lost." : "Stalemate, it's a draw.") " " KeyText("Run") " for a new game.")
            return
        }
        if (Turn() = Gm.my) {
            Say("Thinking..."), ClockGo()
            logged := false, key := BoardFen(Gm.board) " " Gm.my, avoid := [], allowed := ""
            if LearnOn {
                allowed := LearnAllowed(key, legal, &avoid)
                if (allowed != "")
                    Say("Thinking... (not playing " UiMoveText(avoid[1]) (avoid.Length > 1 ? " and " avoid.Length - 1 " more" : "") " - it " (LearnedDraw.Has(key " " avoid[1]) ? "drew" : "lost") " here before)")
            }
            if (legal.Length = 1) {
                best := legal[1], Gm.ahead := ""
                Say("Only one legal move")
                Sleep 150
            } else {
                full := Random(Min(ThinkMin, ThinkMax), Max(ThinkMin, ThinkMax)), quick := QuickNow(), a := Gm.ahead, Gm.ahead := ""
                best := StyleMove(ClockThink(quick ? Min(full, 150) : full), Trim(allowed), legal)
                if (quick && IsObject(a) && full > 150 && best != "" && GameStyle() = "Normal" && !Eng.mate && !a.mate && Eng.score < a.score - 80)
                    best := StyleMove(ClockThink(full), Trim(allowed), legal)       ; not as good as it looked: take the time after all
                if (best != "")
                    logged := true, Gm.log.Push([key, best, Eng.mate ? (Eng.score > 0 ? 10000 : -10000) : Eng.score])
                quiet := PlayMode = "Manual" && HintMode != 2   ; don't give the move away
                UiShow(Eng.score, Eng.mate, Eng.depth, quiet ? "" : best, !quiet && Eng.pv.Length >= 2 ? Eng.pv[2] : "")
            }
            if (best = "") {
                Say("Game over. " KeyText("Run") " for a new game.")
                return
            }
            if !Gm.running
                return
            if (PlayMode = "Manual") {
                did := WaitForMe(legal, best)
                if !Gm.running
                    return
                if !IsObject(did) {                             ; switched to automatic, or lost track
                    if logged
                        Gm.log.Pop()
                    if (did = "resync")
                        Resync()
                    continue
                }
                if logged
                    Gm.log[Gm.log.Length][2] := did[1]
                RateMove(did[1], legal)
                Note("You played " did[1] (Gm.rated = "" ? "" : " - " Gm.rated) (did[1] = best ? "" : " (I said " best ")") (did.Length > 1 ? ", they played " did[2] : ""))
                for m in did
                    Gm.board := ApplyMove(Gm.board, m), Gm.moves.Push(m), Gm.last := m
                Gm.played := true
                UiBoard(), UiMoves(), UiInfo(), MoveFx()
                continue
            }
            before := Look(Gm.board), next := ApplyMove(Gm.board, best)
            if (Gm.shape && !WaitForGrid(before, 1500)) {       ; never click while the camera is moving
                if !Gm.running
                    return
                Resync()
                continue
            }
            if (PlayMode = "Manual") {                          ; switched at the last moment
                if logged
                    Gm.log.Pop()
                continue
            }
            Gm.busy := true                                     ; no swapping to a new version until this move is written down
            PlayMove(best)
            reply := WaitForMine(best, next)
            if (reply = "no" && Fits(ReadStable(), before)) {
                PlayMove(best)
                reply := WaitForMine(best, next)
            }
            ClockStop(reply != "no")
            if !Gm.running
                return
            if (reply = "no") {
                if (Gm.shape && !Fits(ReadStable(), before)) {
                    Note("I tried " best " and the board shows something else")
                    Resync()
                    continue
                }
                if !Gm.shape
                    throw Error("my move " best " didn't show on the board")
                Gm.busy := false
                Note("My move " best " did not go in, waiting for the board to change")
                Say("My move didn't go in. Is it their turn? Waiting for the board to change...")
                while Gm.running {
                    gr := ReadStable()
                    if (gr != "" && !Fits(gr, before))
                        break
                    Sleep 100
                }
                if Gm.running
                    Resync()
                continue
            }
            Note("I played " best (GameStyle() != "Normal" ? " (" StyleName(GameStyle()) ")" : "") (reply != "" ? ", they played " reply : ""))
            Gm.board := next, Gm.moves.Push(best), Gm.last := best, Gm.played := true
            if (reply != "")                                    ; they answered before the animation ended
                Gm.board := ApplyMove(Gm.board, reply), Gm.moves.Push(reply), Gm.last := reply
            UiBoard(), UiMoves(), UiInfo(), MoveFx()
            Say("Played " UiMoveText(best) ". Waiting for the computer...")
        } else {
            if (Gm.rated != "") {
                Say(Gm.rated)
                if IsObject(Ui) && Ui.shown
                    UiStatus(Gm.rated, Gm.rateCol)
                Gm.rated := ""
            } else
                Say("Waiting for the computer...")
            Eng.Ponder()
            try m := WaitForOpponent(legal)
            finally Eng.StopPonder()
            Gm.ahead := Eng.pv.Length ? {m: Eng.pv[1], depth: Eng.depth, score: -Eng.score, mate: Eng.mate} : ""
            if (!IsObject(m) && m = "")
                return
            if (!IsObject(m) && m = "resync") {
                Resync()
                continue
            }
            did := IsObject(m) ? m : [m]
            if (IsObject(Gm.ahead) && !(did.Length = 1 && did[1] = Gm.ahead.m && Gm.ahead.depth >= 16))
                Gm.ahead := ""                                  ; not the move I was ready for
            Note("They played " did[1] (did.Length > 1 ? ", you played " did[2] : ""))
            for m in did
                Gm.board := ApplyMove(Gm.board, m), Gm.moves.Push(m), Gm.last := m
            Gm.played := true
            UiBoard(), UiMoves(), UiInfo(), MoveFx()
        }
    }
}

SetupGame() {
    Say("Reading the board...")
    Gm.marks := Map(), Gm.fen := "", Gm.first := "w", Gm.moves := [], Gm.start := StartBoard(), Gm.log := []
    Gm.bgSet := "", Gm.shape := true
    raw := WaitForClear(5000, 300)
    if (Gm.running && FixMark())
        raw := WaitForClear(5000, 300)
    if (raw != "") {
        SetupShapes(raw)
        return
    }
    if !Gm.running
        return
    if (Gm.found >= 4)
        throw Error("I " (InStr(Gm.why, "can't") ? "" : "think ") (Gm.why = "" ? "the board keeps moving" : Gm.why) ". Move the mouse off the board and press " KeyText("Run") " again.")
    Gm.shape := false                                           ; not pieces I know: learn the look the old way
    f := ReadFeatures(true)
    if Calibrate(f) {
        raw := Classify(f)
        start := StartBoard(), sg := ColorGrid(start)
        w := Diffs(ToGrid(raw, false), sg), bl := Diffs(ToGrid(raw, true), sg)
        found := ""
        if (w && bl) {
            Eng.Position([])
            for m in Eng.Legal()
                if (Diffs(ToGrid(raw, true), ColorGrid(ApplyMove(start, m))) = 0)
                    found := m
        }
        mode := found != "" ? "b" : (w <= 2 && w <= bl) ? "w" : bl <= 2 ? "b" : ""
        if (mode != "") {
            Gm.my := mode, Gm.flip := mode = "b", Gm.board := start
            if (found != "")
                Gm.board := ApplyMove(start, found), Gm.moves.Push(found)
            SaveLook(f, Gm.board)
            return
        }
    }
    if !LoadLook() {
        throw Error("this isn't the start position. Play one game from the start first, so I learn`n"
            . "what your board and pieces look like - after that " KeyText("Run") " works in the middle of a game too.")
    }
    f := ReadFeatures(true)
    ReadMidGame(f, Classify(f))
}

; ---- reading by shape: the board's colours can change mid-game, the pieces don't
SetupShapes(raw) {
    start := StartBoard()
    for flip in [false, true] {
        seen := TurnRound(raw, flip)
        if (seen == Letters(start)) {
            Gm.my := flip ? "b" : "w", Gm.flip := flip, Gm.board := start
            return
        }
        if flip {
            Eng.Position([])
            for m in Eng.Legal()
                if (seen == Letters(ApplyMove(start, m))) {
                    Gm.my := "b", Gm.flip := true, Gm.board := ApplyMove(start, m), Gm.moves.Push(m), Gm.last := m
                    return
                }
        }
    }
    ShapesMidGame(raw)
}

; Starts from any position. It has to guess that it's my turn, because a picture doesn't say.
ShapesMidGame(raw) {
    wr := 0, wn := 0, br := 0, bn := 0, wk := 0, bk := 0
    Loop 64 {
        p := SubStr(raw, A_Index, 1), row := (A_Index - 1) // 8
        if (p == "P")
            wr += row, wn++
        else if (p == "p")
            br += row, bn++
        else if (p == "K")
            wk := row
        else if (p == "k")
            bk := row
    }
    StartFrom(StrSplit(TurnRound(raw, (wn && bn) ? wr / wn < br / bn : wk < bk)), (wn && bn) ? wr / wn < br / bn : wk < bk)
}

StartFrom(board, flip) {
    why := BadPosition(board, flip ? "b" : "w")
    if (why != "")
        throw Error("the board didn't read right (" why "). Check the board mark (" KeyText("Mark") ").")
    Gm.my := flip ? "b" : "w", Gm.flip := flip, Gm.board := board, Gm.start := board
    ; if they are in check it can only be their move; otherwise I take it to be mine
    Gm.first := KingInCheck(board, flip ? "w" : "b") ? (flip ? "w" : "b") : Gm.my
    Gm.moves := [], Gm.log := [], Gm.marks := Map()
    cas := (board[5] == "K" && board[8] == "R" ? "K" : "") (board[5] == "K" && board[1] == "R" ? "Q" : "")
        . (board[61] == "k" && board[64] == "r" ? "k" : "") (board[61] == "k" && board[57] == "r" ? "q" : "")
    Gm.fen := BoardFen(board) " " Gm.first " " (cas = "" ? "-" : cas) " - 0 1"
    Note("Reading from " Gm.fen)
}

; Lost track: read the whole board again and carry on from there.
Resync() {
    ClockStop(), Gm.ahead := ""
    Note("Lost track. I had " BoardFen(Gm.board) " and saw " ReadPieces() " " Gm.why)
    SavePicture("lost track"), Say("Lost track - reading the board again...")
    was := 0, now := 0
    for p in Gm.board
        was += p != "."
    raw := WaitForClear(20000, 1200, true)
    if !Gm.running
        return
    if (raw = "")
        throw Error("I can't see the board clearly - close any popup over it, or check the board mark (" KeyText("Mark") ")")
    board := StrSplit(TurnRound(raw, Gm.flip))
    for i, p in board
        if (p = "?") {                                          ; covered: most likely still the same piece, if the colour fits
            guess := Gm.hunch.Has(GuessAt(i)) ? Gm.hunch[GuessAt(i)] : "", old := Gm.board[i]
            board[i] := guess = "" || guess = "k" || old != "." && IsUpper(old) = IsUpper(guess) ? old : guess
            Note("Covered square " Chr(97 + Mod(i - 1, 8)) ((i - 1) // 8 + 1) ": I take it to be " board[i])
        }
    for p in board
        now += p != "."
    if (now > was || PlayMode != "Manual" && now < was - 3)
        throw Error("this looks like a different game. " KeyText("Run") " to start again.")
    StartFrom(board, Gm.flip)
    UiBoard(), UiMoves(), UiInfo()
}

; The board as soon as it has stood still and clear for that long; empty if it never does.
WaitForClear(ms, still, loose := false) {
    t := A_TickCount, last := "", since := 0, known := 0
    while (Gm.running && A_TickCount - t < ms) {
        if Held() {
            last := "", t := A_TickCount
            Sleep 60
            continue
        }
        raw := ReadPieces(loose), known := Max(known, Gm.found)
        if (raw = "" || raw !== last)
            last := raw, since := A_TickCount
        else if (A_TickCount - since >= still)
            return raw
        Sleep 60
    }
    Gm.found := known
    return ""
}

; After my move: "" = it's on the board, a move = it is and they already replied, "no" = it didn't happen.
WaitForMine(best, next) {
    if !Gm.shape
        return WaitForGrid(Look(next), 2500) ? "" : "no"
    before := Look(Gm.board), want := Look(next), clear := A_TickCount, legal := "", t0 := A_TickCount, ends := KingInCheck(next, Gm.my = "w" ? "b" : "w")
    if ends
        played := Gm.moves.Clone(), played.Push(best), Eng.Position(played, Gm.fen), ends := !Eng.Legal().Length
    while Gm.running {
        gr := ReadStable()
        a := gr = "" ? 99 : Miss(gr, want), b := gr = "" ? 99 : Miss(gr, before)
        if (a < 99 && a < b)
            return ""
        if (gr = "" && ends && A_TickCount - t0 > 3000)
            return ""
        if (gr = "" || a < 99 && a = b)
            clear := A_TickCount                                ; an animation is on: keep waiting
        else if (b = 99) {
            if !IsObject(legal) {
                played := Gm.moves.Clone(), played.Push(best)
                Eng.Position(played, Gm.fen), legal := Eng.Legal()
            }
            m := MatchMove(next, legal, gr)
            if (m != "")
                return m
        }
        if (A_TickCount - clear > 2500)
            return "no"
        Sleep 60
    }
    return "no"
}

Letters(board) {
    s := ""
    for p in board
        s .= p
    return s
}

; How many pieces of this board I can't see. 99 = it's a different board. A "?" fits anything, and a square
; that looks empty may hold a piece under an effect. Pieces don't vanish, but they never appear from nowhere.
Miss(seen, want) {
    if (seen == want)
        return 0
    if (!Gm.shape || StrLen(seen) != StrLen(want))
        return 99
    n := 0
    Loop Parse seen {
        w := SubStr(want, A_Index, 1)
        if (A_LoopField == w || A_LoopField = "?")
            continue
        if (A_LoopField != "." || ++n > 2)
            return 99
    }
    return n
}

Fits(seen, want) => Miss(seen, want) < 99

; Keeps a half-size picture of just the board, 12 at most, so a problem can be looked at later.
SavePicture(why) {
    static last := 0
    if (last && A_TickCount - last < 15000)
        return
    last := A_TickCount, dir := A_ScriptDir "\Chess Trouble"
    try {
        DirCreate dir
        names := ""
        Loop Files dir "\*.bmp"
            names .= A_LoopFileName "`n"
        list := StrSplit(Sort(Trim(names, "`n")), "`n")
        while (list.Length > 11)
            FileDelete dir "\" list.RemoveAt(1)
        cap := Grab(Brd.x, Brd.y, Brd.w, Brd.h), w := cap.w // 2, h := cap.h // 2, out := Buffer(54 + w * h * 4, 0)
        NumPut("ushort", 0x4D42, "uint", out.Size, "uint", 0, "uint", 54, out), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, out, 14)
        Loop h {
            y := A_Index - 1, from := cap.bits + y * 2 * cap.w * 4, to := out.Ptr + 54 + y * w * 4
            Loop w
                NumPut("uint", NumGet(from + (A_Index - 1) * 8, "uint"), to + (A_Index - 1) * 4)
        }
        f := FileOpen(dir "\" FormatTime(, "MMdd-HHmmss") ".bmp", "w"), f.RawWrite(out), f.Close()
        Note("Picture saved: " why)
    }
}
Look(board) => Gm.shape ? Letters(board) : ColorGrid(board)

; Screen order (top-left first) to a1..h8.
TurnRound(raw, flip) => ToGrid(raw, flip)

; All 64 squares from the top left, or empty if something is covering the board.
; Loose: up to 3 squares it can't make out come back as "?" instead.
; All: never gives up, every square it can't make out comes back as "?".
; Sites have more than one set of pieces, and white and black can each wear another one. A reading that failed
; or fits badly means it may be another set: look which one fits best, then read again.
ReadPieces(loose := false, all := false) {
    static last := 0
    raw := ReadSet(loose, all)
    if (all || raw != "" && Gm.fit >= 0.74 || A_TickCount - last < 700)
        return raw
    was := [Gm.why, Gm.found, Gm.guess, Gm.hunch, Gm.fit], new := PickPieces(), last := A_TickCount
    if new
        return (last := 0, ReadSet(loose, all))
    Gm.why := was[1], Gm.found := was[2], Gm.guess := was[3], Gm.hunch := was[4], Gm.fit := was[5]
    return raw
}

; true = it changed to another set
PickPieces() {
    global PieceSet
    old := PieceSet, best := [0, 0], pick := [old[1], old[2]]
    Loop PieceSets().Length {
        n := A_Index, PieceSet := [n, n], ReadSet(false, true)
        for i, f in Gm.fits
            if (f > best[i] + (old[i] = n ? -0.03 : 0.03))
                best[i] := f, pick[i] := n
    }
    for i in [1, 2]
        if (best[i] < 0.66)
            pick[i] := old[i]
    PieceSet := pick
    if (pick[1] = old[1] && pick[2] = old[2])
        return false
    Note("Other pieces: white set " pick[1] ", black set " pick[2])
    return true
}

ReadSet(loose := false, all := false) {
    static side := 24, kind := Buffer(577, 0)
    cap := Grab(Brd.x, Brd.y, Brd.w, Brd.h), shapes := PieceShapes()
    sw := Brd.w / 8, sh := Brd.h / 8, bits := cap.bits, k := kind.Ptr, out := "", kings := 0
    static seen := Buffer(577 * 4, 0)
    hard := 0, Gm.why := "", ps := seen.Ptr, odd := 0, Gm.found := 0, Gm.guess := Map(), Gm.hunch := Map(), Gm.fit := 0, Gm.fits := [0, 0], fitN := [0, 0]
    xs := []
    Loop side
        xs.Push(0.04 + 0.92 * (A_Index - 0.5) / side)
    Loop 64 {
        cx := Mod(A_Index - 1, 8), cy := (A_Index - 1) // 8, light := 0, dark := 0, at := 0, cols := [], sr := 0, sg := 0, sb := 0
        for v in xs
            cols.Push(Floor(sw * (cx + v)) * 4)
        for v in xs {
            row := bits + Floor(sh * (cy + v)) * cap.w * 4
            for x in cols {
                q := NumGet(row + x, "uint"), r := q >> 16 & 255, g := q >> 8 & 255, b := q & 255, at++, c := 0, sr += r, sg += g, sb += b, NumPut("uint", q, ps, at * 4)
                if (Abs(r - g) <= 16 && Abs(g - b) <= 16 && Abs(r - b) <= 16) {
                    if (r >= 215 && g >= 215 && b >= 215)
                        c := 1, light++
                    else if (r <= 112 && g <= 112 && b <= 112 && r >= 58 && g >= 58 && b >= 58)
                        c := 2, dark++
                }
                NumPut("uchar", c, k, at)
            }
        }
        if (dark >= 40)
            dark -= ClearEdge(k, side, 2, ps, bits, cap.w, sw, sh, cx, cy)
        if (light >= 40)
            light -= ClearEdge(k, side, 1, ps, bits, cap.w, sw, sh, cx, cy)
        best := 0, run := 0, who := "."
        for p, dots in shapes {
            c := IsUpper(p) ? 1 : 2, n := c = 1 ? light : dark
            if (n < 40)
                continue
            hit := 0
            for d in dots
                hit += NumGet(k, d, "uchar") = c
            fit := hit / (dots.Length + n - hit)
            if (fit > best)
                run := best, best := fit, who := p
            else if (fit > run)
                run := fit
        }
        if (best > 0.38)
            i := IsUpper(who) ? 1 : 2, Gm.fits[i] += best, fitN[i]++
        if (best >= 0.48 && best - run >= 0.08)                 ; partly covered, but nothing else comes close
            best := 1
        if (best < 0.6) {
            two := SecondLook(ps, sr, sg, sb, shapes)
            unsure := two = "?", two := unsure ? "" : two
            if (two = "") {
                two := ThirdLook(k, ps, side, shapes, &near)
                if (two != "")
                    hard--                                      ; sure enough not to count as a fog
                else if (near != "" || who != ".")
                    Gm.hunch[A_Index] := near != "" ? near : who
            }
            if (two = "" && loose && Gm.board.Length = 64) {    ; I know a piece was here: look harder for that one
                due := Gm.board[(Gm.flip ? cy : 7 - cy) * 8 + (Gm.flip ? 7 - cx : cx) + 1]
                if (due != "." && (who == due && best >= 0.3 || SecondLook(ps, sr, sg, sb, shapes, due) == due))
                    two := due, hard--, Gm.guess[A_Index] := 1
            }
            if (two != "") {                                    ; a glow or an arrow over the piece
                best := 1, who := two
                if (++hard > 5 && !all) {
                    Gm.why := "the board is moving or covered"
                    return ""
                }
            } else if ((best > 0.38 || unsure) && (all || loose && odd < 3)) {
                odd++, out .= "?"
                Gm.why := "can't make out column " cx + 1 ", row " cy + 1 " from the top left"
                continue
            } else if (best > 0.38 || unsure) {
                Gm.why := "can't make out column " cx + 1 ", row " cy + 1 " from the top left"
                return ""
            }
        }
        out .= best >= 0.6 ? who : "."
        if (best >= 0.6)
            Gm.found++, kings += who == "K" ? 1 : who == "k" ? 100 : 0
    }
    if (fitN[1] + fitN[2])
        Gm.fit := (Gm.fits[1] + Gm.fits[2]) / (fitN[1] + fitN[2])
    for i in [1, 2]
        Gm.fits[i] := fitN[i] ? Gm.fits[i] / fitN[i] : 0
    if all
        return out
    known := 0
    for p in Gm.board
        known += p != "."
    fine := kings = 101 || (odd || loose = 2 && known && Gm.found >= known - 3) && (kings = 1 || kings = 100)    ; one king may be the covered square
    if !fine
        Gm.why := "can't see both kings"
    return fine ? out : ""
}

; For pieces that are dressed up or tinted: a queen's crown hides the middle of her head, a glow turns white
; into cream or orange. Compares without the part a crown covers, and takes nearly white for white.
; near = the best guess when it isn't sure.
ThirdLook(k, ps, side, shapes, &near) {
    static pale := Buffer(577, 0), skip := ""
    if !IsObject(skip) {
        skip := Map()
        Loop side * side {
            x := Mod(A_Index - 1, side), y := (A_Index - 1) // side
            if (y <= 10 && x >= 5 && x <= 18 || y >= 13 && y <= 16 && x >= 10 && x <= 13)
                skip[A_Index] := 1
        }
    }
    near := "", whites := 0, darks := 0, whitesOff := 0, darksOff := 0
    Loop side * side {
        q := NumGet(ps, A_Index * 4, "uint"), on := (q >> 16 & 255) >= 195 && (q >> 8 & 255) >= 195 && (q & 255) >= 195
        NumPut("uchar", on, pale, A_Index)
        if on
            whites++, whitesOff += skip.Has(A_Index)
        if (NumGet(k, A_Index, "uchar") = 2)
            darks++, darksOff += skip.Has(A_Index)
    }
    if (whites < 60 && darks < 60)
        return ""
    whole := 0, wholeRun := 0, wholeWho := "", part := 0, partRun := 0, partWho := ""
    for p, dots in shapes {
        up := IsUpper(p), hit := 0, hitOff := 0, off := 0, n := up ? whites : darks
        if (n < 60)
            continue
        for d in dots {
            on := up ? NumGet(pale, d, "uchar") : NumGet(k, d, "uchar") = 2, hit += on
            if skip.Has(d)
                off++, hitOff += on
        }
        fit := hit / (dots.Length + n - hit), some := hit - hitOff
        fit2 := some / (dots.Length - off + n - (up ? whitesOff : darksOff) - some)
        if (fit > whole)
            wholeRun := whole, whole := fit, wholeWho := p
        else
            wholeRun := Max(wholeRun, fit)
        if (fit2 > part)
            partRun := part, part := fit2, partWho := p
        else
            partRun := Max(partRun, fit2)
    }
    Gm.third := wholeWho " " Round(whole, 2) "/" Round(wholeRun, 2) " crown " partWho " " Round(part, 2) "/" Round(partRun, 2)
    if (whole >= 0.62 && whole - wholeRun >= 0.06)
        return wholeWho
    if (partWho = "q" && part >= 0.55 && part - partRun >= 0.05 || part >= 0.62 && part - partRun >= 0.1)
        return partWho
    near := part > whole && partWho = "q" ? partWho : whole >= 0.3 ? wholeWho : ""
    return ""
}

; Some boards have squares as grey as the black pieces (or as white as the white ones). If that colour runs
; along a good part of a square's edge it is the board: everything it reaches from the edge goes. Pieces have
; a nearly black line all round, so they stay. The line is thin, so this looks three times as closely.
; Gives how many dots it took away.
ClearEdge(k, side, c, ps, bits, wide, sw, sh, cx, cy) {
    static map := Buffer(74 * 74)
    ring := 0
    Loop side {
        i := A_Index - 1
        for at in [i + 1, (side - 1) * side + i + 1, i * side + 1, i * side + side]
            ring += NumGet(k, at, "uchar") = c
    }
    if (ring < side)
        return 0
    other := 0, lim := c = 2 ? 48 : 112
    Loop side * side                                            ; nearly black dots: the line round a piece
        q := NumGet(ps, A_Index * 4, "uint"), other += (q >> 16 & 255) <= lim && (q >> 8 & 255) <= lim && (q & 255) <= lim
    m := map.Ptr, n := side * 3, row := n + 2, gone := 0
    DllCall("RtlZeroMemory", "ptr", m, "uptr", 74 * 74)
    if (other >= 12) {                                          ; an outline: something stands on this square
        xs := []
        Loop n
            xs.Push(Floor(sw * (cx + 0.04 + 0.92 * (A_Index - 0.5) / n)) * 4)
        Loop n {
            from := bits + Floor(sh * (cy + 0.04 + 0.92 * (A_Index - 0.5) / n)) * wide * 4, to := m + A_Index * row
            for x in xs {
                q := NumGet(from + x, "uint")
                if (c = 2 ? ((q >> 16 & 255) > 48 || (q >> 8 & 255) > 48 || (q & 255) > 48) && (q >> 16 & 255) < 135 && (q >> 8 & 255) < 135 && (q & 255) < 135 : (q >> 16 & 255) > 170 && (q >> 8 & 255) > 170 && (q & 255) > 170)
                    NumPut("uchar", 1, to + A_Index)
            }
        }
        todo := []
        Loop n
            todo.Push(m + row + A_Index, m + n * row + A_Index, m + A_Index * row + 1, m + A_Index * row + n)
        while todo.Length {
            at := todo.Pop()
            if (NumGet(at, "uchar") != 1)
                continue
            while (NumGet(at - 1, "uchar") = 1)
                at--
            up := false, down := false
            while (NumGet(at, "uchar") = 1) {
                NumPut("uchar", 2, at)
                if (NumGet(at - row, "uchar") != 1)
                    up := false
                else if !up
                    up := true, todo.Push(at - row)
                if (NumGet(at + row, "uchar") != 1)
                    down := false
                else if !down
                    down := true, todo.Push(at + row)
                at++
            }
        }
    }
    Loop side * side
        if (NumGet(k, A_Index, "uchar") = c && (other < 12 || NumGet(m + ((A_Index - 1) // side * 3 + 2) * row + Mod(A_Index - 1, side) * 3 + 2, "uchar") = 2))
            NumPut("uchar", 0, k, A_Index), gone++
    return gone
}

; For a square whose colours are off: does some piece shape split it into two clearly different colours?
SecondLook(ps, sr, sg, sb, shapes, only := "") {
    top := only = "" ? 0.66 : 0.5, who := "", shape := ""
    for p, dots in shapes {
        if (only != "" && p !== only)
            continue
        n := dots.Length, r := 0, g := 0, b := 0
        for d in dots
            q := NumGet(ps, d * 4, "uint"), r += q >> 16 & 255, g += q >> 8 & 255, b += q & 255
        o := 576 - n, ro := (sr - r) / o, go := (sg - g) / o, bo := (sb - b) / o, r /= n, g /= n, b /= n
        dr := r - ro, dg := g - go, db := b - bo
        if (dr * dr + dg * dg + db * db < (only = "" ? 2500 : 900))
            continue
        ; a strong glow can make white look dark, so the colour has to be plain to see
        lum := 0.299 * r + 0.587 * g + 0.114 * b, up := lum > 0.299 * ro + 0.587 * go + 0.114 * bo
        plain := only != "" || (IsUpper(p) ? up && lum > 150 : lum < (up ? 112 : 150))
        cut := (dr * (r + ro) + dg * (g + go) + db * (b + bo)) / 2, all := 0, hit := 0
        Loop 576
            q := NumGet(ps, A_Index * 4, "uint"), all += (q >> 16 & 255) * dr + (q >> 8 & 255) * dg + (q & 255) * db > cut
        for d in dots
            q := NumGet(ps, d * 4, "uint"), hit += (q >> 16 & 255) * dr + (q >> 8 & 255) * dg + (q & 255) * db > cut
        fit := hit / (n + all - hit)
        if (fit > top && plain)
            top := fit, who := p
        else if (fit > 0.66)
            shape := "?"
    }
    return who = "" ? shape : who
}

; What happened, kept in "Chess Log.txt" so a misread can be looked into. Starts over when it gets big.
Note(msg) {
    f := A_ScriptDir "\Chess Log.txt"
    try {
        if (FileExist(f) && FileGetSize(f) > 300000)
            FileDelete f
        FileAppend FormatTime(, "HH:mm:ss") "  " msg "`n", f, "UTF-8"
    }
}

; the shapes for the sets that white and black wear now
PieceShapes() {
    static made := Map()
    key := PieceSet[1] " " PieceSet[2]
    if !made.Has(key) {
        out := Map(), sets := PieceSets()
        for p in StrSplit("RNBQKPrnbqkp")
            out[p] := sets[PieceSet[IsUpper(p) ? 1 : 2]][p]
        made[key] := out
    }
    return made[key]
}

PieceSets() {
    static sets := ""
    if IsObject(sets)
        return sets
    sets := []
    for one in [
        [["R", "000000000000000000000000011880031880033C8003FF8001FF0000000000F00000FC0000FC0000FE0001FE0001FE0001FE0001FE0001FF8007FFE007FFE007FFE0000000000000"],
         ["N", "00000000000000400000600000F80001FE0001BF00033F8003FF8007F7800FE7800FC7801E0F800E0F80003F00007E0000FE0000FC0000FFC003FFE003FFF003FFF0000000000000"],
         ["B", "00000000000000300000300000100000200000620000C20001C30001C70003C70003C70003C70003FF0003FF0001FE0001FC0000F00001FF8007FFC007FFE007FFE0000000000000"],
         ["Q", "00000000000000C30001C70001C60000820000420038463838E63818E6300CFF2006FF6007FFC007FF8003FF0003FF0001FE0001F80001FF8007FFE007FFE007FFE0000000000000"],
         ["K", "000000000000001800007E00007E0000180000180007FBE01FFFF01FFFF81C3C781C3C381C3C381E3C700F3CE007FFC003FF8003FF0001FF8007FFE007FFE007FFE0000000000000"],
         ["P", "000000000000000000000000000000001800003C00007C00007C00007C00003800003C0000FC00000000002000003000007800007C0001FF0003FFC003FFC003FFC0000000000000"],
         ["r", "0000000000000000000000000118000118C001FFC001FFC001FF8000000000FF0000FF0000FF0000FF0001FF8001FF8001FF8001C38000000007FFE007FFE007FFE0000000000000"],
         ["n", "00000000000000400000A00000780000FE0001BF8001FF8003FFC003FFC007EFE01FCFE01E0FE0061FE0003FE0007FE000FFC000C1C000000003FFE003FFF003FFF0000000000000"],
         ["b", "00000000000000180000780000100000300000630000630000E70001E78001C78001C78001C78003FF8003FF8001FF8003FF0000820000000007FFE007FFE007FFE0000000000000"],
         ["q", "00000000000000410000E38001E78000C30008C6081CE6183CE73C1CE7780CFF7006FFE007FFE007FFC003FFC003FFC001FF8001FF8000000007FFC007FFE007FFE00FFFF0000000"],
         ["k", "000000000000001800003E00003E0000180000180007FFF00FFFF81FFFF81DBD3C3C3C3C1C3C381E3CF80F3CF007FFE003FFC001C38000000007FFE007FFE007FFE0000000000000"],
         ["p", "000000000000000000000000000000000800007C00007E00007E00007E00003C0000FD0000FF00001800003C00003C00003E00007F00007F8001FFC003FFC003FFC0000000000000"]],
        [["R", "000000000000000000000000019CC0039CC001FFC001FF8001FF00000000007C00007E00007E0000FE0000FE0000FE0000FF0000FF0001FF0003FF8007FFC007FFC0000000000000"],
         ["N", "00000000000000000000100000180000FC00007F0000FF8001FFC001DFE003FFE007FFF007FDF00FF9F007C3F00707F0000FF0001FE0003FE0007FC000FFC001FF80000000000000"],
         ["B", "000000000000000000001800001800001800003E00007C0000F80000F80001F00001F10001FB0001FF0001FF0001FE0000FE0000FC0000000000FE0003FF0003FF00000000000000"],
         ["Q", "00000000000000000000E38000C30000C3001841181C43181863180C670006672007776007FFE003FFC003FFC003FFC0007E0000000001FF8001FF8001FF8001FF00000000000000"],
         ["K", "000000000000000800000800007F0000080000080000080000000003FF8007FFC007FFC007FF8007FF8003FF8003FF8001FF0001FF0000FE0001FF8003FFC003FFC0000000000000"],
         ["P", "000000000000000000000000000000000000001C00003E00007E00007E00007C00003800003E0000FF00001000001000003800003C00007E0001FF0003FF8003FFC0000000000000"],
         ["r", "000000000000000000000000029CC001DEC003FFC001FF8001FF00000000007C00007E00007E00007E0000FE0000FE0000FF0000C30000FF8003FF8003FFC007FFC0000000000000"],
         ["n", "000000000000000000001000001800007C00007E0000FF8000CFC001DFE003FFE003FFF007FDF00FF1F00781F00703F00007F0000FE0001FE0007FC000FFC000FF80000000000000"],
         ["b", "000000000000000000000800001800000C00001E00003C0000780000F80000F00001F00001F90001FF0001FF0001FE0000FE00007800000000007E0001FF0003FF80000000000000"],
         ["q", "00000000000000420000E38000C3000000000C41181C611808630804630006772007776003FFE003FFC003FFC003FFC000000001000001FF8001FF8000FF8001FF00000000000000"],
         ["k", "000000000000000800000800007F0000080000080000000000410001FF8007FFC007FFC007FF8003FF8003FF8003FF8001FF0001FF0000000000FF8003FFC003FFC0000000000000"],
         ["p", "000000000000000000000000000000000000001E00003E00007E00007E00007C00003000003F00007F00000000001800001800003E00007E0000FF0001FF8003FFC0000000000000"]]
    ] {
        out := Map()
        for x in one
            out[x[1]] := ShapeDots(x[2])
        sets.Push(out)
    }
    return sets
}

ShapeDots(hex) {
    dots := []
    Loop Parse hex {
        v := Integer("0x" A_LoopField), i := (A_Index - 1) * 4
        for n, bit in [8, 4, 2, 1]
            if (v & bit)
                dots.Push(i + n)
    }
    return dots
}

ReadMidGame(f, raw) {
    letters := [], alt := [], kingAt := Map("K", 0, "k", 0), kingSc := Map("K", -1, "k", -1)
    Loop 64 {
        c := SubStr(raw, A_Index, 1), best := ".", most := -1, other := ".", mostO := -1, ks := -1
        if (c != ".") {
            m := f[A_Index].mask
            for tp in Gm.tpl {
                if (IsUpper(tp.p) != (c = "W"))
                    continue
                same := 0
                for v in tp.m
                    same += v = m[A_Index]
                if (same > most)
                    most := same, best := tp.p
                if (tp.p = "k")
                    ks := Max(ks, same)
                else if (same > mostO)
                    mostO := same, other := tp.p
            }
            kk := c = "W" ? "K" : "k"
            if (ks - mostO > kingSc[kk] || !kingAt[kk])
                kingSc[kk] := ks - mostO, kingAt[kk] := A_Index
        }
        letters.Push(best), alt.Push(other)
    }
    Loop 64
        if (letters[A_Index] = "k")
            letters[A_Index] := alt[A_Index]
    for kk, at in kingAt
        if at
            letters[at] := kk
    wr := 0, wn := 0, br := 0, bn := 0, wk := -1, bk := -1
    for i, best in letters {
        row := (i - 1) // 8
        if (best == "P")
            wr += row, wn++
        else if (best == "p")
            br += row, bn++
        else if (best == "K")
            wk := row
        else if (best == "k")
            bk := row
    }
    flip := (wn && bn) ? wr / wn < br / bn : wk >= 0 && bk >= 0 ? wk < bk : false
    board := []
    Loop 64 {
        i := A_Index - 1, ff := Mod(i, 8), r := i // 8
        col := flip ? 7 - ff : ff, row := flip ? r : 7 - r
        board.Push(letters[row * 8 + col + 1])
    }
    cntW := 0, cntB := 0
    for p in board
        cntW += p == "K", cntB += p == "k"
    if (cntW != 1 || cntB != 1) {
        throw Error("I can't make out both kings - close any popup over the board, and check the board mark (" KeyText("Mark") ")")
    }
    why := BadPosition(board, flip ? "b" : "w")
    if (why != "") {
        throw Error("the board didn't read right (" why ").`nStart the bot at the beginning of a game, or re-mark the board (" KeyText("Mark") ").")
    }
    Gm.my := flip ? "b" : "w", Gm.flip := flip, Gm.board := board, Gm.start := board
    Gm.first := Gm.my, Gm.moves := []
    cas := (board[5] == "K" && board[8] == "R" ? "K" : "") (board[5] == "K" && board[1] == "R" ? "Q" : "")
        . (board[61] == "k" && board[64] == "r" ? "k" : "") (board[61] == "k" && board[57] == "r" ? "q" : "")
    Gm.fen := BoardFen(board) " " Gm.my " " (cas = "" ? "-" : cas) " - 0 1"
}

BadPosition(board, toMove) {
    for side in ["w", "b"] {
        n := Map()
        for p in ["P", "N", "B", "R", "Q", "K"]
            n[p] := 0
        for i, p in board
            if (p != "." && IsUpper(p) = (side = "w"))
                n[StrUpper(p)] += 1
        who := side = "w" ? "white" : "black"
        if (n["P"] > 8)
            return n["P"] " " who " pawns"
        extra := Max(0, n["Q"] - 1) + Max(0, n["R"] - 2) + Max(0, n["B"] - 2) + Max(0, n["N"] - 2)
        if (n["P"] + extra > 8)
            return "too many " who " pieces"
    }
    Loop 8
        if (board[A_Index] = "p" || board[56 + A_Index] = "p")
            return "a pawn on the first or last row"
    return ""
}
BoardFen(board) {
    s := ""
    Loop 8 {
        r := 8 - A_Index, gap := 0
        Loop 8 {
            p := board[r * 8 + A_Index]
            if (p = ".")
                gap++
            else
                s .= (gap ? gap : "") p, gap := 0
        }
        s .= (gap ? gap : "") (r ? "/" : "")
    }
    return s
}

SaveLook(f, board) {
    try {
        fo := FileOpen(A_ScriptDir "\Chess Look.bin", "w")
        fo.RawWrite(Gm.bgSet, 32768), fo.Close()
        txt := Gm.thD "|" Gm.thK "`n"
        for i, p in board {
            if (p = ".")
                continue
            ff := Mod(i - 1, 8), r := (i - 1) // 8
            col := Gm.flip ? 7 - ff : ff, row := Gm.flip ? r : 7 - r
            s := ""
            for v in f[row * 8 + col + 1].mask
                s .= v
            txt .= p ":" s "`n"
        }
        try FileDelete A_ScriptDir "\Chess Look.txt"
        FileAppend txt, A_ScriptDir "\Chess Look.txt"
    }
}

LoadLook() {
    if !(FileExist(A_ScriptDir "\Chess Look.bin") && FileExist(A_ScriptDir "\Chess Look.txt"))
        return false
    set := Buffer(32768, 0)
    fo := FileOpen(A_ScriptDir "\Chess Look.bin", "r"), fo.RawRead(set, 32768), fo.Close()
    Gm.bgSet := set, Gm.tpl := []
    for line in StrSplit(Trim(FileRead(A_ScriptDir "\Chess Look.txt"), "`n"), "`n") {
        if (A_Index = 1) {
            th := StrSplit(line, "|"), Gm.thD := Number(th[1]), Gm.thK := Number(th[2])
            continue
        }
        parts := StrSplit(line, ":")
        Gm.tpl.Push({p: parts[1], m: StrSplit(parts[2])})
    }
    for tp in Gm.tpl
        for i, v in tp.m
            tp.m[i] := Integer(v)
    return Gm.tpl.Length > 0
}
Diffs(a, b) {
    n := 0
    Loop 64
        n += SubStr(a, A_Index, 1) !== SubStr(b, A_Index, 1)
    return n
}

; ---------------------------------------------------------------- play styles
; Stockfish scores every move, then the style picks one it likes that doesn't give the game away.
; ms is for the whole move. What a style works out after the engine took a bit of time lately too, so the engine gets that much less.
StyleMove(ms, only, legal) {
    static extra := 0
    if ((m := OpeningMove(ms, only, legal)) != "")
        return m
    t := A_TickCount, give := Max(Round(ms * 0.6), ms - extra), m := StyleThink(give, only, legal), extra := Max(0, A_TickCount - t - give, Round(extra * 0.9))
    while (Gm.running && A_TickCount - t < ms - 30)             ; done early: a mate is found in no time
        Sleep 20
    return m
}

; It plays weaker than it could, but it doesn't just leave a piece hanging: then it picks again from the moves that don't.
SafeBest(ms, only, legal) {
    if (SkillLevel >= 20)
        return Eng.Best(ms, "", only)
    m := Eng.Best(Round(ms * 0.6), "", only)
    if (m = "" || Eng.mate || GivesAway(m) < 2)
        return m
    ok := ""
    for x in only != "" ? StrSplit(only, " ") : legal
        if (GivesAway(x) < 2)
            ok .= " " x
    return ok = "" ? m : Eng.Best(Max(50, Round(ms * 0.4)), "", Trim(ok))
}
; What they can win right after this move, in pawns, less what the move takes. A knight for a knight is 0.
GivesAway(m) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9)
    mine := Gm.my, foe := mine = "w" ? "b" : "w", got := StrLower(Gm.board[Sq(SubStr(m, 3, 2)) + 1]), b := ApplyMove(Gm.board, m), most := 0
    for i, p in b {
        k := StrLower(p)
        if (!worth.Has(k) || !!IsUpper(p) != (mine = "w") || worth[k] <= most || !(taker := Cheapest(b, i - 1, foe)))
            continue
        after := b.Clone(), after[i] := foe = "w" ? "P" : "p"
        most := Max(most, worth[k] - (Cheapest(after, i - 1, mine) ? taker : 0))
    }
    return most - (worth.Has(got) ? worth[got] : 0)
}

StyleThink(ms, only, legal) {
    static ahead := 0
    StyleRoll(), how := GameStyle()
    static armies := Map("Rook army", "r", "Knight army", "n", "Queen army", "q", "Bishop army", "b")
    if armies.Has(how)
        return ArmyMove(ms, only, armies[how])
    early := Gm.fen = "" && Gm.moves.Length < 14, daft := how = "Troll" && early
    if (how = "Silly opening" && !early)
        return Eng.Best(ms, "", only)
    if (how = "Checks") {
        any := false
        for m in legal
            any := any || KingInCheck(ApplyMove(Gm.board, m), Gm.my = "w" ? "b" : "w")
        if !any
            return Eng.Best(ms, "", only)
    }
    if (how = "Normal")
        return SafeBest(ms, only, legal)
    mine := Gm.my, foe := mine = "w" ? "b" : "w", twice := how = "Speedrun" && ahead && Gm.moves.Length = ahead + 2      ; Speedrun, winning since last move: part of the time is for finding the mate
    lines := Eng.Lines(Max(Round(ms * (twice ? 0.4 : 1)), 250), only, how = "Speedrun" ? 8 : 80)       ; fewer moves, but further ahead
    if (twice && lines.Length && lines[1].val < 350)            ; not winning any more: the rest of the time goes here
        twice := false, lines := Eng.Lines(Round(ms * 0.6), only, 8)
    if !lines.Length
        return Eng.Best(ms, "", only)
    if (how = "Speedrun" && SkillLevel < 20) {
        keep := []
        for x in lines
            if (A_Index = 1 || lines[1].val - x.val < 100 || GivesAway(x.m) < 2)
                keep.Push(x)
        lines := keep
    }
    top := lines[1]
    for x in lines {
        x.val += SkillLevel < 20 && Abs(x.val) < 90000 ? Random(0, (20 - SkillLevel) * 12) : 0     ; weaker levels misjudge
        if (x.val > top.val)
            top := x
    }
    pick := how = "Pacifist" ? CalmMove(lines) : how = "Speedrun" ? RushMove(lines, foe, twice ? Round(ms * 0.6) : 0, only) : how = "Humiliation" ? StripMove(lines, mine, foe) : how = "Copycat" ? CopyMove(lines, foe) : top
    ahead := how = "Speedrun" && top.val >= 350 ? Gm.moves.Length : 0
    if (top.val < 90000 && how != "Pacifist" && how != "Speedrun" && how != "Humiliation" && how != "Copycat") {                                      ; a forced mate is always taken
        most := -99999, seen := Been(&idle)
        for x in lines {
            drop := top.val - x.val, like := ""
            if (x.val < -90000)
                continue
            switch how {
                case "Aggressive":                              ; at the king: checks, pawns up the board, and pieces thrown in when it's worth it
                    k := Letters(ApplyMove(Gm.board, x.m)) foe, times := seen.Has(k) ? seen[k] : 0, given := Gift(x.m, mine, foe)
                    if (times < 2 && drop <= (given >= 2 ? 170 : 90) && x.val >= -100)
                        like := Attacking(x.m, mine, foe) + Storm(x.m, mine, foe) * 0.5 + (given >= 2 ? 60 : 0) - drop - times * 80
                case "Attack":
                    if (drop <= 70 && x.val >= -150)
                        like := Attacking(x.m, mine, foe) - drop
                case "Sacrifice":
                    given := Gift(x.m, mine, foe)
                    if (given >= 2 && drop <= 250 && x.val >= -100)
                        like := 1000 + given * 50 - drop
                    else if (drop <= 70 && x.val >= -150)
                        like := Attacking(x.m, mine, foe) - drop
                case "Checks":
                    if (drop <= 300 && x.val >= -150 && KingInCheck(ApplyMove(Gm.board, x.m), foe))
                        like := x.val
                case "Silly opening":
                    if (drop <= 150 && x.val >= -130)
                        like := Silly(x.m) * 40 - drop / 4 + Random(0, 40)
                case "King walk", "Pawn storm":
                    walk := how = "King walk", k := Letters(ApplyMove(Gm.board, x.m)) foe, times := seen.Has(k) ? seen[k] : 0
                    if (times < 2 && (top.val >= 300 ? x.val >= 200 && drop <= 400 : drop <= (walk ? 170 : 100) && x.val >= -170))
                        like := (walk ? (idle < 10 ? Stroll(x.m, mine) : 0) : Storm(x.m, mine, foe)) - drop * (top.val >= 300 ? 0.25 : walk ? 0.3 : 0.8) - times * 100
                case "Troll":                                   ; a silly opening, then the king goes for a stroll
                    if daft {
                        if (drop <= 150 && x.val >= -130)
                            like := Silly(x.m) * 40 - drop / 4 + Random(0, 40)
                    } else {
                        k := Letters(ApplyMove(Gm.board, x.m)) foe, times := seen.Has(k) ? seen[k] : 0
                        if (times < 2 && (top.val >= 300 ? x.val >= 200 && drop <= 400 : drop <= 170 && x.val >= -170))
                            like := (idle < 10 ? Stroll(x.m, mine) : 0) - drop * (top.val >= 300 ? 0.25 : 0.3) - times * 100
                    }
            }
            if (like != "" && like > most)
                most := like, pick := x
        }
    }
    Eng.score := pick.score, Eng.mate := pick.mate, Eng.depth := pick.depth, Eng.pv := pick.pv
    return pick.m
}

; The armies: win first, then turn every pawn into one of those, and only then checkmate.
ArmyMove(ms, only, want) {
    static worth := Map("p", 3, "n", 3, "b", 3, "r", 5, "q", 9, "k", 0)
    mine := Gm.my, foe := mine = "w" ? "b" : "w", lines := Eng.Lines(Max(ms, 250), only)
    if !lines.Length
        return Eng.Best(ms, "", only)
    top := lines[1], pick := top, pawns := 0
    IsMine(p) => p != "." && (p == (mine = "w" ? StrUpper(p) : StrLower(p)))
    for p in Gm.board
        pawns += p = "p" && IsMine(p)
    seen := Been(&idle)
    if (top.val < 400) {                                        ; not winning yet: just play well, but take the piece I want if it's as good
        if (StrLen(top.m) = 5)
            for x in lines
                if (x.m = SubStr(top.m, 1, 4) want && (x.val >= 300 || top.val - x.val <= 100))
                    pick := x
        if (StrLen(top.m) < 5 && top.val > -60) {               ; every pawn counts, unless I'm losing: then only the best move does
            most := -99999
            for x in lines {
                drop := top.val - x.val, k := Letters(ApplyMove(Gm.board, x.m)) foe, times := seen.Has(k) ? seen[k] : 0
                if (drop > (top.val >= 250 ? 220 : top.val >= 100 ? 140 : 90) || times >= 2 || x.val < Min(top.val - 12, 10))    ; and never for a pawn that costs me the game
                    continue
                like := -drop * 0.5 - PawnRisk(ApplyMove(Gm.board, x.m), mine, foe) * 130 - PawnsLost(x.pv, mine) * 40 - PawnsLost(x.pv, mine, want) * 70 - ArmyRisk(ApplyMove(Gm.board, x.m), mine, foe, want) * 40 - times * 40
                if (like > most)
                    most := like, pick := x
            }
        }
    } else if (pawns && idle < 20 && Gm.moves.Length < 260) {
        most := -99999
        for x in lines {
            promo := SubStr(x.m, 5)
            if (x.val < (promo = want ? 250 : 350) || promo != "" && promo != want || x.mate && x.score = 1 && (promo = "" || pawns > 1))
                continue
            from := Sq(SubStr(x.m, 1, 2)), to := Sq(SubStr(x.m, 3, 2)), p := Gm.board[from + 1], got := Gm.board[to + 1]
            after := ApplyMove(Gm.board, x.m), k := Letters(after) foe, times := seen.Has(k) ? seen[k] : 0
            if (times >= 2)
                continue
            like := (promo = want ? 1000 - (Cheapest(after, to, foe) && !(Cheapest(after, to, foe) = 100 && Cheapest(after, to, mine)) ? 900 : 0) : 0) + (got != "." ? 60 + worth[StrLower(got)] * 20 : 0) - times * 80 - (Min(top.val, 1500) - Min(x.val, 1500)) / 15 + (x == top ? 10 : 0) - PawnsLost(x.pv, mine) * 60 - PawnRisk(after, mine, foe) * (idle < 10 ? 230 : 90) - PawnsLost(x.pv, mine, want) * 150 - ArmyRisk(after, mine, foe, want) * 420 + Guarded(after, mine, want) * 12
            row := mine = "w" ? to // 8 : 7 - to // 8, up := mine = "w" ? 8 : -8
            if (p = "p")
                like += 30 + row * 8
            else {
                if (from + up >= 0 && from + up < 64 && Behind(Gm.board, from, up, mine))
                    like += 30                                  ; out of a pawn's way
                if Behind(after, to, up, mine)
                    like -= 30
            }
            if KingInCheck(after, foe)
                like -= 10
            for i, q in after {                                 ; what this leaves hanging
                if !IsMine(q) || q = "k" || q = "p"
                    continue
                t := Cheapest(after, i - 1, foe)
                if (!t || StrLower(q) = want)                   ; those have their own rule above
                    continue
                w := worth[StrLower(q)], like -= 25 * (Cheapest(after, i - 1, mine) ? (t = 100 ? 0 : Max(0, w - t)) : w)
            }
            if (like > most)
                most := like, pick := x
        }
    } else if (idle < 14) {                                     ; the army is done: checkmate, without giving any of it away
        most := -99999
        for x in lines {
            if (top.val > 90000 ? x.val < 90000 || x.score > top.score + 3 : x.val < 400 || top.val - x.val > 250)
                continue
            after := ApplyMove(Gm.board, x.m), k := Letters(after) foe, times := seen.Has(k) ? seen[k] : 0
            if (times >= 1)
                continue
            like := (top.val > 90000 ? (x.score = 1 ? 1000 : 0) - x.score * 25 : -(top.val - x.val) / 3) - (x.score = 1 && x.val > 90000 ? 0 : ArmyRisk(after, mine, foe, want) * 200 + PawnsLost(x.pv, mine, want) * 80)
            if (like > most)
                most := like, pick := x
        }
    }
    Eng.score := pick.score, Eng.mate := pick.mate, Eng.depth := pick.depth, Eng.pv := pick.pv
    return pick.m
}

; The same for the pieces I'm collecting. An even swap still costs me one, so guarding only helps so much.
ArmyRisk(board, mine, foe, want) {
    static worth := Map("n", 3, "b", 3, "r", 5, "q", 9)
    n := 0, p := mine = "w" ? StrUpper(want) : want, w := worth[want]
    for i, q in board
        if (q == p && (t := Cheapest(board, i - 1, foe)))
            n += !Cheapest(board, i - 1, mine) ? 1.3 : t = 100 ? 0 : t < w ? 1.1 : t = w ? 1 : 0.15
    return n
}

; How many of them have a friend looking after them.
Guarded(board, mine, want) {
    n := 0, p := mine = "w" ? StrUpper(want) : want
    for i, q in board
        n += q == p && Cheapest(board, i - 1, mine) ? 1 : 0
    return n
}

; How many of my pawns the other side could take right now, guarded or not: a swapped pawn is gone too.
; Taking a guarded one with a big piece costs them more than it's worth, so that counts for less.
PawnRisk(board, mine, foe) {
    n := 0, p := mine = "w" ? "P" : "p"
    for i, q in board
        if (q == p && (t := Cheapest(board, i - 1, foe)))
            n += !Cheapest(board, i - 1, mine) ? 1.2 : t = 100 ? 0 : t = 1 ? 1 : t = 3 ? 0.7 : 0.4
    return n
}

; How many of my pawns are gone if the game goes the way the engine expects. One that promotes is not gone.
PawnsLost(pv, mine, what := "p") {
    b := Gm.board, n := 0, me := true, p := mine = "w" ? StrUpper(what) : what
    Loop Min(8, pv.Length) {
        after := ApplyMove(b, pv[A_Index])
        if !me
            for i, q in b
                n += q == p && !(after[i] == p)
        b := after, me := !me
    }
    return n
}

; How often each position has been on the board, and for how many of my moves nothing has been taken or pushed.
Been(&idle) {
    seen := Map(), seen.CaseSense := "On", b := Gm.start, idle := 0, side := Gm.first
    for m in Gm.moves {
        if (side = Gm.my)
            idle := b[Sq(SubStr(m, 1, 2)) + 1] = "p" || b[Sq(SubStr(m, 3, 2)) + 1] != "." ? 0 : idle + 1
        b := ApplyMove(b, m), side := side = "w" ? "b" : "w"
        k := Letters(b) side, seen[k] := seen.Has(k) ? seen[k] + 1 : 1
    }
    return seen
}

; King walk: out of the castle and up the board. Everything else is only there to let it through.
Stroll(m, mine) {
    a := Sq(SubStr(m, 1, 2)), b := Sq(SubStr(m, 3, 2)), p := Gm.board[a + 1]
    if (p != "k")
        return p = "p" && Mod(a, 8) >= 3 && Mod(a, 8) <= 5 && Gm.moves.Length < 4 ? 15 : 0
    if (Abs(Mod(a, 8) - Mod(b, 8)) = 2)
        return -80                                              ; no hiding
    up := (b // 8 - a // 8) * (mine = "w" ? 1 : -1)
    return up > 0 ? 120 : up = 0 ? 50 : 15
}

; Pawn storm: the further up and the nearer their king, the better.
Storm(m, mine, foe) {
    a := Sq(SubStr(m, 1, 2)), b := Sq(SubStr(m, 3, 2)), k := 0
    if (Gm.board[a + 1] != "p")
        return 0
    for i, q in Gm.board
        if (q == (foe = "w" ? "K" : "k"))
            k := i - 1
    return 50 + (mine = "w" ? b // 8 : 7 - b // 8) * 5 + (Abs(Mod(b, 8) - Mod(k, 8)) <= 2 ? 25 : 0)
}

; Is one of my pawns somewhere behind this square, waiting to get past?
Behind(board, at, up, mine) {
    i := at - up
    while (i >= 0 && i < 64) {
        if (board[i + 1] != ".")
            return board[i + 1] == (mine = "w" ? "P" : "p")
        i -= up
    }
    return false
}

; ---- the promotion menu: where the rook, the knight and the bishop are
; Every game lays it out its own way. What worked before is kept as [column of the pawn, x, y], measured in squares.
PromoSpots(want := "r") {
    out := []
    Loop 4 {
        p := StrSplit(IniRead(Ini, "Promotion", StrUpper(want) A_Index, ""), "|")
        if (p.Length = 3)
            out.Push([Number(p[1]), Number(p[2]), Number(p[3])])
    }
    return out
}

; Where to click for a pawn in this column, or "" if I can't know yet.
PromoSpot(col, spots) {
    for s in spots
        if (s[1] = col)
            return [s[2], s[3]]
    if !spots.Length
        return ""
    a := spots[1]
    if (Abs(a[2] - a[1] - 0.5) < 0.6)                           ; a list right under or over the pawn: it moves with it
        return [a[2] - a[1] + col, a[3]]
    for s in spots
        if (s[1] != a[1] && Abs(s[3] - a[3]) < 0.4) {
            if (Abs(s[2] - a[2]) < 0.4)                         ; always at the same place
                return [a[2], a[3]]
            if (Abs((s[2] - s[1]) - (a[2] - a[1])) < 0.4)       ; a row that moves with the pawn
                return [a[2] - a[1] + col, a[3]]
        }
    return ""
}

; What stands on that square of the screen right now: a letter, "." for nothing, "" if I can't tell.
PromoSees(col, ms) {
    t := A_TickCount, was := ""
    while (Gm.running && A_TickCount - t < ms) {
        raw := ReadPieces(2), p := raw = "" ? "" : SubStr(raw, col + 1, 1)
        if (p != "" && p != "." && p != "?" && p != "p" && p = was)
            return p
        was := p
        Sleep 120
    }
    return ""
}

PickPiece(to, want := "r") {
    askKey := want = "r" ? "Ask" : "Ask" StrUpper(want), name := want = "r" ? "rook" : want = "n" ? "knight" : "bishop"
    col := Gm.flip ? 7 - Mod(to, 8) : Mod(to, 8), sq := Brd.w / 8, spots := PromoSpots(want), at := PromoSpot(col, spots), ask := IniRead(Ini, "Promotion", askKey, 0)
    known := at != ""
    if (known || !spots.Length && !ask) {
        if !known
            at := [col + 0.5, want = "r" ? 2.5 : want = "n" ? 1.5 : 3.5]                              ; the usual order: queen, knight, rook, bishop
        PromoClick(Round(Brd.x + at[1] * sq), Round(Brd.y + at[2] * sq))
        p := PromoSees(col, 2500)
        if (p = want)
            return known ? 0 : PromoKeep(spots, col, at[1], at[2], want)
        IniWrite 1, Ini, "Promotion", askKey
        if (p != "") {
            Note("Promotion: clicked for a " name " and got " p), PromoForget(want)
            return
        }
    }
    Say("Click the " StrUpper(name) " in the menu yourself this once. I'll remember where it is.")
    Note("Promotion: asking for the " name)
    t := A_TickCount
    while (Gm.running && A_TickCount - t < 30000) {
        if !PromoPressed(&x, &y) {
            Sleep 15
            continue
        }
        p := PromoSees(col, 2500)
        if (p = want)
            return PromoKeep(spots, col, (x - Brd.x) / sq, (y - Brd.y) / sq, want)
        if (p != "")
            return
    }
}

PromoClick(x, y) {
    Settle(x, y)
    Click
}

PromoPressed(&x, &y) {
    if !GetKeyState("LButton", "P")
        return false
    MouseGetPos &x, &y
    KeyWait "LButton", "T3"
    return true
}

PromoKeep(spots, col, x, y, want) {
    spots.Push([col, Round(x, 2), Round(y, 2)])
    while (spots.Length > 4)
        spots.RemoveAt(1)
    PromoForget(want)
    for i, s in spots
        IniWrite s[1] "|" s[2] "|" s[3], Ini, "Promotion", StrUpper(want) i
    Note("Promotion: " want " is at " Round(x, 2) "," Round(y, 2) " for column " col)
}

; Forgets the places, but not that guessing went wrong.
PromoForget(want) {
    Loop 4
        try IniDelete Ini, "Promotion", StrUpper(want) A_Index
}

; How much a move goes for the enemy king.
Attacking(m, mine, foe) {
    a := Sq(SubStr(m, 1, 2)), b := Sq(SubStr(m, 3, 2)), k := 0, p := Gm.board[a + 1]
    for i, q in Gm.board
        if (q == (foe = "w" ? "K" : "k"))
            k := i - 1
    Far(x) => Max(Abs(Mod(x, 8) - Mod(k, 8)), Abs(x // 8 - k // 8))
    like := (Gm.board[b + 1] != "." ? 25 : 0) + (KingInCheck(ApplyMove(Gm.board, m), foe) ? 60 : 0)
    if (p != "k")
        like += (Far(a) - Far(b)) * 8
    return like
}

; Points of material a move offers up: what they win by taking the piece I just moved. 0 if it's safe.
Gift(m, mine, foe) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9, "k", 0)
    b := Sq(SubStr(m, 3, 2)), got := Gm.board[b + 1], after := ApplyMove(Gm.board, m), p := StrLower(after[b + 1])
    if (p = "k")
        return 0
    taker := Cheapest(after, b, foe)
    if !taker
        return 0
    taken := after.Clone(), taken[b + 1] := foe = "w" ? "P" : "p"
    back := Cheapest(taken, b, mine)
    return Max(0, worth[p] - (got = "." ? 0 : worth[StrLower(got)]) - (back ? taker : 0))
}

; The cheapest piece of a side that hits a square (its worth; a king counts as 100), or 0.
Cheapest(board, at, side) {
    static order := [["p", 1], ["n", 3], ["b", 3], ["r", 5], ["q", 9], ["k", 100]]
    f := Mod(at, 8), r := at // 8, w := side = "w"
    On(ff, rr) => (ff >= 0 && ff < 8 && rr >= 0 && rr < 8) ? board[rr * 8 + ff + 1] : ""
    for o in order {
        p := w ? StrUpper(o[1]) : o[1]
        switch o[1] {
            case "p":
                if (On(f - 1, r + (w ? -1 : 1)) == p || On(f + 1, r + (w ? -1 : 1)) == p)
                    return o[2]
            case "n":
                for d in [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]
                    if (On(f + d[1], r + d[2]) == p)
                        return o[2]
            default:
                for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]] {
                    if (o[1] = "b" && !(d[1] && d[2]) || o[1] = "r" && d[1] && d[2])
                        continue
                    ff := f + d[1], rr := r + d[2]
                    while (o[1] != "k" && On(ff, rr) = ".")
                        ff += d[1], rr += d[2]
                    if (On(ff, rr) == p)
                        return o[2]
                }
        }
    }
    return 0
}

; How daft a move looks in the opening.
Silly(m) {
    a := Sq(SubStr(m, 1, 2)), b := Sq(SubStr(m, 3, 2)), p := StrLower(Gm.board[a + 1]), f := Mod(b, 8), n := Gm.moves.Length
    if (n >= 2 && SubStr(Gm.moves[n - 1], 1, 4) = SubStr(m, 3, 2) SubStr(m, 1, 2))
        return 1                                                ; back where it came from: funny once, not forever
    switch p {
        case "k": return Abs(Mod(a, 8) - f) = 2 ? 0 : 6
        case "p": return f = 0 || f = 7 ? 4 : f = 5 || f = 6 ? 4 : f = 1 ? 3 : 0
        case "n": return f = 0 || f = 7 ? 5 : 0
        case "r": return 4
        case "q": return 3
    }
    return 0
}

Turn() => Mod(Gm.moves.Length, 2) ? (Gm.first = "w" ? "b" : "w") : Gm.first

WaitForGrid(target, ms) {
    t := A_TickCount
    while (Gm.running && A_TickCount - t < ms) {
        gr := ReadStable()
        if Fits(gr, target)
            return true
        if (gr = "" && Gm.shape)
            t := A_TickCount                                    ; only count time when the board is clear
    }
    return false
}

; ---- premoves: a move that is right whatever they do, or that the site takes back by itself
; Either they have one move only, or it takes back on a square: my own piece stands there (or a pawn takes there), so it
; only goes through when they land on that square. Every way they can do that is looked at first.
PreMove(legal) {
    static fine := Map("Normal", 1, "Aggressive", 1, "Attack", 1, "Checks", 1, "Sacrifice", 1, "Pawn storm", 1, "Speedrun", 1), worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9, "k", 99)
    if (!fine.Has(GameKind()) || Eng.pv.Length < 2)
        return ""
    r := Eng.pv[1], m := PreFits(r, Eng.pv[2], legal, &these), good := false, Eng.StopPonder()
    if !m {                                                     ; a trade they could make: the most valuable piece first
        r := "", top := 0
        for x in legal {
            a := StrLower(Gm.board[Sq(SubStr(x, 1, 2)) + 1]), b := StrLower(Gm.board[Sq(SubStr(x, 3, 2)) + 1])
            if (b != "." && StrLen(x) = 4 && worth[a] <= worth[b] && worth[b] > top)
                r := x, top := worth[b]
        }
        if (r != "")
            after := Gm.moves.Clone(), after.Push(r), Eng.Position(after, Gm.fen), y := Eng.Rate(60).m, m := SubStr(y, 3, 2) = SubStr(r, 3, 2) ? PreFits(r, y, legal, &these) : ""
    }
    if m
        for x in these {
            after := Gm.moves.Clone(), after.Push(x), Eng.Position(after, Gm.fen)
            if !HasValue(Eng.Legal(), m)                        ; the site takes it back
                continue
            good := !(LearnOn && HasValue(LearnedMoves(BoardFen(ApplyMove(Gm.board, x)) " " Gm.my), m))
            if good
                best := Eng.Rate(80).val, mine := Eng.Rate(80, m).val, good := Min(best, 2000) - Min(mine, 2000) <= 40
            if !good
                break
        }
    Eng.Position(Gm.moves, Gm.fen), Eng.Ponder()
    return good ? m : ""
}
; Can m wait for r? these: all they can play that lets it go through.
PreFits(r, m, legal, &these) {
    these := []
    if (StrLen(m) != 4)
        return ""
    from := Sq(SubStr(m, 1, 2)), to := Sq(SubStr(m, 3, 2)), p := Gm.board[from + 1], own := Gm.board[to + 1]
    IsMine(x) => x != "." && !!IsUpper(x) = (Gm.my = "w")
    if (!IsMine(p) || p = "k" && Abs(Mod(from, 8) - Mod(to, 8)) = 2)
        return ""
    takes := p = "p" && Mod(from, 8) != Mod(to, 8)
    if (legal.Length = 1)
        these.Push(legal[1])
    else if !(IsMine(own) || takes)
        return ""
    else
        for x in legal {
            a := Sq(SubStr(x, 1, 2)), b := Sq(SubStr(x, 3, 2))
            if (b = to || takes && Gm.board[a + 1] = "p" && Abs(a - b) = 16 && (a + b) // 2 = to)       ; the second: en passant
                these.Push(x)
        }
    return HasValue(these, r) && these.Length <= 4 ? m : ""
}

WaitForOpponent(legal) {
    cur := Look(Gm.board), since := 0, blocked := 0, hidden := 0, was := "", wasAt := 0, tried := "", noted := A_TickCount
    book := OpeningNext() != ""                                ; still in the opening you picked: no moves ahead
    pre := "", shown := "", tries := 0, asked := "", began := A_TickCount, seen := A_TickCount, wait := 0, saw := ""
    while Gm.running {
        if Eng.Drain()
            UiShow(-Eng.score, Eng.mate, Eng.depth
                , Eng.pv.Length >= 2 && !(PlayMode = "Manual" && HintMode != 2) ? Eng.pv[2] : "", Eng.pv.Length ? Eng.pv[1] : "")
        if (PreOn && !Gm.noPre && !book && pre = "" && tries < 2 && Gm.shape && PlayMode != "Manual" && Eng.depth >= 12 && A_TickCount - began > 120 && Eng.pv.Length >= 2 && Eng.pv[2] != asked) {
            asked := Eng.pv[2], m := PreMove(legal), tries += m != ""
            if (m != "" && Gm.running && PlayMode != "Manual" && Fits(ReadStable(), cur)) {
                pre := m, shown := Look(ApplyMove(Gm.board, m)), seen := A_TickCount
                Note("Premove " m), Say("Premove: " UiMoveText(m)), PlayMove(m)
            }
        }
        gr := Held() ? "" : ReadStable()
        if (pre != "" && gr != "") {                            ; the board shows it as played already, or only paints the squares
            least := Min(Miss(gr, shown), Miss(gr, cur)), what := least < 99 ? "same" : ""
            for x in legal {
                one := ApplyMove(Gm.board, x), n := Miss(gr, Look(one))
                if (n < least)
                    least := n, what := x
                if (Gm.board[Sq(SubStr(pre, 1, 2)) + 1] == one[Sq(SubStr(pre, 1, 2)) + 1] && (n := Miss(gr, Look(ApplyMove(one, pre)))) < least)
                    least := n, what := x " " pre               ; they moved and mine went in right after
            }
            if (what != "") {
                seen := A_TickCount
                if (what != saw)
                    saw := what, wait := A_TickCount
                if (InStr(what, " ") && A_TickCount - wait > 150)
                    return StrSplit(what, " ")
                if (what != "same" && !InStr(what, " ") && A_TickCount - wait > 700) {     ; taken back by the site: just their move
                    after := Gm.moves.Clone(), after.Push(what), Eng.StopPonder(), Eng.Position(after, Gm.fen)
                    if HasValue(Eng.Legal(), pre)               ; it could have been played and wasn't: no premoves on this site
                        Gm.noPre := true, Note("The site ignored my premove, so no more of them this game")
                    return what
                }
                Sleep 40
                continue
            }
        }
        if (pre != "" && A_TickCount - seen < 2500) {
            Sleep 40
            continue
        }
        if Held() {
            since := 0, blocked := 0, hidden := 0
            Sleep 60
            continue
        }
        if (A_TickCount - noted > 12000)
            noted := A_TickCount, Note("Still waiting for their move. I see " (gr = "" ? "nothing clear: " Gm.why : gr))
        ; a piece is gone and another square is covered: that can be a capture under an effect
        m := gr != "" && Gm.shape ? HiddenMove(gr, cur, legal) : ""
        if (m = "" || m != was)
            was := m, wasAt := A_TickCount
        else if (A_TickCount - wasAt > 900)
            return m
        if (gr = "" || Miss(gr, cur) != 1 && Miss(gr, cur) != 2)
            hidden := 0
        else if !hidden
            hidden := A_TickCount
        else if (A_TickCount - hidden > 6000) {
            Loop 64
                if (SubStr(gr, A_Index, 1) = "." && SubStr(cur, A_Index, 1) != ".")
                    at := Chr(97 + Mod(A_Index - 1, 8)) ((A_Index - 1) // 8 + 1)
            SavePicture("no piece seen on " at), Say("Waiting for the computer... (I can't see the piece on " at ")")
            hidden := A_TickCount
        }
        if (gr != "")
            blocked := 0
        else if !blocked
            blocked := A_TickCount
        else if (A_TickCount - blocked > 9000 && Gm.why != "") {
            Note("Blocked: " Gm.why), SavePicture("blocked"), Say("I " (InStr(Gm.why, "can't") ? "" : "think ") Gm.why ". Is something over the board?")
            blocked := A_TickCount
        }
        if (gr = "" && Gm.shape)
            since := 0                                          ; an animation is on
        else if !Fits(gr, cur) {
            m := MatchMove(Gm.board, legal, gr)
            if (m != "")
                return m
            if !since
                since := A_TickCount
            else if (Gm.shape && gr !== tried && A_TickCount - since > 500) {
                tried := gr, Eng.StopPonder(), two := MatchTwo(legal, gr)       ; they moved and so did you, before I saw it
                if IsObject(two)
                    return two
                Eng.Ponder()
            } else if (Gm.shape && A_TickCount - since > 2000)
                return "resync"
            else if (A_TickCount - since > 4000)
                Say("Can't match the board to a legal move - check the board mark (" KeyText("Mark") ")")
        } else
            since := 0
        Sleep PreOn && !Gm.noPre && asked = "" ? 40 : 120
    }
    return ""
}

; ---------------------------------------------------------------- manual mode
SetMode(v) {
    global PlayMode := v
    IniWrite v, Ini, "Settings", "Mode"
    HideHint(), UiMode(), ClockShow()
    Say(v = "Manual" ? "Manual: I show you the move, you play it." : "Automatic: I play the moves for you.")
}

; In manual mode a piece you are holding is not a move yet.
Held() => PlayMode = "Manual" && GetKeyState("LButton", "P")

; Shows my move and waits for you to play one, any legal one. Gives [your move], or [your move, their reply]
; if they were quick, "resync" if the board makes no sense, "" if you stopped or switched to automatic.
WaitForMe(legal, best) {
    cur := Look(Gm.board), since := 0, blocked := 0, shown := false, saw := "", tried := ""
    try {
        while (Gm.running && PlayMode = "Manual") {
            gr := Held() ? "" : ReadStable()
            if Held() {
                since := 0, blocked := 0, saw := ""
                Sleep 60
                continue
            }
            if (gr != "")
                blocked := 0
            else if !blocked
                blocked := A_TickCount
            else if (A_TickCount - blocked > 9000 && Gm.why != "") {
                Note("Blocked: " Gm.why), SavePicture("blocked"), Say("I " (InStr(Gm.why, "can't") ? "" : "think ") Gm.why ". Is something over the board?")
                blocked := A_TickCount
            }
            if (gr = "" && Gm.shape)
                since := 0, saw := ""
            else if Fits(gr, cur) {
                since := 0, saw := ""
                if !shown
                    shown := true, StartHint(best)
            } else {
                m := MatchMove(Gm.board, legal, gr)
                if (m != "" && m = saw)                         ; seen twice, so it was really let go there
                    return [m]
                saw := m
                if (m = "") {
                    if !since
                        since := A_TickCount
                    if (Gm.shape && gr !== tried && A_TickCount - since > 500) {
                        tried := gr, two := MatchTwo(legal, gr)
                        if IsObject(two)
                            return two
                    }
                    if (A_TickCount - since > 3000) {
                        if Gm.shape
                            return "resync"
                        Say("Can't match the board to a legal move - check the board mark (" KeyText("Mark") ")")
                    }
                }
            }
            Sleep 60
        }
        return ""
    } finally
        HideHint()
}

; Your move and their reply, both already on the board.
MatchTwo(legal, gr) {
    found := ""
    for m in legal {
        next := ApplyMove(Gm.board, m), want := Look(next), n := 0
        Loop Parse gr
            n += A_LoopField != "?" && A_LoopField !== SubStr(want, A_Index, 1)
        if (n > 4)
            continue
        played := Gm.moves.Clone(), played.Push(m)
        Eng.Position(played, Gm.fen)
        r := MatchMove(next, Eng.Legal(), gr)
        if (r = "" || Miss(gr, Look(ApplyMove(next, r))))
            continue
        if IsObject(found) {
            found := ""
            break
        }
        found := [m, r]
    }
    Eng.Position(Gm.moves, Gm.fen)
    return found
}

; My turn in manual mode: how much of the move shows depends on the hint setting, F8 shows more.
StartHint(m) {
    HideHint()
    Gm.tip := m, Gm.step := HintMode = 1 ? 1 : HintMode = 2 ? 2 : 0, Gm.mine := "", Gm.theirs := ""
    Gm.risk := Extras & 1 ? InDanger(Gm.board, Gm.my) : []
    DrawHint()
    for x in Gm.risk
        Frame(x.at, "FF2A2A", DangerWins, 1)
    if DangerWins.Length
        SetTimer(BlinkDanger, 350), Gm.blink := 0
}

NextHint() {
    if FriendOn()
        return
    if (Gm.tip = "")
        return Say(PlayMode = "Manual" ? "Hints work when it's your turn." : "Hints are for manual mode (" KeyText("Mode") ").")
    if (Gm.step < 2)
        Gm.step++, DrawHint()
}

DrawHint() {
    static names := Map("p", "pawn", "n", "knight", "b", "bishop", "r", "rook", "q", "queen", "k", "king")
    ClearWins(HintWins)
    m := Gm.tip, from := SubStr(m, 1, 2), to := SubStr(m, 3, 2), who := names[StrLower(Gm.board[Sq(from) + 1])]
    msg := Gm.step = 2 ? "Your turn: play " UiMoveText(m) : Gm.step = 1 ? "Your turn: move the " who " on " from ". " KeyText("Hint") " = where to" : "Your turn. " KeyText("Hint") " = hint"
    if (Gm.HasProp("risk") && Gm.risk.Length)
        msg .= "`nCareful, they can take your " names[StrLower(Gm.board[Gm.risk[1].at + 1])] " on " Chr(97 + Mod(Gm.risk[1].at, 8)) (Gm.risk[1].at // 8 + 1)
    Say(msg)
    if (Gm.step > 0)
        Frame(Sq(from), "FFD000", HintWins)
    if (Gm.step = 2) {
        Frame(Sq(to), "20F070", HintWins), HintArrow(Sq(from), Sq(to))
        Gm.mine := m
        if IsObject(Ui)
            Ui.best.Value := UiMoveText(m)
    } else if IsObject(Ui)
        Ui.best.Value := "-", Ui.theirs.Value := "-"
    UiBoard()
}

; A coloured frame round a square of the real board. Mouse clicks go through it and it doesn't show up
; in pictures of the screen, so it never gets in the way of the reading.
Frame(at, colour, list, inner := 0) {
    s := Round(Brd.w / 8), c := SquareXY(at), open := StreamOn && Gm.shape, b := FrameBand(s, inner, open), g := b.out, e := b.thick, w := s + 2 * g
    if !(hw := Overlay(colour, open))
        return
    rg := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", w, "int", w, "ptr")
    hole := DllCall("CreateRectRgn", "int", e, "int", e, "int", w - e, "int", w - e, "ptr")
    DllCall("CombineRgn", "ptr", rg, "ptr", rg, "ptr", hole, "int", 4), DllCall("DeleteObject", "ptr", hole)
    DllCall("SetWindowRgn", "ptr", hw.Hwnd, "ptr", rg, "int", 0)
    list.Push(hw)
    hw.Show(Format("x{} y{} w{} h{} NoActivate", c[1] - s // 2 - g, c[2] - s // 2 - g, w, w))
}

; An arrow over the real board from the piece to its square. Clicks go through it. Left out in stream mode: there it
; would be in my own pictures of the board and cover the pieces on the way.
HintArrow(from, to) {
    if (StreamOn && Gm.shape)
        return
    a := SquareXY(from), z := SquareXY(to), s := Brd.w / 8, len := Sqrt((z[1] - a[1]) ** 2 + (z[2] - a[2]) ** 2)
    if (len < 1 || !(hw := Overlay("20F070")))
        return
    ux := (z[1] - a[1]) / len, uy := (z[2] - a[2]) / len, begin := s * 0.3, neck := len - s * 0.34, pts := Buffer(56)
    for i, p in [[begin, 0.075], [neck, 0.075], [neck, 0.22], [len, 0], [neck, -0.22], [neck, -0.075], [begin, -0.075]]     ; along the arrow, to its side
        NumPut("int", Round(a[1] - Brd.x + ux * p[1] - uy * p[2] * s), "int", Round(a[2] - Brd.y + uy * p[1] + ux * p[2] * s), pts, (i - 1) * 8)
    WinSetTransparent 185, hw.Hwnd
    DllCall("SetWindowRgn", "ptr", hw.Hwnd, "ptr", DllCall("CreatePolygonRgn", "ptr", pts, "int", 7, "int", 2, "ptr"), "int", 0)
    HintWins.Push(hw), hw.Show(Format("x{} y{} w{} h{} NoActivate", Brd.x, Brd.y, Brd.w, Brd.h))
}

; Where a frame goes: out = how far it starts outside the square (minus = inside), thick = how wide the line is.
; Frames that others can see are in my own pictures of the board too, so they stay on the edge that I don't read.
FrameBand(s, inner, open) {
    if !open {
        e := Max(4, Round(s * 0.05))
        return {out: -inner * (e + 1), thick: e}
    }
    half := Max(1, Floor(s * 0.026)), edge := Max(half + 1, Floor(s * 0.046))
    return inner ? {out: -half, thick: edge - half} : {out: half, thick: 2 * half}
}

Overlay(colour, open := false) {
    hw := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020 -DPIScale")
    hw.BackColor := colour, hw.MarginX := 0, hw.MarginY := 0
    WinSetTransparent 240, hw.Hwnd
    if (open || DllCall("SetWindowDisplayAffinity", "ptr", hw.Hwnd, "uint", 0x11))
        return hw
    hw.Destroy()                                                ; it would spoil the reading: the panel still says it
    return ""
}

BlinkDanger() {
    if (!DangerWins.Length || Gm.blink >= 8)
        return SetTimer(BlinkDanger, 0)
    Gm.blink++
    for hw in DangerWins
        try Mod(Gm.blink, 2) ? hw.Hide() : hw.Show("NoActivate")
}

ClearWins(list) {
    while list.Length {
        hw := list.Pop()
        try hw.Destroy()
    }
}

HideHint() {
    SetTimer(BlinkDanger, 0)
    Gm.tip := "", Gm.step := 0
    ClearWins(HintWins), ClearWins(DangerWins)
}

; My pieces they could win right now, the dearest first, 3 at most.
InDanger(board, mine) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9)
    foe := mine = "w" ? "b" : "w", out := []
    for i, p in board {
        if (p = "." || p = "k" || IsUpper(p) != (mine = "w"))
            continue
        taker := Cheapest(board, i - 1, foe)
        if !taker
            continue
        taken := board.Clone(), taken[i] := foe = "w" ? "P" : "p"
        back := Cheapest(taken, i - 1, mine), lost := worth[StrLower(p)] - (back ? taker : 0)
        if (lost < 1)
            continue
        at := out.Length + 1
        while (at > 1 && out[at - 1].lost < lost)
            at--
        out.InsertAt(at, {at: i - 1, lost: lost})
    }
    while (out.Length > 3)
        out.Pop()
    return out
}

; ---- move ratings: how much of the winning chance a move gave away
RateMove(m, legal) {
    Gm.rated := "", Gm.rateCol := ""
    if !(Extras & 2)
        return
    if (legal.Length = 1)
        return Rated("Only move", "=", "9AA0AC", m)
    Eng.Position(Gm.moves, Gm.fen)
    top := Eng.Rate(300), mine := top.m = m ? top : Eng.Rate(300, m)
    lost := Chance(top.val) - Chance(mine.val), given := Gift(m, Gm.my, Gm.my = "w" ? "b" : "w")
    best := lost > 2 ? "  Best was " UiMoveText(top.m) : ""
    if (lost <= 2 && given >= 2 && mine.val > -50)
        Rated("Brilliant!", "!!", "1BADA6", m)
    else if (top.m = m || lost <= 0.5)
        Rated("Best move", "*", "81B64C", m)
    else if (lost <= 2)
        Rated("Excellent", "!", "96BC4B", m)
    else if (lost <= 5)
        Rated("Good", "+", "7FA37F", m)
    else if (lost <= 10)
        Rated("Inaccuracy." best, "?!", "F7C631", m)
    else if (lost <= 20)
        Rated("Mistake." best, "?", "FF8C2B", m)
    else
        Rated("Blunder!" best, "??", "FA412D", m)
}

Chance(v) => v > 90000 ? 100 : v < -90000 ? 0 : 100 / (1 + Exp(-0.00368208 * v))

Rated(txt, mark, colour, m) {
    global BadgeWin
    Gm.rated := txt, Gm.rateCol := colour, Gm.marks[Gm.moves.Length + 1] := mark
    try BadgeWin.Destroy()
    if !(BadgeWin := Overlay(colour))
        return
    s := Round(Brd.w / 8), d := Max(16, Round(s * 0.42)), c := SquareXY(Sq(SubStr(m, 3, 2)))
    BadgeWin.SetFont("Bold cFFFFFF s" Max(7, Round(d * 0.36)), "Segoe UI")
    BadgeWin.AddText(Format("x0 y0 w{} h{} Center +0x200", d, d), mark = "*" ? Chr(0x2605) : mark)
    DllCall("SetWindowRgn", "ptr", BadgeWin.Hwnd, "ptr", DllCall("CreateEllipticRgn", "int", 0, "int", 0, "int", d + 1, "int", d + 1, "ptr"), "int", 0)
    BadgeWin.Show(Format("x{} y{} w{} h{} NoActivate", c[1] + s // 2 - d, c[2] - s // 2, d, d))
    SetTimer(HideBadge, -3000)
}

HideBadge() {
    global BadgeWin
    try BadgeWin.Destroy()
    BadgeWin := ""
}

; ---------------------------------------------------------------- wins and losses
AddResult(which, by := 1) {
    n := Number(IniRead(Ini, "Stats", which, 0)), run := Number(IniRead(Ini, "Stats", "Streak", 0))
    if (n + by < 0)
        return
    IniWrite n + by, Ini, "Stats", which
    top := Max(run, Number(IniRead(Ini, "Stats", "Best", 0)))
    if (which = "Wins")                                        ; the longest streak; undoing a click undoes that too
        IniWrite(by > 0 ? Max(top, run + 1) : run > 0 && run = top ? run - 1 : top, Ini, "Stats", "Best")
    if (by > 0)                                                 ; the streak: above 0 = wins in a row, below = losses
        IniWrite(which = "Wins" ? Max(run, 0) + 1 : which = "Losses" ? Min(run, 0) - 1 : 0, Ini, "Stats", "Streak")
    else if (which = "Wins" && run > 0 || which = "Losses" && run < 0)
        IniWrite(run + (run > 0 ? -1 : 1), Ini, "Stats", "Streak")
    UiStats()
}

UiStats() {
    if !IsObject(Ui)
        return
    run := Number(IniRead(Ini, "Stats", "Streak", 0)), best := Max(run, Number(IniRead(Ini, "Stats", "Best", 0)))
    Ui.wins.Value := "W " IniRead(Ini, "Stats", "Wins", 0), Ui.losses.Value := "L " IniRead(Ini, "Stats", "Losses", 0)
    Ui.draws.Value := "D " IniRead(Ini, "Stats", "Draws", 0)
    Ui.streak.Value := (run > 1 ? run " in a row" : run < -1 ? -run " losses in a row" : "") (best > 1 && run >= -1 ? (run > 1 ? "  " Chr(0xB7) "  best " best : "best streak " best) : "")
}
; Their move when the square it went to can't be made out: the one move that explains the board better than
; "nothing happened". Squares I only guessed count as covered.
HiddenMove(gr, cur, legal) {
    gone := Miss(gr, cur)
    if (gone < 1 || gone > 2)
        return ""
    seen := ""
    Loop Parse gr {
        seen .= Gm.guess.Has(GuessAt(A_Index)) ? "?" : A_LoopField
    }
    best := "", least := gone, two := false
    for m in legal {
        n := Miss(seen, Look(ApplyMove(Gm.board, m)))
        if (n > least || n >= gone)
            continue
        if (n < least)
            best := m, least := n, two := false
        else if (SubStr(m, 1, 4) != SubStr(best, 1, 4))
            two := true
        else if (SubStr(m, 5) = "q")
            best := m
    }
    return two ? "" : best
}

; Square i of the board (a1 = 1) as a place in the picture, counted from the top left.
GuessAt(i) {
    f := Mod(i - 1, 8), r := (i - 1) // 8
    return (Gm.flip ? r : 7 - r) * 8 + (Gm.flip ? 7 - f : f) + 1
}

MatchMove(board, legal, gr) {
    best := "", least := 99, two := false
    for m in legal {
        n := Miss(gr, Look(ApplyMove(board, m)))
        if (n > least || n = 99)
            continue
        if (n < least)
            best := m, least := n, two := false
        else if (SubStr(m, 1, 4) != SubStr(best, 1, 4))
            two := true                                         ; two moves fit as well: look again
        else if (SubStr(m, 5) = "q")
            best := m
    }
    return two ? "" : best
}

PlayMove(m) {
    a := SquareXY(Sq(SubStr(m, 1, 2))), b := SquareXY(Sq(SubStr(m, 3, 2)))
    Settle(a[1], a[2])
    if DragMoves {
        Click "Down"
        Sleep 70
        Settle(b[1], b[2])
        Click "Up"
    } else {
        Click
        Sleep ClickGap
        Settle(b[1], b[2])
        Click
    }
    if (StrLen(m) = 5 && SubStr(m, 5) != "q") {
        Sleep 350
        PickPiece(Sq(SubStr(m, 3, 2)), SubStr(m, 5))
    } else if (StrLen(m) = 5) {
        Sleep 350
        Settle(b[1], b[2] + Round((InStr("qnrb", SubStr(m, 5)) - 1) * Brd.h / 8))
        Click
    }
}

; Goes there and gives the game time to notice. Without this it presses where the mouse was before
; and picks up the piece that's there.
Settle(x, y) {
    Glide(x, y)
    Sleep 40
    MouseMove x + 3, y + 2, 0
    Sleep 40
    MouseMove x, y, 0
    Sleep 70
}

Glide(x, y) {
    ms := [0, 150, 350, 700][Max(0, Min(3, MouseSpeed)) + 1]
    MouseGetPos &sx, &sy
    if !ms || (sx = x && sy = y) {
        MouseMove x, y, 0
        return
    }
    t0 := A_TickCount
    Loop {
        f := Min(1, (A_TickCount - t0) / ms)
        MouseMove Round(sx + (x - sx) * f), Round(sy + (y - sy) * f), 0
        if (f >= 1)
            break
        Sleep 10
    }
}

SquareXY(i) {
    f := Mod(i, 8), r := i // 8
    col := Gm.flip ? 7 - f : f, row := Gm.flip ? r : 7 - r
    return [Round(Brd.x + (col + 0.5) * Brd.w / 8), Round(Brd.y + (row + 0.5) * Brd.h / 8)]
}

; ---------------------------------------------------------------- board model (a1 = 0 .. h8 = 63)
Sq(s) => Ord(s) - 97 + 8 * (SubStr(s, 2, 1) - 1)

StartBoard() => StrSplit("RNBQKBNRPPPPPPPP" "................................" "pppppppprnbqkbnr")

ApplyMove(board, m) {
    c := board.Clone()
    from := Sq(SubStr(m, 1, 2)), to := Sq(SubStr(m, 3, 2))
    p := c[from + 1]
    if (p = "p" && Mod(from, 8) != Mod(to, 8) && c[to + 1] = ".")
        c[(from // 8) * 8 + Mod(to, 8) + 1] := "."
    if (p = "k" && Abs(Mod(to, 8) - Mod(from, 8)) = 2) {
        base := (from // 8) * 8
        rf := Mod(to, 8) = 6 ? 7 : 0, rt := Mod(to, 8) = 6 ? 5 : 3
        c[base + rt + 1] := c[base + rf + 1], c[base + rf + 1] := "."
    }
    pr := SubStr(m, 5)
    c[to + 1] := pr = "" ? p : IsUpper(p) ? StrUpper(pr) : pr
    c[from + 1] := "."
    return c
}

ColorGrid(board) {
    s := ""
    for p in board
        s .= p = "." ? "." : IsUpper(p) ? "W" : "B"
    return s
}

ToGrid(raw, flip) {
    s := ""
    Loop 64 {
        i := A_Index - 1, f := Mod(i, 8), r := i // 8
        col := flip ? 7 - f : f, row := flip ? r : 7 - r
        s .= SubStr(raw, row * 8 + col + 1, 1)
    }
    return s
}

; ---------------------------------------------------------------- reading the screen
ReadGrid() {
    if !Gm.shape
        return ToGrid(Classify(ReadFeatures()), Gm.flip)
    raw := ReadPieces(2)                                        ; mid-game: a king may be hidden for a moment too
    return raw = "" ? "" : TurnRound(raw, Gm.flip)
}

ReadStable() {
    a := ReadGrid()
    Loop 15 {
        Sleep 90
        b := ReadGrid()
        if (a == b || Gm.shape && a != "" && b != "" && Fits(StrReplace(a, ".", "?"), b) && InStr(a b, "?"))
            return b
        a := b
    }
    return a
}

ReadFeatures(masks := false) {
    cap := Grab(Brd.x, Brd.y, Brd.w, Brd.h)
    if !IsObject(Gm.bgSet)
        Learn(cap)
    set := Gm.bgSet.Ptr
    if (Gm.stampN > 65000 || !IsObject(Gm.loc))
        Gm.loc := Buffer(1024, 0), Gm.locM := Buffer(512, 0), Gm.locOk := Buffer(1024, 0), Gm.stampN := 0
    loc := Gm.loc.Ptr, locM := Gm.locM.Ptr, okB := Gm.locOk.Ptr
    static ones := [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4]
    sw := Brd.w / 8, sh := Brd.h / 8
    pw := Max(2, Round(0.12 * sw)), ph := Max(2, Round(0.12 * sh)), ins := Max(1, Round(0.02 * sw))
    feats := []
    Loop 64 {
        cell := A_Index - 1, x0 := Floor(Mod(cell, 8) * sw), y0 := Floor((cell // 8) * sh)
        stamp := ++Gm.stampN
        seen := []
        for ci, c in [[ins, ins], [sw - ins - pw, ins], [ins, sh - ins - ph], [sw - ins - pw, sh - ins - ph]] {
            bit := 1 << (ci - 1)
            yy := Floor(y0 + c[2])
            Loop ph // 2 {
                row := (yy + 2 * (A_Index - 1)) * cap.w
                xx := Floor(x0 + c[1])
                Loop pw // 2 {
                    q := NumGet(cap.bits, (row + xx + 2 * (A_Index - 1)) * 4, "uint")
                    if NumGet(set, (q >> 19 & 31) << 10 | (q >> 11 & 31) << 5 | (q >> 3 & 31), "uchar")
                        continue
                    bin := (q >> 21 & 7) << 6 | (q >> 13 & 7) << 3 | (q >> 5 & 7)
                    if (NumGet(loc, bin * 2, "ushort") != stamp)
                        NumPut("ushort", stamp, loc, bin * 2), NumPut("uchar", bit, locM, bin), seen.Push(bin)
                    else
                        NumPut("uchar", NumGet(locM, bin, "uchar") | bit, locM, bin)
                }
            }
        }
        for bin in seen {
            if (ones[NumGet(locM, bin, "uchar") + 1] < 3)
                continue
            r := bin >> 6, g := bin >> 3 & 7, b := bin & 7
            Loop 3 {
                rr := r + A_Index - 2
                if (rr < 0 || rr > 7)
                    continue
                Loop 3 {
                    gg := g + A_Index - 2
                    if (gg < 0 || gg > 7)
                        continue
                    Loop 3 {
                        bb := b + A_Index - 2
                        if (bb >= 0 && bb <= 7)
                            NumPut("ushort", stamp, okB, (rr << 6 | gg << 3 | bb) * 2)
                    }
                }
            }
        }
        n := 0, d := 0, k := 0, kb := 0, mask := masks ? [] : ""
        Loop 22 {
            row := Floor(y0 + sh * (0.12 + 0.76 * (A_Index - 0.5) / 22)) * cap.w
            Loop 22 {
                q := NumGet(cap.bits, (row + Floor(x0 + sw * (0.12 + 0.76 * (A_Index - 0.5) / 22))) * 4, "uint")
                n++
                ink := !NumGet(set, (q >> 19 & 31) << 10 | (q >> 11 & 31) << 5 | (q >> 3 & 31), "uchar")
                if (ink && NumGet(okB, ((q >> 21 & 7) << 6 | (q >> 13 & 7) << 3 | (q >> 5 & 7)) * 2, "ushort") = stamp)
                    ink := false
                if masks
                    mask.Push(ink ? 1 : 0)
                if !ink
                    continue
                d++
                lum := (q >> 16 & 255) * 299 + (q >> 8 & 255) * 587 + (q & 255) * 114
                if (lum < 110000)
                    k++
                else if (lum > 200000)
                    kb++
            }
        }
        feats.Push({d: d / n, k: d ? (kb - k) / d : 0, mask: mask})
    }
    return feats
}

Learn(cap) {
    cnt := Buffer(32768, 0), last := Buffer(65536, 0)
    sw := Brd.w / 8, sh := Brd.h / 8, st := Max(1, Round(sw / 45)), id := 0
    Loop 32 {
        cell := 15 + A_Index, id++
        x0 := Floor(Mod(cell, 8) * sw), y0 := Floor((cell // 8) * sh)
        y := y0 + 0.04 * sh
        while (y < y0 + 0.96 * sh) {
            row := Floor(y) * cap.w, x := x0 + 0.04 * sw
            while (x < x0 + 0.96 * sw) {
                q := NumGet(cap.bits, (row + Floor(x)) * 4, "uint")
                bin := (q >> 19 & 31) << 10 | (q >> 11 & 31) << 5 | (q >> 3 & 31)
                if (NumGet(last, bin * 2, "ushort") != id) {
                    NumPut("ushort", id, last, bin * 2)
                    c := NumGet(cnt, bin, "uchar")
                    if (c < 255)
                        NumPut("uchar", c + 1, cnt, bin)
                }
                x += st
            }
            y += st
        }
    }
    set := Buffer(32768, 0)
    Loop 32768 {
        bin := A_Index - 1
        if (NumGet(cnt, bin, "uchar") < 2)
            continue
        r := bin >> 10, g := bin >> 5 & 31, b := bin & 31
        Loop 3 {
            rr := r + A_Index - 2
            if (rr < 0 || rr > 31)
                continue
            Loop 3 {
                gg := g + A_Index - 2
                if (gg < 0 || gg > 31)
                    continue
                Loop 3 {
                    bb := b + A_Index - 2
                    if (bb >= 0 && bb <= 31)
                        NumPut("uchar", 1, set, rr << 10 | gg << 5 | bb)
                }
            }
        }
    }
    Gm.bgSet := set
}

; The mark can land one whole square off, on lines that look like the board's own. It is only moved when
; that brings in pieces I can see clearly and leaves none behind, twice in a row. An effect that hides
; part of a good board must never move it.
FixMark() {
    a := BetterMark()
    if !IsObject(a)
        return false
    Sleep 250
    b := BetterMark()
    if (!IsObject(b) || a[1] != b[1] || a[2] != b[2])
        return false
    Note("The board mark was off, moved it from " Brd.x "," Brd.y " to " a[1] "," a[2])
    Brd.x := a[1], Brd.y := a[2]
    for k in ["X", "Y"]
        IniWrite Brd.%k%, Ini, "Board", k
    return true
}

BetterMark() {
    x := Brd.x, y := Brd.y, now := ReadPieces(, true), most := 0, spot := ""
    if (StrLen(RegExReplace(now, "[.?]")) >= 32)
        return ""
    ; the squares of a reading that lie in the row or column a move by dx, dy adds (or drops)
    Edge(raw, dx, dy) {
        out := ""
        Loop Parse raw {
            c := Mod(A_Index - 1, 8), r := (A_Index - 1) // 8
            if (dx = 1 && c = 7 || dx = -1 && c = 0 || dy = 1 && r = 7 || dy = -1 && r = 0)
                out .= A_LoopField
        }
        return out
    }
    for go in [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]] {        ; straight ones win a tie
            dx := go[1], dy := go[2], lost := Edge(now, -dx, -dy)
            if RegExMatch(lost, "[^.?]")
                continue
            Brd.x := x + Round(dx * Brd.w / 8), Brd.y := y + Round(dy * Brd.h / 8)
            raw := ReadPieces(, true), won := StrLen(RegExReplace(Edge(raw, dx, dy), "[.?]")), at := [Brd.x, Brd.y]
            Brd.x := x, Brd.y := y
            StrReplace(lost, "?", , , &fog), StrReplace(raw, "K", , true, &wk), StrReplace(raw, "k", , true, &bk)
            if (won > most && won > fog && wk < 2 && bk < 2)
                most := won, spot := at
        }
    return spot
}
SnapBoard() {
    if PanelSeen()
        Sleep 100
    m := Round(0.2 * Max(Brd.w, Brd.h))
    vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
    X := Max(vx, Brd.x - m), Y := Max(vy, Brd.y - m)
    W := Min(vx + vw, Brd.x + Brd.w + m) - X, H := Min(vy + vh, Brd.y + Brd.h + m) - Y
    cap := Grab(X, Y, W, H)
    lo := 0.75 * Min(Brd.w, Brd.h) / 8, hi := 1.3 * Max(Brd.w, Brd.h) / 8
    gx := FindLines(cap, true, lo, hi), gy := FindLines(cap, false, lo, hi)
    if (!gx || !gy || Abs(gx.s - gy.s) > 0.06 * Max(gx.s, gy.s))
        return false
    Brd.x := X + Round(gx.o), Brd.y := Y + Round(gy.o)
    Brd.w := Round(8 * gx.s), Brd.h := Round(8 * gy.s)
    return true
}

FindLines(cap, vert, lo, hi) {
    n := vert ? cap.w : cap.h, other := vert ? cap.h : cap.w
    hi := Min(hi, (n - 6) / 8)
    if (hi < lo)
        return ""
    P := []
    Loop n
        P.Push(0)
    j := 0
    while (j < other) {
        Loop n - 4 {
            i := A_Index + 1
            if vert
                a := NumGet(cap.bits, (j * cap.w + i - 2) * 4, "uint"), b := NumGet(cap.bits, (j * cap.w + i + 2) * 4, "uint")
            else
                a := NumGet(cap.bits, ((i - 2) * cap.w + j) * 4, "uint"), b := NumGet(cap.bits, ((i + 2) * cap.w + j) * 4, "uint")
            P[i + 1] += Abs((a >> 16 & 255) - (b >> 16 & 255)) + Abs((a >> 8 & 255) - (b >> 8 & 255)) + Abs((a & 255) - (b & 255))
        }
        j += 6
    }
    best := 0, bs := 0, bo := 0
    s := lo
    while (s <= hi) {
        o := 0
        while (o + 8 * s < n - 1) {
            sc := 0
            Loop 9
                sc += P[Round(o + (A_Index - 1) * s) + 1]
            if (sc > best)
                best := sc, bs := s, bo := o
            o += 2
        }
        s += 1
    }
    s0 := bs, o0 := bo, s := s0 - 1
    while (s <= s0 + 1) {
        o := o0 - 3
        while (o <= o0 + 3) {
            if (o >= 0 && o + 8 * s < n - 1) {
                sc := 0
                Loop 9
                    sc += P[Round(o + (A_Index - 1) * s) + 1]
                if (sc > best)
                    best := sc, bs := s, bo := o
            }
            o += 0.5
        }
        s += 0.25
    }
    avg := 0
    for v in P
        avg += v
    avg /= n
    return best > 9 * 2.5 * avg ? {s: bs, o: bo} : ""
}

Grab(x, y, w, h) => Capture(x, y, w, h)

Calibrate(f) {
    ds := []
    for v in f
        ds.Push(v.d)
    thD := FirstGap(ds, 8, 0.06)
    if (thD = "")
        return false
    top := [], bot := []
    for i, v in f
        if (v.d >= thD)
            (i <= 16 ? top : i > 48 ? bot : []).Push(v.k)
    if (top.Length < 12 || bot.Length < 12)
        return false
    ta := 0, ba := 0
    for v in top
        ta += v
    for v in bot
        ba += v
    highG := ta / top.Length > ba / bot.Length ? top : bot, lowG := highG = top ? bot : top
    thK := "", fewest := 99, room := -1
    for c in highG {
        for e in lowG {
            th := (c + e) / 2, bad := 0, gap := 9
            for v in highG
                bad += v < th, gap := Min(gap, Abs(v - th))
            for v in lowG
                bad += v >= th, gap := Min(gap, Abs(v - th))
            if (bad < fewest || (bad = fewest && gap > room))
                fewest := bad, room := gap, thK := th
        }
    }
    if (thK = "" || fewest > 2)
        return false
    Gm.thD := thD, Gm.thK := thK
    return true
}

FirstGap(vals, keep, need) {
    s := ""
    for v in vals
        s .= v ","
    sorted := StrSplit(Sort(RTrim(s, ","), "N D,"), ",")
    Loop sorted.Length - 1 {
        i := A_Index
        if (i >= keep && sorted.Length - i >= keep && sorted[i + 1] - sorted[i] >= need)
            return (sorted[i + 1] + sorted[i]) / 2
    }
    return ""
}

Classify(f) {
    s := ""
    for v in f
        s .= v.d < Gm.thD ? "." : v.k < Gm.thK ? "B" : "W"
    return s
}

class Capture {
    __New(x, y, w, h) {
        this.w := w, this.h := h
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        this.dc := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, bi)
        this.bmp := DllCall("CreateDIBSection", "ptr", this.dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.bits := bits
        this.old := DllCall("SelectObject", "ptr", this.dc, "ptr", this.bmp, "ptr")
        DllCall("BitBlt", "ptr", this.dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", sdc, "int", x, "int", y, "uint", 0x00CC0020)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
    }
    __Delete() {
        DllCall("SelectObject", "ptr", this.dc, "ptr", this.old)
        DllCall("DeleteObject", "ptr", this.bmp)
        DllCall("DeleteDC", "ptr", this.dc)
    }
}

; ---------------------------------------------------------------- the control panel
; ---------------------------------------------------------------- the window
; Everything is written down for a 940 x 784 window and grows with the screen. The menu is on top. Every page is a
; window of its own inside the big one, so a page can be made anew without touching the rest.
; ---------------------------------------------------------------- the look: one skin for every page, button, card and popup
class ZGui extends Gui {
    __New(opt, title, z) {
        super.__New(opt, title), this.z := z, this.deco := [], this.back := "", this.dirty := true, this.ox := 0, this.oy := 0, this.dy := 0, this.head := "", Skin.On(this)
    }
    SetFont(o := "", f?) => super.SetFont(ZOpt(o, this.z * 96 / A_ScreenDPI, true), f?)
    ; An empty box isn't a control: it gets painted into the background. A centred text with a colour behind it is a button.
    AddText(o := "", t := "") {
        if (t = "" && !InStr(o, "Center") && RegExMatch(o, "Background([0-9A-Fa-f]{6})", &c) && RegExMatch(o, "^x([\d.]+) y([\d.]+) w([\d.]+) h([\d.]+)", &m))
            return this.Paint(DecoCard.Bind(m[1], m[2], m[3], m[4], c[1]))
        btn := InStr(o, "Center") && InStr(o, "+0x200") && RegExMatch(o, "Background([0-9A-Fa-f]{6})", &c)
        x := super.AddText(ZOpt(btn ? StrReplace(o, " Center") : o, this.z, , this.dy) (btn ? " +0xD" : ""), t)      ; Center would undo the 0xD
        if btn {
            Skin.kind[x.Hwnd] := {k: "btn", win: this, icon: ""}
            if (IsObject(Ui) && Ui.HasProp("btn"))
                Ui.btn[x.Hwnd] := {ctl: x, col: c[1], hover: Skin.Hex(Skin.Lite(c[1], 0.14)), win: this, heat: 0}
        }
        return x
    }
    AddEdit(o := "", t?) => (this.Field(o), super.AddEdit(ZOpt(o, this.z, , this.dy), t?))
    AddListBox(o := "", t?) => (this.Field(o), this.Lines_(super.AddListBox(ZOpt(o, this.z, , this.dy) " +0x50", t?)))
    AddListView(o := "", t?) => (this.Field(o), Skin.Dark(super.AddListView(ZOpt(o, this.z, , this.dy), t?)))
    AddDropDownList(o := "", t?) => Skin.Dark(super.AddDropDownList(ZOpt(o " Background" Skin.T.card " c" Skin.T.txt, this.z, , this.dy), t?), "DarkMode_CFD")
    AddPicture(o := "", t?) => super.AddPicture(ZOpt(o, this.z, , this.dy), t?)
    AddButton(o := "", t?) => super.AddButton(ZOpt(o, this.z, , this.dy), t?)
    AddProgress(o := "", t := 0) {
        top := RegExMatch(o, "Range0-(\d+)", &m) ? Number(m[1]) : 100
        x := super.AddText(ZOpt(RegExReplace(o, "Range0-\d+"), this.z, , this.dy) " +0xD", String(t)), Skin.kind[x.Hwnd] := {k: "bar", win: this, top: Max(1, top)}
        return x
    }
    Field(o) {
        if (!InStr(o, "-VScroll") && RegExMatch(o, "^x(\d[\d.]*) y([\d.]+) w([\d.]+) h([\d.]+).*Background([0-9A-Fa-f]{6})", &m))
            this.Paint(DecoField.Bind(m[1], m[2], m[3], m[4], m[5]))
    }
    Lines_(c) => (SendMessage(0x1A0, 0, Round(19 * this.z), c), Skin.kind[c.Hwnd] := {k: "list", win: this}, Skin.Dark(c))
    Paint(fn) {
        this.deco.Push(fn), this.dirty := true
        return ""
    }
}

class Skin {
    static cb := 0, win := Map(), kind := Map(), big := "", T := "", icons := FileExist(A_WinDir "\Fonts\SegoeIcons.ttf") ? "Segoe Fluent Icons" : "Segoe MDL2 Assets"
    static On(g) {
        if !Skin.cb {
            Skin.cb := CallbackCreate(SkinProc, "F", 6), DllCall("LoadLibrary", "str", "comctl32"), DllCall("LoadLibrary", "str", "uxtheme")
            try DllCall(DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "uxtheme", "ptr"), "ptr", 135, "ptr"), "int", 2)     ; dark lists and scroll bars
        }
        Skin.T := IsObject(Ui) && Ui.HasProp("T") ? Ui.T : Themes.Has(UiTheme) ? Themes[UiTheme] : Themes["Spotify green"]
        Skin.win[g.Hwnd] := g, DllCall("comctl32\SetWindowSubclass", "ptr", g.Hwnd, "ptr", Skin.cb, "uptr", 1, "uptr", 0)
    }
    static Dark(c, name := "DarkMode_Explorer") {
        try DllCall("uxtheme\SetWindowTheme", "ptr", c.Hwnd, "wstr", name, "ptr", 0)
        return c
    }
    static Off() {                                              ; before it closes
        for h, g in Skin.win.Clone()
            DllCall("comctl32\RemoveWindowSubclass", "ptr", h, "ptr", Skin.cb, "uptr", 1)
    }
    static Num(c) => c is String ? Integer("0x" c) : c
    static Mix(a, b, k) {
        a := Skin.Num(a), b := Skin.Num(b)
        return Round((a >> 16) * (1 - k) + (b >> 16) * k) << 16 | Round((a >> 8 & 255) * (1 - k) + (b >> 8 & 255) * k) << 8 | Round((a & 255) * (1 - k) + (b & 255) * k)
    }
    static Lite(c, k) => Skin.Mix(c, k < 0 ? 0 : 0xFFFFFF, Abs(k))
    static Hot(c, k) => (c := Skin.Num(c), Min(255, Round((c >> 16) * k)) << 16 | Min(255, Round((c >> 8 & 255) * k)) << 8 | Min(255, Round((c & 255) * k)))
    static Hex(n) => Format("{:06X}", n)
    ; "MARK BOARD" becomes "Mark board". START and STOP stay loud.
    static Calm(t) {
        if (t ~= "[a-z]" || t ~= "  (START|STOP)$" || !(t ~= "[A-Z]{2}"))
            return t
        t := StrLower(t), t := RegExReplace(t, "\b(gifs?|ok|xp|f\d+)\b", "$U1"), t := StrReplace(t, "GIFS", "GIFs"), t := StrReplace(t, "chess.com", "Chess.com")
        return RegExReplace(t, "^([^a-z]*)([a-z])", "$1$U2")
    }
    static Free(b) {
        if IsObject(b)
            DllCall("SelectObject", "ptr", b.dc, "ptr", b.old), DllCall("DeleteObject", "ptr", b.br), DllCall("DeleteObject", "ptr", b.bm), DllCall("DeleteDC", "ptr", b.dc)
    }
    static Sheet(w, h) {
        bi := Buffer(40, 0), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, bi), dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        bm := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", 0, "ptr", 0, "uint", 0, "ptr")
        return {dc: dc, bm: bm, old: DllCall("SelectObject", "ptr", dc, "ptr", bm, "ptr"), br: 0, w: w, h: h}
    }
    static Pen(dc) {
        DllCall("gdiplus\GdipCreateFromHDC", "ptr", dc, "ptr*", &gr := 0), DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", gr, "int", 4)
        return gr
    }
    ; The big background that every page is a piece of.
    static Root(w, h, z, T) {
        Skin.Free(Skin.big), Skin.T := T, GBegin0(), b := Skin.big := Skin.Sheet(w, h), gr := Skin.Pen(b.dc), GFill(gr, Argb(T.bg), 0, 0, w, h), DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr)
    }
    ; What's behind everything on this window: its piece of the big one, with its cards on top.
    static Back(g) {
        rc := Buffer(16, 0), DllCall("GetClientRect", "ptr", g.Hwnd, "ptr", rc), w := NumGet(rc, 8, "int"), h := NumGet(rc, 12, "int")
        if (!w || !h)
            w := g.HasProp("bw") ? Round(g.bw * g.z) : 0, h := g.HasProp("bh") ? Round(g.bh * g.z) : 0
        if (!w || !h)
            return ""
        if (IsObject(g.back) && !g.dirty && g.back.w = w && g.back.h = h)
            return g.back
        b := Skin.Sheet(w, h), GBegin0()                        ; only counts once it's finished
        if (g.HasProp("paged") && IsObject(Skin.big))
            DllCall("BitBlt", "ptr", b.dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", Skin.big.dc, "int", g.ox, "int", g.oy, "uint", 0xCC0020)
        gr := Skin.Pen(b.dc), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", g.z, "float", g.z, "int", 0)
        if !(g.HasProp("paged") && IsObject(Skin.big))
            GFill(gr, Argb(Skin.T.card), 0, 0, w / g.z, h / g.z)
        if g.head
            k := Skin.big ? Ui.z / g.z : 1, DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", k, "float", k, "int", 0), (g.head)(gr), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", 1 / k, "float", 1 / k, "int", 0)
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", 0, "float", g.dy, "int", 0)
        for fn in g.deco
            fn(gr)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("GdiFlush"), b.br := DllCall("CreatePatternBrush", "ptr", b.bm, "ptr"), Skin.Free(g.back), g.back := b, g.dirty := false
        return b
    }
    ; The colours AHK gave this control: [text, behind].
    static Cols(win, dc, ctl) {
        br := DllCall("comctl32\DefSubclassProc", "ptr", win, "uint", 0x138, "ptr", dc, "ptr", ctl, "ptr"), lb := Buffer(16, 0), DllCall("GetObject", "ptr", br, "int", 16, "ptr", lb), f := DllCall("GetTextColor", "ptr", dc, "uint"), c := NumGet(lb, 4, "uint")
        return [(f & 255) << 16 | f & 0xFF00 | f >> 16 & 255, (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255, NumGet(lb, 0, "uint") = 1, br]
    }
    static Row(win, di, ctl, dc) {                              ; one line of a list
        i := NumGet(di, 8, "int"), on := NumGet(di, 16, "uint") & 1, x := NumGet(di, 40, "int"), y := NumGet(di, 44, "int"), w := NumGet(di, 48, "int") - x, h := NumGet(di, 52, "int") - y, z := Skin.win[win].z
        if (i < 0 || w < 1 || h < 1)
            return true
        s := Skin.Sheet(w, h), gr := Skin.Pen(s.dc), GFill(gr, Argb(Skin.T.card), 0, 0, w, h), a := Skin.Num(Skin.T.acc)
        if on
            GFill(gr, Argb(Skin.T.btn), 0, 0, w, h), GFill(gr, 0xFF000000 | a, 0, 0, 3 * z, h)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("GdiFlush"), n := SendMessage(0x18A, i, 0, ctl), t := Buffer(n * 2 + 4, 0), SendMessage(0x189, i, t, ctl), q := Buffer(16), NumPut("int", Round(8 * z), "int", 0, "int", w, "int", h, q)
        old := DllCall("SelectObject", "ptr", s.dc, "ptr", SendMessage(0x31, 0, 0, ctl), "ptr"), c := Skin.Num(on ? "FFFFFF" : Skin.T.txt), DllCall("SetTextColor", "ptr", s.dc, "uint", (c & 255) << 16 | c & 0xFF00 | c >> 16), DllCall("SetBkMode", "ptr", s.dc, "int", 1)
        DllCall("DrawTextW", "ptr", s.dc, "ptr", t, "int", -1, "ptr", q, "uint", 0x924), DllCall("SelectObject", "ptr", s.dc, "ptr", old), DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", s.dc, "int", 0, "int", 0, "uint", 0xCC0020), Skin.Free(s)
        return true
    }
    static Item(win, di) {
        ctl := NumGet(di, 24, "ptr"), dc := NumGet(di, 32, "ptr"), w := NumGet(di, 48, "int"), h := NumGet(di, 52, "int")
        if (!Skin.kind.Has(ctl) || !Skin.win.Has(win) || w < 1 || h < 1)
            return false
        if (Skin.kind[ctl].k = "list")
            return Skin.Row(win, di, ctl, dc)
        k := Skin.kind[ctl], g := Skin.win[win], b := Skin.Back(g), z := g.z, s := Skin.Sheet(w, h), rc := Buffer(16), DllCall("GetWindowRect", "ptr", ctl, "ptr", rc), DllCall("ScreenToClient", "ptr", win, "ptr", rc)
        if IsObject(b)
            DllCall("BitBlt", "ptr", s.dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", b.dc, "int", NumGet(rc, 0, "int"), "int", NumGet(rc, 4, "int"), "uint", 0xCC0020)
        col := Skin.Cols(win, s.dc, ctl), n := DllCall("GetWindowTextLengthW", "ptr", ctl) + 1, t := Buffer(n * 2 + 2, 0), DllCall("GetWindowTextW", "ptr", ctl, "ptr", t, "int", n), txt := StrGet(t, "UTF-16"), gr := Skin.Pen(s.dc)
        if (k.k = "say") {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("GdiFlush"), DllCall("SetBkMode", "ptr", s.dc, "int", 1), old := DllCall("SelectObject", "ptr", s.dc, "ptr", SendMessage(0x31, 0, 0, ctl), "ptr"), q := Buffer(16, 0), NumPut("int", w, q, 8), high := DllCall("DrawTextW", "ptr", s.dc, "wstr", txt, "int", -1, "ptr", q, "uint", 0xC10)
            NumPut("int", 0, "int", Max(0, (h - high) // 2), "int", w, "int", h, q), DllCall("DrawTextW", "ptr", s.dc, "wstr", txt, "int", -1, "ptr", q, "uint", 0x810), DllCall("SelectObject", "ptr", s.dc, "ptr", old)
        } else if (k.k = "bar") {
            v := Max(0, Min(1, (IsNumber(txt) ? txt : 0) / k.top)), GFill(gr, 0xFF000000 | col[2], 0, 0, w, h)
            if (v * w > 1)
                GPill(gr, 0, 0, v * w, h, 0, 0xFF000000 | col[1], 0xFF000000 | Skin.Lite(col[1], 0.35), true)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr)
        } else {
            bt := IsObject(Ui) && Ui.HasProp("btn") && Ui.btn.Has(ctl) ? Ui.btn[ctl] : "", heat := bt ? bt.heat : 0, base := bt ? Skin.Mix(bt.col, bt.hover, heat) : col[2], T := Skin.T, acc := Skin.Num(T.acc)
            go := !k.HasProp("raw") && bt && bt.col = "1E7A52"          ; the main button, or the choice that's on: in the theme's colour
            if k.HasProp("nav") {
                if (k.on || heat)
                    GFill(gr, Argb(T.btn, k.on ? 255 : Round(150 * heat)), 0, 0, w, h)
                GText(gr, k.icon, 8 * z, 0, 20 * z, h, k.on ? 0xFF000000 | acc : 0xFF000000 | Skin.Mix(T.dim, T.txt, heat), 16 * z, Skin.icons)
            } else if !k.HasProp("plain")
                GFill(gr, 0xFF000000 | (go ? Skin.Mix(acc, Skin.Lite(acc, acc = 0xFFFFFF ? -0.18 : 0.22), heat) : base), 0, 0, w, h)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("GdiFlush"), DllCall("SetBkMode", "ptr", s.dc, "int", 1), old := DllCall("SelectObject", "ptr", s.dc, "ptr", SendMessage(0x31, 0, 0, ctl), "ptr")
            Say_(t_, x1, x2, how) => (q := Buffer(16), NumPut("int", Round(x1), "int", 0, "int", Round(x2), "int", h, q), DllCall("DrawTextW", "ptr", s.dc, "wstr", t_, "int", -1, "ptr", q, "uint", how))
            if k.HasProp("nav")
                Say_(k.name, 33 * z, w, 0x124)
            else if k.HasProp("plain")
                q := Buffer(16), NumPut("int", 0, "int", Round(2 * z), "int", w, "int", h, q), DllCall("DrawTextW", "ptr", s.dc, "wstr", txt, "int", -1, "ptr", q, "uint", 0)
            else {
                if go
                    c := Skin.Num(T.on), DllCall("SetTextColor", "ptr", s.dc, "uint", (c & 255) << 16 | c & 0xFF00 | c >> 16)
                Say_(Skin.Calm(txt), 0, w, 0x125)
            }
            DllCall("SelectObject", "ptr", s.dc, "ptr", old)
        }
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", s.dc, "int", 0, "int", 0, "uint", 0xCC0020), Skin.Free(s)
        return true
    }
}
SkinProc(win, msg, wp, lp, id, data) {
    if !(msg = 0x2B || msg = 0x14 || msg = 0x138 || msg = 0x82)
        return DllCall("comctl32\DefSubclassProc", "ptr", win, "uint", msg, "ptr", wp, "ptr", lp, "ptr")
    was := A_IsCritical, Critical(-1)                           ; nothing gets in between while it draws
    try
        return SkinDo(win, msg, wp, lp)
    finally
        Critical(was)
}
SkinDo(win, msg, wp, lp) {
    try switch msg {
        case 0x2B:
            if Skin.Item(win, lp)
                return 1
        case 0x14:
            if (Skin.win.Has(win) && IsObject(b := Skin.Back(Skin.win[win]))) {
                old := DllCall("SaveDC", "ptr", wp), rc := Buffer(16), c := DllCall("GetWindow", "ptr", win, "uint", 5, "ptr")
                while c {                                       ; around the buttons, never over them
                    if DllCall("IsWindowVisible", "ptr", c)
                        DllCall("GetWindowRect", "ptr", c, "ptr", rc), DllCall("MapWindowPoints", "ptr", 0, "ptr", win, "ptr", rc, "uint", 2), DllCall("ExcludeClipRect", "ptr", wp, "int", NumGet(rc, 0, "int"), "int", NumGet(rc, 4, "int"), "int", NumGet(rc, 8, "int"), "int", NumGet(rc, 12, "int"))
                    c := DllCall("GetWindow", "ptr", c, "uint", 2, "ptr")
                }
                DllCall("BitBlt", "ptr", wp, "int", 0, "int", 0, "int", b.w, "int", b.h, "ptr", b.dc, "int", 0, "int", 0, "uint", 0xCC0020), DllCall("RestoreDC", "ptr", wp, "int", old)
                return 1
            }
        case 0x138:
            g := Skin.win[win], c := Skin.Cols(win, wp, lp)
            if ((c[3] || c[2] = Skin.Num(g.BackColor)) && IsObject(b := Skin.Back(g))) {
                rc := Buffer(16), pt := Buffer(8, 0), DllCall("GetWindowRect", "ptr", lp, "ptr", rc), DllCall("ScreenToClient", "ptr", win, "ptr", rc), DllCall("GetViewportOrgEx", "ptr", wp, "ptr", pt)
                DllCall("SetBkMode", "ptr", wp, "int", 1), DllCall("SetBrushOrgEx", "ptr", wp, "int", NumGet(pt, 0, "int") - NumGet(rc, 0, "int"), "int", NumGet(pt, 4, "int") - NumGet(rc, 4, "int"), "ptr", 0)
                return b.br
            }
            return c[4]
        case 0x82:
            DllCall("comctl32\RemoveWindowSubclass", "ptr", win, "ptr", Skin.cb, "uptr", 1)
            if Skin.win.Has(win) {
                g := Skin.win.Delete(win), Skin.Free(g.back), g.back := "", g.deco := []
                for m in [Skin.kind, IsObject(Ui) && Ui.HasProp("btn") ? Ui.btn : Map()] {
                    gone := []
                    for h, k in m
                        if (k.win = g)
                            gone.Push(h)
                    for h in gone
                        m.Delete(h)
                }
            }
    }
    return DllCall("comctl32\DefSubclassProc", "ptr", win, "uint", msg, "ptr", wp, "ptr", lp, "ptr")
}
GBegin0() {                                                     ; wakes the drawing part up
    static did := false
    if !did
        b := GBegin(4, 4), DllCall("gdiplus\GdipDeleteGraphics", "ptr", b[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", b[1]), did := true
}
; Puts what's behind a picture into it, so it has no box around it.
BackDraw(gr, W, x, y, wide, h) {
    b := Skin.Back(W)
    if !IsObject(b)
        return GFill(gr, Argb(Skin.T.bg), 0, 0, wide, h)
    DllCall("gdiplus\GdipFlush", "ptr", gr, "int", 1), DllCall("gdiplus\GdipGetDC", "ptr", gr, "ptr*", &dc := 0)
    DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Round(wide * W.z) + 1, "int", Round(h * W.z) + 1, "ptr", b.dc, "int", Round(x * W.z), "int", Round((y + W.dy) * W.z), "uint", 0xCC0020), DllCall("gdiplus\GdipReleaseDC", "ptr", gr, "ptr", dc)
}
GShape(x, y, w, h, r) {
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pa := 0), d := 0.1      ; everything has square corners
    for a in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
        DllCall("gdiplus\GdipAddPathArc", "ptr", pa, "float", a[1], "float", a[2], "float", d, "float", d, "float", a[3], "float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "ptr", pa)
    return pa
}
GLineBrush(x1, y1, x2, y2, a, b) {
    p := Buffer(16), NumPut("float", x1, "float", y1, "float", x2, "float", y2, p), DllCall("gdiplus\GdipCreateLineBrush", "ptr", p, "ptr", p.Ptr + 8, "uint", a, "uint", b, "int", 3, "ptr*", &br := 0)
    return br
}
; A rounded box that goes from one colour to another, down or sideways.
GPill(gr, x, y, w, h, r, a, b, side := false) {
    if (w <= 0 || h <= 0)
        return
    pa := GShape(x, y, w, h, r), br := side ? GLineBrush(x - 1, 0, x + w + 1, 0, a, b) : GLineBrush(0, y - 1, 0, y + h + 1, a, b), DllCall("gdiplus\GdipFillPath", "ptr", gr, "ptr", br, "ptr", pa), DllCall("gdiplus\GdipDeleteBrush", "ptr", br), DllCall("gdiplus\GdipDeletePath", "ptr", pa)
}
GGrad(gr, x, y, w, h, r, a, b) => (br := GLineBrush(0, y - 1, 0, y + h + 1, a, b), DllCall("gdiplus\GdipFillRectangle", "ptr", gr, "ptr", br, "float", x, "float", y, "float", w, "float", h), DllCall("gdiplus\GdipDeleteBrush", "ptr", br))
GEdge(gr, x, y, w, h, r, argb, thick := 1) => (pa := GShape(x, y, w, h, r), DllCall("gdiplus\GdipCreatePen1", "uint", argb, "float", thick, "int", 2, "ptr*", &pn := 0), DllCall("gdiplus\GdipDrawPath", "ptr", gr, "ptr", pn, "ptr", pa), DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeletePath", "ptr", pa))
; A soft light: bright in the middle, gone at the edge.
GGlow(gr, cx, cy, r, argb, ry := 0) {
    ry := ry ? ry : r, DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pa := 0), DllCall("gdiplus\GdipAddPathEllipse", "ptr", pa, "float", cx - r, "float", cy - ry, "float", r * 2, "float", ry * 2), DllCall("gdiplus\GdipCreatePathGradientFromPath", "ptr", pa, "ptr*", &br := 0)
    DllCall("gdiplus\GdipSetPathGradientCenterColor", "ptr", br, "uint", argb), DllCall("gdiplus\GdipSetPathGradientSurroundColorsWithCount", "ptr", br, "uint*", argb & 0xFFFFFF, "int*", 1), DllCall("gdiplus\GdipSetPathGradientSigmaBlend", "ptr", br, "float", 1, "float", 1)
    DllCall("gdiplus\GdipFillPath", "ptr", gr, "ptr", br, "ptr", pa), DllCall("gdiplus\GdipDeleteBrush", "ptr", br), DllCall("gdiplus\GdipDeletePath", "ptr", pa)
}
; A picture that's a card itself, and one with round corners.
PanelBack(gr, W, x, y, wide, h) => GFill(gr, Argb(Skin.T.card), 0, 0, wide, h)
GClip(gr, wide, h, r) => (pa := GShape(0, 0, wide, h, r), DllCall("gdiplus\GdipSetClipPath", "ptr", gr, "ptr", pa, "int", 0), DllCall("gdiplus\GdipDeletePath", "ptr", pa))
; A card: one flat box.
DecoCard(x, y, w, h, col, gr) => GFill(gr, Argb(col), x, y, w, h)
Glass(gr, x, y, w, h, r, col) => GFill(gr, Argb(col), x, y, w, h)
DecoField(x, y, w, h, col, gr) => (GFill(gr, Argb(col), x - 5, y - 3, w + 10, h + 6), GEdge(gr, x - 4.5, y - 2.5, w + 9, h + 5, 0, 0x2CFFFFFF))
; A popup: a line in its colour on top.
DecoPop(w, h, icon, col, gr) => (GFill(gr, Argb(col), 0, 0, w, 4), GEdge(gr, 0.5, 0.5, w - 1, h - 1, 0, 0x30FFFFFF))
; The top of a page: its sign, a big name and what it's about.
DecoHead(icon, txt, says, gr) => (GText(gr, Chr(icon), 22, 16, 48, 52, Argb(Skin.T.acc), 34, Skin.icons), GText(gr, txt, 80, 12, 700, 36, 0xFFFFFFFF, 27, "Segoe UI", 0, 1), GText(gr, says, 81, 46, 770, 22, Argb(Skin.T.dim), 13, "Segoe UI", 0, 1))
; A soft light under a button.
GUnder(gr, x, y, w, h, col) {
    Loop 14
        GFill(gr, Argb(col, Round(9 - A_Index * 0.5)), x - A_Index * 1.3, y + 4 - A_Index * 0.9, w + A_Index * 2.6, h + A_Index * 1.8)
}
; The places and sizes in these options, z times as big. For a font only its size.
ZOpt(o, z, font := false, dy := 0) {
    out := ""
    for p in StrSplit(o, " ") {
        if font
            p := RegExMatch(p, "^s([\d.]+)$", &m) ? "s" Max(6, Floor(m[1] * z + 0.35)) : p
        else if RegExMatch(p, "^([xywh])(\d+(\.\d+)?)$", &m)
            p := m[1] Round((m[2] + (m[1] = "y" ? dy : 0)) * z)
        out .= (out = "" ? "" : " ") p
    }
    return out
}

; As big as fits nicely on the smallest screen, so it can be put on any of them.
UiZoom() {
    fit := 9
    Loop MonitorGetCount()
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b), fit := Min(fit, (r - l) * 0.75 / 940, (b - t - 40) * 0.95 / 784)
    fit := Max(0.7, Min(1.5, fit))
    return UiSize = "Small" ? Max(0.65, fit * 0.8) : UiSize = "Big" ? Min(1.7, fit * 1.12) : fit
}

; How much room a window that fills the screen has inside: [wide, high]. The screen is the one the window was on.
FullRoom() {
    n := MonitorGetPrimary(), px := IniRead(Ini, "Panel", "BigX", ""), py := IniRead(Ini, "Panel", "BigY", "")
    if (IsInteger(px) && IsInteger(py))
        Loop MonitorGetCount()
            MonitorGet(A_Index, &l, &t, &r, &b), n := px + 100 >= l && px + 100 < r && py + 20 >= t && py + 20 < b ? A_Index : n
    MonitorGetWorkArea(n, &l, &t, &r, &b)
    return [r - l, b - t - SysGet(4)]
}
; To the full screen or back. Everything is drawn anew in the new size, on the page that was open.
FullSwap(on) {
    global UiFull
    if (!IsObject(Ui) || Ui.small || on = !!UiFull)
        return
    if GetKeyState("LButton", "P")                              ; still being dragged off the top
        return SetTimer(FullSwap.Bind(on), -60)
    page := Ui.page, UiFull := on ? 1 : 0, IniWrite(UiFull, Ini, "Settings", "Full"), said := Ui.status.Value, UiRebuild(), page = "home" ? UiStatus(said) : NavGo(page)
}
; Back on the screen the way it was: a full window stays full.
UiBack() => UiFull ? DllCall("ShowWindow", "ptr", Ui.Hwnd, "int", 8) : Ui.Show("NoActivate")

UiInit() {
    global Ui
    T := Themes.Has(UiTheme) ? Themes[UiTheme] : Themes["Spotify green"], z := UiZoom(), wide := Round(940 * z), high := Round(784 * z), was := [wide, high]
    if UiFull                                                   ; as big as the screen it's on lets it be, in the middle
        room := FullRoom(), wide := room[1], high := room[2], z := Min(wide / 940, high / 784)
    Ui := ZGui("-DPIScale +MaximizeBox +MinimizeBox", "Chess Player", z), Ui.padY := Max(0, (high - 784 * z) / 2)
    Ui.wide := UiFull && wide / z >= 1250, Ui.PW := Ui.wide ? Min(wide / z, 1760) : 940      ; room for a board next to the page
    Ui.BackColor := T.bg, Ui.btn := Map(), Ui.shown := false, Ui.T := T, Ui.col := T, Ui.nav := Map(), Ui.cur := "", Ui.page := "", Ui.mini := "", Ui.small := false, Ui.auto_ := false
    Ui.OnEvent("Close", (*) => ExitApp()), Ui.OnEvent("Size", (g, how, *) => how != -1 && g.shown && !Ui.small && (how = 1) != !!UiFull ? SetTimer(FullSwap.Bind(how = 1), -10) : 0)

    Ui.paged := true, Ui.bw := wide / z, Ui.bh := high / z, Skin.Root(wide, high, z, T)

    ; the menu
    Ui.Paint((gr) => GText(gr, T.icon, 16 + (Ui.bw - Ui.PW) / 2, 10, 44, 44, Argb(T.acc), 34, T.iconFont)), x := 66 + (Ui.bw - Ui.PW) / 2
    for b in [["home", 0xE80F, "Home", 78], ["style", 0xE945, "Play style", 101], ["gameplay", 0xE713, "Gameplay", 107], ["theme", 0xE790, "Theme", 86], ["profile", 0xE77B, "Profile", 84], ["games", 0xE768, "Games", 85], ["openings", 0xE82D, "Openings", 105], ["awards", 0xE734, "Achievements", 133], ["other", 0xE712, "Other", 80]] {
        Ui.SetFont("s10 Bold c" T.dim, "Segoe UI")
        c := UiBtn(Ui, x, 12, b[4], 40, b[3], NavGo.Bind(b[1]), T.card, T.btnH), Ui.nav[b[1]] := c, k := Skin.kind[c.Hwnd], k.nav := true, k.on := false, k.icon := Chr(b[2]), k.name := b[3], x += b[4] + 2
    }
    HomeMake(T), MiniMake(T)
    UiStats(), UiMode(), UiQueue(), UiRun(), UiBoard(), ClockShow(), LevelShow(), PageShow(Ui.home)
    if Locked()
        LoginOpen()
    UiStatus(Brd.w ? "Ready. Press " T.go " when a bot game is open." : "Hi! Mark the board first: press MARK BOARD, then " T.go ".")
    OnMessage(0x201, UiDrag), OnMessage(0x200, UiHover), OnMessage(0x204, DrawStart), OnMessage(0x201, DrawClear), OnMessage(0x3, PanelMoved)

    Ui.Show(Format("Hide w{} h{}", was*)), WinGetPos(, , &ww, &wh, Ui.Hwnd)
    px := IniRead(Ini, "Panel", "BigX", ""), py := IniRead(Ini, "Panel", "BigY", "")
    if !(IsInteger(px) && IsInteger(py) && OnScreen(px, py, ww)) {
        MonitorGetWorkArea(MonitorGetPrimary(), &l, &t_, &r, &b_), px := l + (r - l - ww) // 2, py := t_ + Max(0, (b_ - t_ - wh) // 2)
        if Covers(px, py, ww, wh) && IsObject(at := SpotFor(ww, wh))
            px := at[1], py := at[2]
    }
    DarkBar(Ui), quiet := IniRead(Ini, "Resume", "At", "") != ""
    if UiFull
        WinMove(px, py, , , Ui.Hwnd), DllCall("ShowWindow", "ptr", Ui.Hwnd, "int", 3), quiet ? 0 : WinActivate(Ui.Hwnd)
    else
        Ui.Show(Format("x{} y{}{}", px, py, quiet ? " NoActivate" : ""))
    Ui.shown := true
    if Ui.HasProp("home")
        PanelSeen(), SetTimer(PanelSeen, 500)
}

UiBtn(W, x, y, wide, h, label, fn, col, hover) {
    b := W.AddText(Format("x{} y{} w{} h{} Center +0x200 Background{}", x, y, wide, h, col), label), b.OnEvent("Click", fn)
    Ui.btn[b.Hwnd] := {ctl: b, col: col, hover: hover, win: W, heat: 0}
    return b
}
UiLit(c, on) {
    b := Ui.btn[c.Hwnd], b.col := on ? "1E7A52" : Ui.T.btn, b.hover := on ? "26996A" : Ui.T.btnH
    c.SetFont("c" (on ? "FFFFFF" : Ui.T.txt)), c.Opt("Background" b.col), c.Redraw()
}

; ---------------------------------------------------------------- pages
PageStart(name, w, h, top := 0) {
    h += top, slot := Max(w, 880), z := Ui.z * Min(slot / w, 720 / h, 1.4), room := Ui.wide && w <= 880      ; on a wide screen: at the left, the live board is next to it
    g := ZGui("-Caption -DPIScale +Parent" Ui.Hwnd, "Chess Player - " name, z), g.BackColor := Ui.T.bg, g.name := name, g.bw := w, g.bh := h, g.paged := true, g.dy := top, g.side := room && name != "home"
    g.ox := Round(room ? ((Ui.bw - Ui.PW) / 2 + 440) * Ui.z - w * z / 2 : (Ui.bw * Ui.z - Round(w * z)) / 2), g.oy := Round(Ui.padY + 64 * Ui.z + (720 * Ui.z - Round(h * z)) / 2)
    return g
}
PageShow(W) {
    old := Ui.cur, Ui.cur := W, Ui.page := W.name, z := Ui.z, k := Map("moments", "games", "person", "profile", "login", "profile", "edit", "profile", "admin", "profile", "colour", "theme")
    ww := Round(W.bw * W.z), hh := Round(W.bh * W.z), top := k.Has(W.name) ? k[W.name] : W.name
    W.Show(Format("x{} y{} w{} h{} NoActivate", W.ox, W.oy, ww, hh)), SideShow(W.side)
    if (IsObject(old) && old != W) {
        if (old = Ui.home)
            old.Hide()
        else {
            gone := []
            for hwnd, b in Ui.btn
                if (b.win = old)
                    gone.Push(hwnd)
            for hwnd in gone
                Ui.btn.Delete(hwnd)
            try old.Destroy()
        }
    }
    for name, c in Ui.nav {
        on := name = top, Skin.kind[c.Hwnd].on := on, c.SetFont("c" (on ? "FFFFFF" : Ui.T.dim)), c.Redraw()
    }
}
NavGo(name, *) {
    if !IsObject(Ui)
        return
    if Locked()
        return Ui.page = "login" ? 0 : LoginOpen()                ; what's typed there stays
    switch name {
        case "home": PageShow(Ui.home)
        case "style": StylePage()
        case "gameplay": GameplayPage()
        case "theme": ThemePage()
        case "profile": ProfileOpen()
        case "games": GamesMine()
        case "openings": OpeningsPage()
        case "awards": AwardsOpen()
        case "other": OtherPage()
        case "admin": AdminPage()
    }
}
; Made anew, if that's the page that's open.
PageAgain(name) {
    if (IsObject(Ui) && Ui.page = name)
        SetTimer(NavGo.Bind(name), -10)
}

HomeMake(T) {
    W := Ui.home := PageStart("home", Ui.wide ? Ui.PW : 880, 720), Ui.hot := Map(), full := Ui.wide, Ui.boardS := 64
    if full {                                                   ; what you do on the left, a big board in the middle, what it thinks on the right
        Ui.boardS := Min(87, Floor((Ui.PW - 96 - 540) / 8)), B := Ui.boardS * 8, D := (Ui.PW - 96 - B) / 2, L := 24, M := 48 + D, R := 72 + D + B, half := (D - 8) / 2
        P := {say: [L, 8, D, 92], board: [M, 8, B, B], win: [R, 8], best: [R, 116, half], moves: [R, 180, D, B - 236], taken: [R, B - 48, D, 56], res: [L, 186, (D - 16) / 3, 44], streak: 240, count: 261, info: 282, lvl: 112, run: [L, B - 102, D, 110]
            , btn: [[L, B - 330, half], [L + half + 8, B - 330, half], [L, B - 274, half], [L + half + 8, B - 274, half], [L, B - 218, half], [L, B - 162, D], [L + half + 8, B - 218, half]], high: 48}
    } else
        L := 564, D := 292, P := {say: [24, 20, 832, 50], board: [24, 84, 512, 512], win: [564, 84], best: [564, 192, 142], moves: [564, 256, 292, 106], taken: [564, 370, 292, 48], res: [564, 426, 92, 36], streak: 470, count: 490, info: 510, lvl: 541, run: [564, 610, 292, 90]
            , btn: [[24, 610, 122], [154, 610, 122], [284, 610, 122], [414, 610, 122], [24, 659, 165], [197, 659, 166], [371, 659, 165]], high: 41}
    At_(x, y, wide, high) => Format("x{} y{} w{} h{}", x, y, wide, high)
    x := P.win[1], y := P.win[2], x2 := P.best[1] + P.best[3] + 8, y2 := P.best[2]
    W.Paint(Look_)
    Look_(gr) {
        for c in [[P.win[1], P.win[2], D, 100], [P.best[1], P.best[2], P.best[3], 56], [P.best[1] + P.best[3] + 8, P.best[2], P.best[3], 56], P.moves]
            GFill(gr, Argb(T.card), c*)
        if full
            GFill(gr, Argb(T.card), P.say*)
        if !Gm.running
            GUnder(gr, P.run[1], P.run[2], P.run[3], P.run[4], T.acc)
    }
    W.SetFont("s12 Bold c" T.txt, "Segoe UI"), Ui.status := W.AddText((full ? At_(P.say[1] + 14, P.say[2] + 4, P.say[3] - 28, P.say[4] - 8) : At_(P.say*)) " +0xD", ""), Skin.kind[Ui.status.Hwnd] := {k: "say", win: W}
    Ui.boardPic := W.AddPicture(At_(P.board*))

    W.SetFont("s9 Bold c" T.dim), Ui.evalLbl := W.AddText(At_(x + 14, y + 9, 150, 18), "WIN CHANCE"), W.SetFont("s12 Bold c" T.txt), Ui.clock := W.AddText(At_(x + D - 156, y + 6, 144, 23) " Right", ""), Ui.clock.col := ""
    W.SetFont("s30 Bold c" T.txt, "Segoe UI"), Ui.eval := W.AddText(At_(x + 12, y + 24, D - 22, 54), "50%")
    Ui.bar := W.AddProgress(At_(x + 14, y + 82, D - 28, 8) " Range0-1000 c" T.acc " Background" T.line, 500)
    W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(At_(x + 12, y2 + 6, P.best[3] - 18, 16), "YOUR BEST"), W.AddText(At_(x2 + 12, y2 + 6, P.best[3] - 18, 16), "THEIR BEST")
    W.SetFont("s13 Bold c" T.txt), Ui.best := W.AddText(At_(x + 12, y2 + 22, P.best[3] - 16, 28), "-"), Ui.theirs := W.AddText(At_(x2 + 12, y2 + 22, P.best[3] - 16, 28), "-")
    W.SetFont("s12 Norm c" T.txt, "Consolas"), Ui.moves := W.AddEdit(At_(P.moves[1] + 12, P.moves[2] + 9, P.moves[3] - 20, P.moves[4] - 18) " ReadOnly -E0x200 -VScroll Background" T.card, "")
    Ui.taken := W.AddPicture(At_(P.taken*)), Ui.taken.wide := P.taken[3], Ui.taken.high := P.taken[4]
    r := P.res, W.SetFont("s11 Bold c" T.txt, "Segoe UI"), Ui.wins := UiBtn(W, r[1], r[2], r[3], r[4], "", (*) => AddResult("Wins"), T.btn, T.btnH)
    Ui.losses := UiBtn(W, r[1] + r[3] + 8, r[2], r[3], r[4], "", (*) => AddResult("Losses"), T.btn, T.btnH), Ui.draws := UiBtn(W, r[1] + r[3] * 2 + 16, r[2], r[3], r[4], "", (*) => AddResult("Draws"), T.btn, T.btnH)
    for c, which in Map(Ui.wins, "Wins", Ui.losses, "Losses", Ui.draws, "Draws")
        c.OnEvent("ContextMenu", TakeOne.Bind(which))
    TakeOne(which, *) => AddResult(which, -1)
    W.SetFont("s10 Norm c" T.dim), Ui.streak := W.AddText(At_(L, P.streak, D, 19), ""), Ui.info := W.AddText(At_(L, P.info, D, 20) " +0x80", "Engine starts with the first game")
    W.SetFont("s10 Bold c" T.txt), Ui.count := W.AddText(At_(L, P.count, D, 19), "")
    W.SetFont("s9 Bold c" T.txt), Ui.lvl := UiBtn(W, L, P.lvl, D, 38, "", NavGo.Bind("profile"), T.card, T.btnH), Skin.kind[Ui.lvl.Hwnd].plain := true
    Ui.lvlBar := W.AddProgress(At_(L, P.lvl + 41, D, 8) " Range0-1000 c" T.acc " Background" T.line, 0)

    W.SetFont("s19 Bold cFFFFFF"), Ui.run := UiBtn(W, P.run[1], P.run[2], P.run[3], P.run[4], "", (*) => ToggleRun(), "1E7A52", "26996A")
    W.SetFont("s10 Bold c" T.txt), made := []
    for i, b in [["MARK BOARD", (*) => UiMarkHelp()], ["HINT", (*) => NextHint()], ["AUTOMATIC", (*) => SetMode("Auto")], ["MANUAL", (*) => SetMode("Manual")], ["", (*) => QueueToggle()], ["CLEAR QUEUE BUTTONS", (*) => QueueClear()], ["SMALL WINDOW", (*) => UiSmall(true)]]
        made.Push(UiBtn(W, P.btn[i][1], P.btn[i][2], P.btn[i][3], P.high, b[1], b[2], T.btn, T.btnH))
    Ui.auto := made[3], Ui.manual := made[4], Ui.queue := made[5], SideMake(T)
}
; Full screen on a wide screen: the live board and START next to every page that has no big board of its own.
SideMake(T) {
    Ui.side := ""
    if !Ui.wide
        return
    S := Min(65, Floor((Ui.PW - 904) / 8)), B := S * 8, top := (720 - B - 192) / 2
    W := ZGui("-Caption -DPIScale +Parent" Ui.Hwnd, "Chess Player - side", Ui.z), W.BackColor := T.bg, W.name := "side", W.bw := B, W.bh := 720, W.paged := true, W.dy := 0, W.S := S, W.on := false
    W.ox := Round(((Ui.bw + Ui.PW) / 2 - 24 - B - Max(0, Ui.PW - 904 - B) / 2) * Ui.z), W.oy := Round(Ui.padY + 64 * Ui.z), W.Paint((gr) => GFill(gr, Argb(T.card), 0, top, B, 56))
    W.SetFont("s12 Bold c" T.txt, "Segoe UI"), W.status := W.AddText(Format("x14 y{} w{} h48 +0xD", top + 4, B - 28), ""), Skin.kind[W.status.Hwnd] := {k: "say", win: W}
    W.board := W.AddPicture(Format("x0 y{} w{} h{}", top + 68, B, B)), W.SetFont("s16 Bold cFFFFFF"), W.taken := W.AddPicture(Format("x0 y{} w{} h40", top + B + 76, B)), W.taken.wide := B, W.taken.high := 40, W.run := UiBtn(W, 0, top + B + 128, B, 64, "", (*) => ToggleRun(), "1E7A52", "26996A"), Ui.side := W
}
SideShow(on) {
    W := Ui.side
    if (!IsObject(W) || W.on = on)
        return
    W.on := on, UiBoard()                                       ; only the board you can see is drawn
    if on
        W.Show(Format("x{} y{} w{} h{} NoActivate", W.ox, W.oy, Round(W.bw * W.z), Round(W.bh * W.z)))
    else
        W.Hide()
}

; A setting: what it is and what it does on the left, its choices on the right.
RowMake(W, y, name, says, h := 66) {
    T := Ui.T
    W.AddText(Format("x24 y{} w832 h{} Background{}", y, h, T.card))
    W.SetFont("s12 Bold c" T.txt, "Segoe UI"), W.AddText(Format("x42 y{} w290 h24 BackgroundTrans", y + h / 2 - 23), name)
    W.SetFont("s9 Norm c" T.dim), W.AddText(Format("x42 y{} w300 h18 BackgroundTrans", y + h / 2 + 3), says)
}
Chips(W, x, y, wide, h, items, now, fn) {
    all := [], w1 := (wide - 8 * (items.Length - 1)) / items.Length, W.SetFont("s10 Bold c" Ui.T.txt, "Segoe UI")
    for i, txt in items
        all.Push(UiBtn(W, Round(x + (i - 1) * (w1 + 8)), y, Round(w1), h, txt, Pick_.Bind(i), Ui.T.btn, Ui.T.btnH))
    Pick_(i, *) {
        Light_(i), fn(i)
    }
    Light_(k) {
        for i, c in all
            UiLit(c, i = k)
    }
    Light_(now)
    return all
}
PageHead(W, txt, says) {
    static icons := Map("style", 0xE945, "gameplay", 0xE713, "theme", 0xE790, "openings", 0xE82D, "other", 0xE712, "moments", 0xE734, "profile", 0xE77B, "games", 0xE768, "awards", 0xE734, "login", 0xE77B, "colour", 0xE790)
    W.head := DecoHead.Bind(icons.Has(W.name) ? icons[W.name] : 0xE77B, txt, says), W.SetFont("s10 Norm c" Ui.T.txt, "Segoe UI")
}

; A card you can pick. The one that's on has a line around it.
Tile_(gr, wide, h, on) {
    GFill(gr, Argb(on ? Ui.T.btn : Ui.T.card), 0, 0, wide, h)
    if on
        GEdge(gr, 1, 1, wide - 2, h - 2, 0, Argb(Ui.T.acc), 2)
}

; ---------------------------------------------------------------- page: play style
StylePage() {
    static look := Map("Normal", [0x265A, "Just the best move"], "Aggressive", [0x2694, "Checks, attacks and sacrifices"], "Troll", [0x265F, "Silly on purpose, still wins"], "Armies", [0x265C, "Turns every pawn into one piece"], "Special", [0x2605, "The weird and fun ones"])
    static more := Map("Mix", "A bit of everything", "Attack", "Goes for the king", "Checks", "Checks whenever it can", "Sacrifice", "Gives pieces away for the attack", "Pawn storm", "Pushes all its pawns at the king", "Silly opening", "Opens silly, then plays for real", "King walk", "The king goes for a stroll", "Copycat", "Copies the bot's moves"
        , "Humiliation", "Takes every piece, then mates", "Rook army", "Every pawn becomes a rook, then mate", "Knight army", "Every pawn becomes a knight, then mate", "Queen army", "Every pawn becomes a queen, then mate", "Bishop army", "Every pawn becomes a bishop, then mate", "Speedrun", "Mates as fast as it can", "Pacifist", "Takes as little as it can", "Random", "Another style every move")
    W := PageStart("style", 880, 720), T := Ui.T, PageHead(W, "Play style", "How it plays against bots. A change counts from the next move.")
    for i, name in PlayStyles
        Card_(24 + (i - 1) * 168, 88, 160, 170, look[name][1], name, look[name][2], name = PlayStyle, StylePick_.Bind(name), true)
    if StyleKinds.Has(PlayStyle) {
        W.SetFont("s10 Bold c" T.dim), W.AddText("x25 y280 w600 h20", "WHAT KIND OF " StrUpper(PlayStyle))
        for i, k in StyleKinds[PlayStyle] {
            won := StyleCount(k, "Wins")
            Card_(24 + Mod(i - 1, 2) * 420, 308 + (i - 1) // 2 * 104, 412, 96, 0, k, more[k] (won ? "  " Chr(0xB7) "  " won " won" : ""), k = KindNow[PlayStyle], KindPick_.Bind(i), false)
        }
    } else
        W.SetFont("s11 Norm c" T.dim), W.AddText("x25 y284 w820 h60", "Normal has no kinds: it plays the strongest move every time. Pick another style above to see what it can do.")
    low := StyleKinds.Has(PlayStyle) ? 636 : 340, RowMake(W, low, "Its opening", "Then your play style takes over.")
    for i, side in ["w", "b"] {
        names := OpeningNames(side), names.InsertAt(1, "Whatever is best", "A random one every game"), now := side = "w" ? OpenW : OpenB, at := 1
        for k, name in names
            at := k > 2 && name = now ? k : at
        W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y{} w230 h16 BackgroundTrans", 356 + (i - 1) * 248, low + 6), i = 1 ? "AS WHITE" : "AS BLACK")
        W.SetFont("s10 Norm c000000"), d := W.AddDropDownList(Format("x{} y{} w236 r12 Choose{}", 356 + (i - 1) * 248, low + 25, now = "Random" ? 2 : at), names), d.OnEvent("Change", Open_.Bind("Open" StrUpper(side)))
    }
    Open_(key, c, *) => UiSet(key, c.Value = 1 ? "" : c.Value = 2 ? "Random" : c.Text)
    Card_(x, y, wide, h, icon, name, says, on, fn, tall) {
        p := W.AddPicture(Format("x{} y{} w{} h{}", x, y, wide, h)), bg := GBegin(wide, h, W.z), gr := bg[2]
        BackDraw(gr, W, x, y, wide, h), Tile_(gr, wide, h, on)
        ink := on ? 0xFFFFFFFF : Argb(T.txt), soft := on ? 0xFFD8D8DE : Argb(T.dim)
        if tall
            GText(gr, Chr(icon), 0, 14, wide, 70, on ? 0xFFFFFFFF : Argb(T.acc), 50, "Segoe UI Symbol"), GText(gr, name, 0, 88, wide, 26, ink, 18), GText(gr, says, 10, 114, wide - 20, 44, soft, 12)
        else
            GText(gr, name, 20, 18, wide - 70, 28, ink, 19, , 0, 1), GText(gr, says, 20, 50, wide - 36, 24, soft, 13, , 0, 1)
        if (on && !tall)
            GText(gr, Chr(0x2714), wide - 50, 0, 40, h, 0xFFFFFFFF, 22, "Segoe UI Symbol")
        GEnd(p, bg), p.OnEvent("Click", fn)
    }
    StylePick_(name, *) => (UiSet("Style", name), PageAgain("style"))
    KindPick_(i, *) => (UiSet("Kind", i), PageAgain("style"))
    PageShow(W)
}

; ---------------------------------------------------------------- page: gameplay
SkillSteps() => [0, 2, 4, 7, 14, 20]                                ; 1250, 1500, 2000, 2500, 3000 on Stockfish's own scale, Max
; A level from before 4.6.1 becomes the closest one there is now.
SkillNear(n) {
    best := 20
    for v in SkillSteps()
        best := Abs(n - v) < Abs(n - best) ? v : best
    return best
}
GameplayPage() {
    static levels := SkillSteps(), steps := [100, 200, 300, 500, 700, 1000, 1500, 2000, 2500, 3000, 4000, 5000, 6000, 8000, 10000, 12000, 15000, 20000, 30000, 45000, 60000]
    W := PageStart("gameplay", 880, 720), T := Ui.T, PageHead(W, "Gameplay", "How strong it is, how fast it goes, and how it helps you."), ls := 5, X := 356, WW := 484
    for i, v in levels
        ls := Abs(SkillLevel - v) < Abs(SkillLevel - levels[ls]) ? i : ls
    RowMake(W, 84, "Strength", "About this Elo. Max never goes easy.", 54), Chips(W, X, 93, WW, 36, ["1250", "1500", "2000", "2500", "3000", "Max"], ls, (i) => UiSet("Skill", levels[i]))

    RowMake(W, 144, "Think time", "In between these. Common moves go faster.", 54), says := []
    for i, key in ["ThinkMin", "ThinkMax"] {
        at := X + (i - 1) * 256, W.SetFont("s15 Bold c" T.txt, "Segoe UI")
        UiBtn(W, at, 153, 44, 36, Chr(0x2212), Step_.Bind(key, -1), T.btn, T.btnH), UiBtn(W, at + 184, 153, 44, 36, "+", Step_.Bind(key, 1), T.btn, T.btnH)
        W.SetFont("s11 Bold c" T.txt), says.Push(W.AddText(Format("x{} y153 w140 h36 Center +0x200 Background{}", at + 44, T.line), ""))
    }
    W.SetFont("s10 Norm c" T.dim), W.AddText(Format("x{} y153 w28 h36 Center +0x200 BackgroundTrans", X + 228), "to"), Times_()

    RowMake(W, 204, "Chess clock", "Its time for a whole game.", 54), Chips(W, X, 213, WW, 36, ["Off", "3 min", "5 min", "10 min"], ClockMins = 3 ? 2 : ClockMins = 5 ? 3 : ClockMins = 10 ? 4 : 1, (i) => UiSet("Clock", [0, 3, 5, 10][i]))
    RowMake(W, 264, "Who moves", "" KeyText("Mode") " swaps this while you play.", 54), Chips(W, X, 273, WW, 36, ["It plays for me", "I play, it helps"], PlayMode = "Manual" ? 2 : 1, (i) => SetMode(i = 2 ? "Manual" : "Auto"))
    RowMake(W, 324, "Help when you play", "" KeyText("Hint") " shows more of a hint.", 54), Chips(W, X, 333, WW, 36, ["Everything", "Only moves", "Small hint", "Wait for " KeyText("Hint") ""], HintMode = 2 ? (Extras & 3 ? 1 : 2) : HintMode = 1 ? 3 : 4, (i) => (UiSet("Hints", [2, 2, 1, 3][i]), UiSet("Extras", [3, 0, 3, 3][i])))
    RowMake(W, 384, "Mouse speed", "How fast it moves to a piece.", 54), Chips(W, X, 393, WW, 36, ["Instant", "Fast", "Normal", "Slow"], MouseSpeed + 1, (i) => UiSet("MouseSpeed", i - 1))
    RowMake(W, 444, "Move pieces by", "Pick what works on your site.", 54), Chips(W, X, 453, 314, 36, ["Clicking", "Dragging"], DragMoves ? 2 : 1, (i) => UiSet("Drag", i = 2)), pre := UiBtn(W, X + 322, 453, 162, 36, "PREMOVES", (*) => (UiSet("Premove", PreOn ? 0 : 1), UiLit(pre, PreOn)), T.btn, T.btnH), UiLit(pre, PreOn)
    RowMake(W, 504, "Learn from losses", "Remembers losses and draws for good.", 54), Chips(W, X, 513, WW, 36, ["On", "Off"], LearnOn ? 1 : 2, (i) => UiSet("Learn", i = 1 ? 1 : 0))
    n := QBtns.Length, RowMake(W, 564, "Auto queue", n ? n " button" (n = 1 ? "" : "s") " saved. " KeyText("Queue") " adds one." : "Hover the Rematch button, press " KeyText("Queue") ".", 54)
    Chips(W, X, 573, 314, 36, ["On", "Off"], QueueOn ? 1 : 2, (i) => (i = 1) != !!QueueOn ? QueueToggle() : 0)
    W.SetFont("s10 Bold c" T.txt), UiBtn(W, X + 322, 573, 162, 36, "CLEAR BUTTONS", (*) => QueueClear(), T.btn, T.btnH)
    waits := [0, 3, 5, 10], ws := 0
    for i, v in waits
        ws := v = StuckMins ? i : ws
    RowMake(W, 624, "No moves for", "Then the auto queue starts, or tries again.", 54), Chips(W, X, 633, WW, 36, ["Off", "3 min", "5 min", "10 min"], ws, (i) => UiSet("StuckMins", waits[i]))
    W.SetFont("s9 Norm c" T.dim), W.AddText("x25 y692 w830 h20", "Only for games against bots.")
    Times_() {
        says[1].Value := Format("{:g} sec", ThinkMin / 1000), says[2].Value := Format("{:g} sec", ThinkMax / 1000)
    }
    Step_(key, by, *) {
        now := key = "ThinkMin" ? ThinkMin : ThinkMax, new := now
        for v in steps
            if (by > 0 ? v > now && new = now : v < now)
                new := v
        UiSet(key, new)
        if (ThinkMin > ThinkMax)
            UiSet(key = "ThinkMin" ? "ThinkMax" : "ThinkMin", new)
        Times_()
    }
    PageShow(W)
}

; ---------------------------------------------------------------- page: theme
ThemePage() {
    global BoardLook, PieceLook
    W := PageStart("theme", 880, 720), T := Ui.T, PageHead(W, "Theme", "How everything looks. Skins are only on the boards I draw, not on the chess site.")
    Lab(y, txt) => (W.SetFont("s10 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x25 y{} w600 h20", y), txt))
    Tile(x, y, wide, h, name, on, fn, draw, from := 0) {
        p := W.AddPicture(Format("x{} y{} w{} h{}", x, y, wide, h)), from := from ? from : wide, k := Min(1, wide / from), bg := GBegin(wide, h, W.z), gr := bg[2]
        BackDraw(gr, W, x, y, wide, h), Tile_(gr, wide, h, on), move := (wide - from * k) / 2      ; its little picture goes in the middle
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", move, "float", 0, "int", 0), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", k, "float", k, "int", 0), draw(gr)
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", 1 / k, "float", 1 / k, "int", 0), DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", -move, "float", 0, "int", 0)
        GText(gr, (on ? Chr(0x2714) " " : "") name, 2, h - 28, wide - 4, 24, on ? 0xFFFFFFFF : Argb(T.txt), 13, "Segoe UI Symbol"), GEnd(p, bg), p.OnEvent("Click", fn)
    }
    Lab(84, "APP")
    for i, name in ThemeOrder
        Tile(24 + Mod(i - 1, 6) * 140, 106 + (i - 1) // 6 * 104, 132, 97, name, name = UiTheme, Theme_.Bind(name), ThemeDraw.Bind(Themes[name]), 160)
    mine := Themes.Has("Your own"), Tile(584, 210, 272, 97, mine ? "Your own (click to change)" : "Make your own", UiTheme = "Your own", (*) => ColorPage(), mine ? ThemeDraw.Bind(Themes["Your own"]) : Rainbow_, 160)
    Lab(318, "BOARD")
    for i, name in ["Theme", "Wood", "Green", "Blue", "Purple", "Pink", "Ice", "Night", "Lava"]
        Tile(24 + (i - 1) * 93, 340, 87, 102, name, name = BoardLook, Skin_.Bind("BoardLook", name), DrawBoard_.Bind(name))
    Lab(452, "PIECES")
    for i, name in ["Classic", "Gold and silver", "Fire and ice", "Neon", "Candy", "Wood", "Ghost"]
        Tile(24 + (i - 1) * 119.6, 474, 113, 118, name, name = PieceLook, Skin_.Bind("PieceLook", name), DrawPieces_.Bind(name))
    RowMake(W, 602, "Window size", "It already fits itself to your screen."), Chips(W, 356, 617, 484, 36, ["Small", "Normal", "Big"], UiSize = "Small" ? 1 : UiSize = "Big" ? 3 : 2, (i) => UiSet("Size", ["Small", "Normal", "Big"][i]))
    W.SetFont("s9 Norm c" T.dim, "Segoe UI"), W.AddText("x25 y678 w830 h20", "Your boards, GIFs and share cards use these skins too.")
    Rainbow_(gr) {
        Loop 35
            GFill(gr, 0xFF000000 | ColorAt((A_Index - 0.5) / 35, 0.42), 10 + (A_Index - 1) * 4, 10, 4.3, 60)
    }
    DrawBoard_(name, gr) {
        was := BoardLook, BoardLook := name, c := BoardSkin(T), BoardLook := was
        Loop 9
            n := A_Index - 1, GFill(gr, Argb(Mod(n, 2) ? c.dark : c.light), 14 + Mod(n, 3) * 20, 12 + n // 3 * 20, 20, 20)
    }
    DrawPieces_(name, gr) {
        static fam := 0
        if !fam
            DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI Symbol", "ptr", 0, "ptr*", &fam)
        was := PieceLook, c := BoardSkin(T), GFill(gr, Argb(c.dark), 10, 16, 47, 70), GFill(gr, Argb(c.light), 57, 16, 46, 70)
        PieceLook := name, GPiece(gr, fam, "N", 8, 25, 50), GPiece(gr, fam, "q", 55, 25, 50), PieceLook := was
    }
    Theme_(name, *) => name = UiTheme ? 0 : UiSet("Theme", name)
    Skin_(key, name, *) => (UiSet(key, name), PageAgain("theme"))
    PageShow(W)
}

; A theme as a small picture.
ThemeDraw(t_, gr) {
    GFill(gr, Argb(t_.bg), 10, 10, 140, 60), GFill(gr, Argb(t_.acc), 16, 15, 7, 5)
    Loop 5
        GFill(gr, Argb(A_Index = 1 ? t_.btnH : t_.btn), 12 + A_Index * 17, 15, 14, 5)
    Loop 16
        n := A_Index - 1, GFill(gr, Argb(Mod(Mod(n, 4) + n // 4, 2) ? t_.dark : t_.light), 16 + Mod(n, 4) * 10, 25 + n // 4 * 10, 10, 10)
    GFill(gr, Argb(t_.card), 62, 25, 82, 26), GFill(gr, Argb(t_.txt), 67, 30, 24, 7), GFill(gr, Argb(t_.line), 67, 43, 72, 3), GFill(gr, Argb(t_.acc), 67, 43, 50, 3), GFill(gr, Argb(t_.acc), 62, 55, 82, 10)
}

; ---------------------------------------------------------------- page: your own colour
; The colours to pick from: every colour from left to right, light at the top, dark at the bottom.
ColorAt(x, y) {
    h := Max(0, Min(0.9999, x)) * 6, i := Floor(h), f := Round((h - i) * 255), p := [[255, f, 0], [255 - f, 255, 0], [0, 255, f], [0, 255 - f, 255], [f, 0, 255], [255, 0, 255 - f]][i + 1], c := p[1] << 16 | p[2] << 8 | p[3]
    return y < 0.5 ? Skin.Mix(0xFFFFFF, c, Max(0, y) * 2) : Skin.Mix(c, 0x101010, Min(1, y) * 2 - 1)
}
ColorPage(*) {
    W := PageStart("colour", 880, 720), T := Ui.T, PageHead(W, "Your own theme", "Click a colour and the whole app uses it."), now := MyColor ~= "i)^[0-9A-F]{6}$" ? StrUpper(MyColor) : T.acc, spot := "", typing := false
    hues := W.AddPicture("x24 y92 w540 h440"), MW := 540, hues.OnEvent("Click", Hit_), hues.OnEvent("DoubleClick", (*) => 0)
    W.SetFont("s10 Bold c" T.dim, "Segoe UI"), W.AddText("x588 y92 w268 h20", "HOW IT LOOKS"), show := W.AddPicture("x588 y116 w268 h176"), SW := 268
    W.AddText("x588 y312 w268 h20", "OR TYPE A COLOUR CODE"), W.SetFont("s13 Norm c" T.txt), code := W.AddEdit("x593 y340 w258 h32 -E0x200 Limit7 Background" T.card, "#" now), code.OnEvent("Change", (*) => typing ? 0 : Typed_())
    W.SetFont("s12 Bold cFFFFFF"), UiBtn(W, 588, 396, 268, 60, "USE THIS COLOUR", (*) => Use_(), "1E7A52", "26996A"), W.SetFont("s10 Bold c" T.txt), UiBtn(W, 588, 468, 268, 44, "BACK", NavGo.Bind("theme"), T.btn, T.btnH)
    W.SetFont("s10 Norm c" T.dim), line := W.AddText("x25 y546 w830 h24", "Very dark colours get a bit lighter, so you can still read everything.")
    Map_() {
        bg := GBegin(MW, 440, W.z), gr := bg[2], n := 180, one := MW / n
        Loop n {
            x := (A_Index - 1) * one, c := 0xFF000000 | ColorAt((A_Index - 0.5) / n, 0.5)
            GGrad(gr, x, 0, one + 0.8, 220.5, 0, 0xFFFFFFFF, c), GGrad(gr, x, 220, one + 0.8, 220, 0, c, 0xFF101010)
        }
        if spot
            GFill(gr, 0xFF000000, spot[1] - 11, spot[2] - 11, 22, 22, true), GFill(gr, 0xFFFFFFFF, spot[1] - 9, spot[2] - 9, 18, 18, true), GFill(gr, Argb(now), spot[1] - 6, spot[2] - 6, 12, 12, true)
        GEnd(hues, bg)
    }
    Show_() {
        bg := GBegin(SW, 176, W.z), gr := bg[2], GFill(gr, Argb(T.card), 0, 0, SW, 176), k := Min(SW / 160, 2.2), DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", (SW - 160 * k) / 2, "float", (176 - 80 * k) / 2, "int", 0), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", k, "float", k, "int", 0), ThemeDraw(ThemeOwn(now), gr), GEnd(show, bg)
    }
    Hit_(*) {
        p := Buffer(8), DllCall("GetCursorPos", "ptr", p), DllCall("ScreenToClient", "ptr", hues.Hwnd, "ptr", p), At_(NumGet(p, 0, "int") / W.z, NumGet(p, 4, "int") / W.z)
    }
    At_(x, y) {
        now := Skin.Hex(ColorAt(x / MW, y / 440)), spot := [x, y], typing := true, code.Value := "#" now, typing := false, Map_(), Show_()
    }
    Typed_() {
        if (Trim(code.Value, "# ") ~= "i)^[0-9A-F]{6}$")
            now := StrUpper(Trim(code.Value, "# ")), spot := "", Map_(), Show_()
    }
    Use_() {
        global MyColor
        if !(Trim(code.Value, "# ") ~= "i)^[0-9A-F]{6}$")
            return line.Value := "That code isn't right. It has 6 letters and numbers, like #1ED760."
        MyColor := now := StrUpper(Trim(code.Value, "# ")), IniWrite(now, Ini, "Settings", "MyColor"), Themes["Your own"] := ThemeOwn(now), UiSet("Theme", "Your own")
    }
    W.pick := (this_, x, y) => At_(x * MW, y * 440), W.use := (*) => Use_(), W.code := code
    Map_(), Show_(), PageShow(W)
}

; ---------------------------------------------------------------- page: other
OtherPage() {
    W := PageStart("other", 880, 720), T := Ui.T, PageHead(W, "Other", "Trash talk, win screen, screen sharing, keys and files."), X := 356, WW := 484
    RowMake(W, 84, "Trash talk", "A big speech bubble by the board."), Chips(W, X, 99, WW, 36, ["On", "Off"], Fun & 1 ? 1 : 2, (i) => UiSet("Fun", i = 1 ? 1 : 0))
    RowMake(W, 158, "Win screen", "Their king shatters when it wins."), Chips(W, X, 173, WW, 36, ["On", "Off"], BigWin ? 1 : 2, (i) => UiSet("BigWin", i = 1 ? 1 : 0))
    RowMake(W, 232, "On screen share", "Can others see this window and hints?"), Chips(W, X, 247, WW, 36, ["Show it", "Hide it"], StreamOn ? 1 : 2, (i) => UiSet("Stream", i = 1 ? 1 : 0))
    static keysHead := "KEYS.  Click one to change it."
    W.SetFont("s10 Bold c" T.dim), head := W.AddText("x25 y320 w830 h20", keysHead), keys := Map()
    for i, k in KeyList() {
        x := 24 + Mod(i - 1, 2) * 420, y := 346 + (i - 1) // 2 * 50
        W.AddText(Format("x{} y{} w412 h42 Background{}", x, y, T.card)), W.SetFont("s10 Bold c" T.acc), keys[k[1]] := UiBtn(W, x + 5, y + 5, 134, 32, KeyText(k[1]), Ask_.Bind(k[1]), T.btn, T.btnH)
        W.SetFont("s10 Norm c" T.txt), W.AddText(Format("x{} y{} w250 h42 +0x200 BackgroundTrans", x + 154, y), k[3])
    }
    W.SetFont("s10 Bold c" T.txt), UiBtn(W, 444, 496, 412, 42, "NORMAL KEYS AGAIN", (*) => (KeysBack(), Told_("The keys are back to normal.")), T.btn, T.btnH)
    Told_(txt) {
        UiQueue()
        if (Ui.cur != W)
            return
        for name, c in keys
            c.Value := KeyText(name)
        head.Value := txt
    }
    Ask_(name, *) {
        if KeyAsk(Got_)
            keys[name].Value := "Press a key", head.Value := "Press the new key now. Esc = never mind."
        Got_(k) => Told_(k = "" ? keysHead : (why := KeyPut(name, k)) != "" ? why : KeySay(k) " it is.")
    }
    W.SetFont("s10 Bold c" T.txt), UiBtn(W, 24, 570, 270, 44, "OPEN ITS FOLDER", (*) => Run('explorer.exe "' A_ScriptDir '"'), T.btn, T.btnH), UiBtn(W, 304, 570, 270, 44, "SMALL WINDOW", (*) => UiSmall(true), T.btn, T.btnH), UiBtn(W, 584, 570, 272, 44, "QUIT", (*) => ExitApp(), T.btn, "8A2433")
    W.SetFont("s9 Norm c" T.dim), W.AddText("x25 y634 w830 h40", "Version " ChessVer ". It looks for updates by itself and asks before it swaps.")
    PageShow(W)
}

; ---------------------------------------------------------------- the small window, for next to the board
MiniMake(T) {
    M := Ui.mini := ZGui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Small", Min(1.25, Ui.z)), M.BackColor := T.bg
    M.AddText("x0 y0 w380 h3 Background" T.acc)
    M.SetFont("s10 Norm c" T.txt, "Segoe UI"), M.status := M.AddText("x16 y12 w296 h40", "")
    M.SetFont("s11 Bold c" T.txt, "Segoe UI Symbol"), UiBtn(M, 324, 12, 40, 30, Chr(0x2197), (*) => UiSmall(false), T.btn, T.btnH)
    M.SetFont("s20 Bold c" T.txt, "Segoe UI"), M.eval := M.AddText("x16 y54 w120 h38", "50%")
    M.SetFont("s8 Bold c" T.dim), M.AddText("x140 y56 w110 h15", "YOUR BEST"), M.AddText("x254 y56 w110 h15", "THEIR BEST")
    M.SetFont("s12 Bold c" T.txt), M.best := M.AddText("x140 y70 w112 h24", "-"), M.theirs := M.AddText("x254 y70 w112 h24", "-")
    M.bar := M.AddProgress("x16 y98 w348 h8 Range0-1000 c" T.acc " Background" T.line, 500)
    M.SetFont("s10 Bold c" T.txt, "Segoe UI"), UiBtn(M, 16, 116, 90, 38, "HINT", (*) => NextHint(), T.btn, T.btnH), M.mode := UiBtn(M, 112, 116, 110, 38, "", (*) => SetMode(PlayMode = "Auto" ? "Manual" : "Auto"), T.btn, T.btnH)
    M.run := UiBtn(M, 228, 116, 136, 38, "", (*) => ToggleRun(), "1E7A52", "26996A"), M.w := Round(380 * M.z), M.h := Round((ClockMins ? 196 : 168) * M.z)
    M.SetFont("s12 Bold c" T.txt), M.clock := M.AddText("x16 y162 w348 h24 Center", ""), M.clock.col := ""
}

UiSmall(on, auto := false) {
    if (on = Ui.small)
        return
    Ui.small := on, Ui.auto_ := on && auto, M := Ui.mini
    if !Ui.shown
        return
    if !on {
        M.Hide(), UiBack(), WinActivate("ahk_id " Ui.Hwnd), PanelSeen()
        return
    }
    px := IniRead(Ini, "Panel", "SmallX", ""), py := IniRead(Ini, "Panel", "SmallY", "")
    if !(IsInteger(px) && IsInteger(py) && OnScreen(px, py, M.w) && !Covers(px, py, M.w, M.h)) {
        at := SpotFor(M.w, M.h), px := IsObject(at) ? at[1] : A_ScreenWidth - M.w - 20, py := IsObject(at) ? at[2] : 20
    }
    Ui.Hide(), M.Show(Format("x{} y{} w{} h{} NoActivate", px, py, M.w, M.h)), PanelSeen()
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", M.Hwnd, "uint", 33, "int*", 2, "uint", 4)
}

PanelHwnd() => Ui.small ? Ui.mini.Hwnd : Ui.Hwnd
; Is there a window of mine to read something in?
PanelUp() {
    try return IsObject(Ui) && Ui.shown && WinGetMinMax("ahk_id " PanelHwnd()) != -1
    return false
}

; Would a window here be in the way of a click on the board or on a queue button?
Covers(x, y, w, h) {
    if (Brd.w && x < Brd.x + Brd.w + 8 && x + w > Brd.x - 8 && y < Brd.y + Brd.h + 8 && y + h > Brd.y - 8)
        return true
    if QueueOn
        for b in QBtns
            if (b.x > x - 20 && b.x < x + w + 20 && b.y > y - 20 && b.y < y + h + 20)
                return true
    return false
}
OnScreen(x, y, w) {
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (x + w // 2 >= l && x + w // 2 < r && y >= t - 10 && y < b - 60)
            return true
    }
    return false
}
SpotFor(w, h) {
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (w > r - l || h > b - t)
            continue
        for at in [[r - w - 12, t + (b - t - h) // 2], [l + 12, t + (b - t - h) // 2], [l + (r - l - w) // 2, t + (b - t - h) // 2], [r - w - 12, t + 12], [r - w - 12, b - h - 12], [l + 12, t + 12], [l + 12, b - h - 12]]
            if !Covers(at[1], at[2], w, h)
                return [Max(l, at[1]), Max(t, at[2])]
    }
    return ""
}

; While it plays, the big window can't be on the board: my own clicks would hit it. It goes next to it, or gets small.
UiClear() {
    if (!IsObject(Ui) || !Ui.shown || Ui.small || WinGetMinMax("ahk_id " Ui.Hwnd) = -1)
        return
    WinGetPos(&x, &y, &w, &h, Ui.Hwnd)
    if !Covers(x, y, w, h)
        return
    if (!UiFull && IsObject(at := SpotFor(w, h)))
        Ui.Move(at[1], at[2]), Note("Window moved off the board")
    else
        UiSmall(true, true), Note("Window made small: it was on the board")
}

; Lets others see the window on a screen share, but only while it is well clear of the board: my own pictures of the
; board would have it in them too. Says whether that just changed.
PanelMoved(*) {
    PanelSeen()
}
PanelSeen(*) {
    static was := ""
    PopupSeen(Upd.win)
    if (!IsObject(Ui) || !Ui.HasProp("shown") || !Ui.shown)
        return false
    if (Gm.running && !GetKeyState("LButton", "P"))
        try UiClear()
    try hwnd := PanelHwnd(), WinGetPos(&x, &y, &w, &h, hwnd)
    catch
        return false
    m := Round(0.21 * Max(Brd.w, Brd.h))
    clear := x >= Brd.x + Brd.w + m || x + w <= Brd.x - m || y >= Brd.y + Brd.h + m || y + h <= Brd.y - m
    how := StreamOn && (clear || !(Gm.running || Gm.loop || Gm.mark)) ? 0 : 0x11      ; no game: nothing gets read, so it can stay
    if (was = hwnd " " how)
        return false
    was := hwnd " " how
    DllCall("SetWindowDisplayAffinity", "ptr", hwnd, "uint", how)
    return true
}

; The same for a popup: others see it too, unless it's so close to the board or a queue button that I'd read it as part of those.
PopupSeen(g) {
    if !IsObject(g)
        return
    try g.GetPos(&x, &y, &w, &h)
    catch
        return
    m := Round(0.21 * Max(Brd.w, Brd.h)), open := StreamOn && (!Brd.w || x >= Brd.x + Brd.w + m || x + w <= Brd.x - m || y >= Brd.y + Brd.h + m || y + h <= Brd.y - m)
    if QueueOn
        for b in QBtns
            open := open && (x > b.x + 50 || x + w < b.x - 50 || y > b.y + 28 || y + h < b.y - 28)
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", open ? 0 : 0x11)
}

UiHover(wp, lp, msg, hwnd) {
    static last := 0, warm := Map()
    if !IsObject(Ui) || hwnd = last
        return
    last := hwnd
    if Ui.btn.Has(hwnd)
        warm[hwnd] := 1, SetTimer(Warm_, 16)
    Warm_() {                                                   ; lights up quickly, cools down slowly
        busy := false, over := 0
        try DllCall("GetCursorPos", "int64*", &p := 0), over := DllCall("WindowFromPoint", "int64", p, "ptr")
        for h in warm.Clone() {
            if !Ui.btn.Has(h) {
                warm.Delete(h)
                continue
            }
            b := Ui.btn[h], on := h = over, now := on ? Min(1, b.heat + 0.25) : Max(0, b.heat - 0.12), busy := true
            if (now != b.heat)
                b.heat := now, DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
            if (!on && !now)
                warm.Delete(h), last := last = h ? 0 : last
        }
        if !busy
            SetTimer Warm_, 0
    }
}
; The small window has no bar on top: it can be dragged anywhere.
UiDrag(wp, lp, msg, hwnd) {
    if (IsObject(Ui) && IsObject(Ui.mini) && !Ui.btn.Has(hwnd) && (hwnd = Ui.mini.Hwnd || DllCall("GetParent", "ptr", hwnd, "ptr") = Ui.mini.Hwnd))
        PostMessage 0xA1, 2, , , "ahk_id " Ui.mini.Hwnd
}

UiToggle() {
    if !IsObject(Ui)
        return
    g := Ui.small ? Ui.mini : Ui
    if (Ui.shown && !Ui.small && WinGetMinMax("ahk_id " Ui.Hwnd) = -1)
        return Ui.Restore()
    if Ui.shown := !Ui.shown
        (Ui.small ? g.Show("NoActivate") : UiBack()), WinMoveTop("ahk_id " g.Hwnd)
    else
        g.Hide()
}

UiPlaceSave() {
    how := WinGetMinMax("ahk_id " Ui.Hwnd)
    if (how = 1)                                                ; where it goes when it isn't full anymore
        p := Buffer(44, 0), NumPut("uint", 44, p), DllCall("GetWindowPlacement", "ptr", Ui.Hwnd, "ptr", p), IniWrite(NumGet(p, 28, "int"), Ini, "Panel", "BigX"), IniWrite(NumGet(p, 32, "int"), Ini, "Panel", "BigY")
    else if !how
        WinGetPos(&x, &y, , , Ui.Hwnd), IniWrite(x, Ini, "Panel", "BigX"), IniWrite(y, Ini, "Panel", "BigY")
    if Ui.small
        WinGetPos(&x, &y, , , Ui.mini.Hwnd), IniWrite(x, Ini, "Panel", "SmallX"), IniWrite(y, Ini, "Panel", "SmallY")
}

UiMarkHelp() => UiStatus("Hover the board's TOP-LEFT corner and press " KeyText("Mark") ", then its BOTTOM-RIGHT corner and " KeyText("Mark") " again.", "FFD166")

UiStatus(msg, col := "") {
    if !IsObject(Ui)
        return
    c := col != "" ? col : InStr(msg, "Stopped") || InStr(msg, "can't") || InStr(msg, "Can't") ? "FF6B6B"
        : InStr(msg, "Thinking") ? "FFD166" : InStr(msg, "Your turn") = 1 ? "4DF0A0" : Ui.T.txt
    if (Ui.T.say != "")
        msg := Ui.T.say msg
    for x in IsObject(Ui.side) ? [Ui.status, Ui.mini.status, Ui.side.status] : [Ui.status, Ui.mini.status]
        x.SetFont("c" c), x.Value := msg
}

UiRun() {
    if !IsObject(Ui)
        return
    for x in IsObject(Ui.side) ? [Ui.run, Ui.mini.run, Ui.side.run] : [Ui.run, Ui.mini.run] {
        b := Ui.btn[x.Hwnd]
        if Gm.running
            x.Value := Chr(0x25A0) "  STOP", b.col := "8A2433", b.hover := "A82E40"
        else
            x.Value := Chr(0x25B6) "  " Ui.T.go, b.col := "1E7A52", b.hover := "26996A"
        x.Opt("Background" b.col), x.Redraw()
    }
    Ui.home.dirty := true, DllCall("RedrawWindow", "ptr", Ui.home.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x45)      ; START shines, STOP doesn't
    if (!Gm.running && !Gm.loop && Ui.small && Ui.auto_)        ; it only got small because it was in the way
        UiSmall(false)
}

UiMode() {
    if !IsObject(Ui)
        return
    UiLit(Ui.auto, PlayMode != "Manual"), UiLit(Ui.manual, PlayMode = "Manual")
    Ui.mini.mode.Value := PlayMode = "Manual" ? "MANUAL" : "AUTOMATIC", PageAgain("gameplay")
}

UiQueue() {
    if !IsObject(Ui)
        return
    Ui.queue.Value := "AUTO QUEUE: " (!QueueOn ? "OFF" : !QBtns.Length ? "SET " KeyText("Queue") "" : "ON (" QBtns.Length ")")
    UiLit(Ui.queue, QueueOn && QBtns.Length), PageAgain("gameplay")
}

; A rounded box.
GRound(gr, argb, x, y, w, h, r) {
    DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &pa := 0), d := r * 2
    for a in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
        DllCall("gdiplus\GdipAddPathArc", "ptr", pa, "float", a[1], "float", a[2], "float", d, "float", d, "float", a[3], "float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "ptr", pa), GPath(gr, pa, argb), DllCall("gdiplus\GdipDeletePath", "ptr", pa)
}


; ---------------------------------------------------------------- trash talk
; Looks at the moves since last time. The biggest thing that happened may get a line.
MoveFx() {
    n := Gm.moves.Length
    if (Gm.fxN > n)                                             ; the board was read again
        Gm.fxN := Max(0, n - 1)
    if (Gm.fxN = n || !Gm.HasProp("start"))
        return
    b := Gm.start, side := Gm.first, top := 0, what := "", piece := ""
    for i, m in Gm.moves {
        after := ApplyMove(b, m), other := side = "w" ? "b" : "w"
        if (i > Gm.fxN) {
            me := side = Gm.my, p := b[Sq(SubStr(m, 1, 2)) + 1], got := b[Sq(SubStr(m, 3, 2)) + 1]
            if (got = "." && p = "p" && SubStr(m, 1, 1) != SubStr(m, 3, 1))
                got := "p"                                      ; en passant
            rank := StrLen(m) = 5 ? 4 : KingInCheck(after, other) ? 3 : got != "." ? 2 : 0
            if (rank && rank >= top)
                top := rank, what := rank = 4 ? (me ? "promo" : "promoed") : rank = 3 ? (me ? "check" : "checked") : me ? "take" : "lose", piece := StrLower(got)
        }
        b := after, side := other
    }
    Gm.fxN := n
    if !top
        return
    if (Random(1, 100) <= (top = 2 && piece = "p" ? 35 : 80))
        Talk(what, piece)
}

Talk(what, piece := "") {
    static last := "", names := Map("p", "pawn", "n", "knight", "b", "bishop", "r", "rook", "q", "queen"), lines := Map(
        "take", ["Yoink. My {} now.", "Thanks for the free {}.", "Were you using that {}?", "One {} to go, please.", "Your {} had a good run.", "Bye bye, {}.", "That {} never saw it coming."],
        "lose", ["I didn't like that {} anyway.", "Enjoy the {}. It's a trap. Maybe.", "Fine, keep the {}.", "That {} was on its last day.", "All part of the plan. I think."],
        "check", ["Knock knock. It's check.", "Run, little king, run.", "Check! Did that wake you up?", "Hey king, nice castle. Shame.", "Your king looks nervous."],
        "checked", ["Rude. I was sitting there.", "Ooh, a check. Scary.", "My king needed the exercise.", "Is that all you've got?"],
        "promo", ["From pawn to legend.", "New piece just dropped.", "Look who got promoted!", "Working hard pays off, kids."],
        "promoed", ["Hey, that's my move.", "Okay, that one's annoying."],
        "Wins", ["GG. Go charge your battery.", "Too easy. Next!", "Tell the other bots about me.", "Beep boop, you lose.", "I wasn't even trying."],
        "Losses", ["My mouse slipped.", "It was lag. Definitely lag.", "I let you have that one.", "Best of three?"],
        "Draws", ["A draw? How boring.", "Let's say I won that.", "We both lose, then."])
    if !(Fun & 1)
        return
    Loop 6 {
        txt := lines[what][Random(1, lines[what].Length)]
        if (txt != last)
            break
    }
    last := txt, Gm.talk := StrReplace(txt, "{}", names.Has(piece) ? names[piece] : "piece")
    TalkShow(Gm.talk, what ~= "^(take|check|promo|Wins)$" ? 0xFF1E9A62 : what = "Draws" ? 0xFF5A6478 : 0xFFD8444F)
}

; Made here instead of kept in sound files, so the script is all anyone needs. Each note is [pitch, milliseconds].


; ---------------------------------------------------------------- the last game: how it went, and playing it back
GameEnded(res) {
    how := GameKind(), Gm.result := res, Talk(res)
    IniWrite Number(IniRead(Ini, "Styles", how " " res, 0)) + 1, Ini, "Styles", how " " res
    try OpeningFill(), OpeningAdd(Gm, res), PageAgain("openings")
    catch as e
        Note("Openings: " e.Message " line " e.Line)
    try {
        if (res = "Wins" && BigWin) {
            run := Number(IniRead(Ini, "Stats", "Streak", 0)), n := (Gm.moves.Length + (Gm.first = "w")) // 2
            WinScreen((how != "Normal" ? StyleName(how) "  " Chr(0xB7) "  " : "") n " moves" (run > 1 ? "  " Chr(0xB7) "  " run " in a row" : ""))
        }
        g := {start: Gm.start, first: Gm.first, my: Gm.my, fen: Gm.fen, moves: Gm.moves, res: res}, got := AwardCheck(g, false), more := Progress(g, how), only := !more.got.Length
        for x in more.got
            got.Push(x)
        n := got.Length, XpAdd(more.gain + 50 * (n - more.got.Length), got), only := only && got.Length = n, CountShow(), NetPush()
        if got.Length
            AwardShow(got, only ? "" : "+" Gm.gain " XP")
    } catch as e
        Note("End of the game: " e.Message " line " e.Line)
}
KeepGame() {
    global LastG
    if (!Gm.played || !Gm.HasProp("start") || Gm.moves.Length < (Gm.result != "" ? 2 : 10))
        return
    LastG := {start: Gm.start, first: Gm.first, my: Gm.my, flip: Gm.flip, fen: Gm.fen, moves: Gm.moves.Clone(), res: Gm.result, style: StyleName(GameKind()), vals: [], best: [], busy: false, slot: 0, at: A_Now}
    SaveGame(LastG)
    try NetGame(LastG)
    if (Gm.result = "" || Gm.quit)                              ; stopped by hand: looked at when you open it
        return
    if IsObject(Ui)
        Ui.moves.Value := "Looking back at the game..."
    g := LastG
    if Analyse(g, QueueOn ? 4000 : 7000, () => Gm.quit) && IsObject(Ui)
        Ui.moves.Value := Summary(g)
    else
        UiMoves()
    if GameOpen()
        LastOpen()
}

; Scores every position of a game. stop() saying yes ends it early.
Analyse(g, ms, stop) {
    if (g.busy || !IsObject(Eng))
        return false
    g.busy := true, vals := [], best := [], part := [], each := Max(25, Min(150, ms // (g.moves.Length + 1)))
    try {
        Loop g.moves.Length + 1 {
            if stop()
                return false
            if (A_Index > g.moves.Length && g.res != "")
                vals.Push(g.res = "Draws" ? 0 : -100000), best.Push("-")       ; whoever's turn it is has been mated
            else {
                Eng.Position(part, g.fen), r := Eng.Rate(each), vals.Push(r.val), best.Push(r.m = "" ? "-" : r.m)
            }
            if (A_Index <= g.moves.Length)
                part.Push(g.moves[A_Index])
        }
    } finally
        g.busy := false
    g.vals := vals, g.best := best
    SaveGame(g)
    return true
}

; Per move: how much winning chance it gave away. Then how good each side was, and my best and worst move.
Judge(g) {
    j := {lost: [], mark: [], me: 0, bot: 0, meBad: 0, botBad: 0, good: 0, bad: 0}
    if !g.vals.Length
        return j
    sum := Map(true, 0, false, 0), n := Map(true, 0, false, 0), side := g.first, most := -1, worst := 5, was := 0, b := g.start
    for i, m in g.moves {
        me := side = g.my, lost := m = g.best[i] ? 0 : Max(0, Chance(g.vals[i]) - Chance(-g.vals[i + 1]))
        j.lost.Push(lost), j.mark.Push(m = g.best[i] || lost <= 0.5 ? "*" : lost <= 2 ? "!" : lost <= 5 ? "+" : lost <= 10 ? "?!" : lost <= 20 ? "?" : "??")
        sum[me] += Max(0, Min(100, 103.1668 * Exp(-0.04354 * lost) - 3.1669)), n[me]++
        if (lost > 10)
            me ? j.meBad++ : j.botBad++
        if me {
            like := was + (b[Sq(SubStr(m, 3, 2)) + 1] != "." ? 8 : 0) + (g.vals[i + 1] < -99000 ? 25 : 0)
            if (lost <= 2 && like > most)                       ; made the most of their mistake, or finished it
                most := like, j.good := i
            if (lost > worst)
                worst := lost, j.bad := i
        }
        b := ApplyMove(b, m), was := me ? 0 : lost, side := side = "w" ? "b" : "w"
    }
    j.me := n[true] ? Round(sum[true] / n[true]) : 0, j.bot := n[false] ? Round(sum[false] / n[false]) : 0
    return j
}

MoveNo(g, i) => (i + (g.first = "b" ? 2 : 1)) // 2 (Mod(i + (g.first = "b"), 2) ? ". " : "... ")

Summary(g) {
    j := Judge(g)
    return "You " j.me "%    Bot " j.bot "%`r`n"
        . "Best:   " (j.good ? MoveNo(g, j.good) UiMoveText(g.moves[j.good]) : "nothing special") "`r`n"
        . "Worst:  " (j.bad ? MoveNo(g, j.bad) UiMoveText(g.moves[j.bad]) "  " j.mark[j.bad] : "none, clean game") "`r`n"
        . "Mistakes:  you " j.meBad ", bot " j.botBad
}

Together(arr, by := " ") {
    s := ""
    for x in arr
        s .= (A_Index > 1 ? by : "") x
    return s
}

GameOpen() {
    try return IsObject(GameWin) && WinExist("ahk_id " GameWin.Hwnd)
    return false
}

GamesMine(*) => (GuestGone(), LastOpen())
GuestGone() {
    global LastG
    if (IsObject(LastG) && (LastG.HasProp("guest") || LastG.HasProp("moment")))
        LastG := ""
}

LastOpen(*) {
    global GameWin
    LoadLast()
    T := IsObject(Ui) ? Ui.T : Themes["Spotify green"], g := LastG, full := Ui.wide
    if full {                                                   ; a big board on the left, the rest next to it
        W := PageStart("games", Ui.PW, 644, 76), S := 73, X := 630, R := Ui.PW - X - 22, half := (R - 20) / 2
        P := {top: [X, 2, half], sub: [X, 38, half], pic: [22, 0], say: [X, 62, half, 64], btnY: 594, high: 38, one: 86, sum: [X, 138, half, 88], list: [X + half + 20, 2, half, 432], graph: [X, 448, R, 136], best: [X, 244, half], rows: 12}
    } else {
        W := PageStart("games", 716, 564, 62), S := 48
        P := {top: [22, 16, 384], sub: [22, 48, 384], pic: [22, 72], say: [22, 466, 384, 40], btnY: 512, high: 34, one: 52, sum: [424, 22, 270, 84], list: [424, 112, 270, 126], graph: [424, 246, 270, 92], best: [424, 348, 270], rows: 7}
    }
    PageHead(W, "Games", "Your last games, move by move."), size := S * 8, W.S := S
    At_(a*) => Format("x{} y{} w{}" (a.Length > 3 ? " h{}" : ""), a*)
    GameWin := W, W.T := T, W.at := 0
    W.BackColor := T.bg
    W.SetFont("s15 Bold c" T.txt, "Segoe UI"), games := GameList(), names := [], now := 0
    W.SetFont("s9 Norm c" T.dim, "Segoe UI")
    for i, x in games
        names.Push(x[2]), now := IsObject(g) && x[1] = g.slot ? i : now
    if (names.Length && !(IsObject(g) && g.HasProp("moment"))) {
        W.SetFont("s10 Norm c000000"), d := W.AddDropDownList(At_(P.top*) " Choose" now, names), d.OnEvent("Change", (c, *) => GamePick(games[c.Value][1]))
        W.SetFont("s9 Norm c" T.dim)
    } else
        W.SetFont("s15 Bold c" T.txt), W.AddText(At_(P.top*) " h30", IsObject(g) && g.HasProp("moment") ? Chr(0x2605) " " g.what : "Your games"), W.SetFont("s9 Norm c" T.dim)
    W.AddText(At_(P.sub*), !IsObject(g) ? "Play one, then come back here." : (g.HasProp("guest") ? g.guest (g.res = "Wins" ? " won" : g.res = "Losses" ? " lost" : " drew") : g.res = "Wins" ? "You won" : g.res = "Losses" ? "You lost" : g.res = "Draws" ? "Draw" : "Stopped early") "  " Chr(0xB7) (g.HasProp("guest") ? "  was " : "  you were ") (g.my = "w" ? "white" : "black") "  " Chr(0xB7) "  " g.style (g.fen != "" ? "  " Chr(0xB7) "  from the middle on" : ""))
    W.pic := W.AddPicture(At_(P.pic[1], P.pic[2], size, size)), W.draw := Map(), W.drag := ""
    W.SetFont("s10 Norm c" T.txt), W.say := W.AddText(At_(P.say*), "")
    W.SetFont("s10 Bold c" T.txt), one := P.one
    for i, b in [["START", (*) => ReplayTo(0)], [Chr(0x25C0), (*) => ReplayTo(W.at - 1)], [Chr(0x25B6), (*) => ReplayTo(W.at + 1)], ["END", (*) => ReplayTo(999)], ["NEXT MISTAKE", (*) => ReplayMistake()]] {
        c := W.AddText(Format("x{} y{} w{} h{} Center +0x200 Background{}", 22 + (i - 1) * (one + 8), P.btnY, i = 5 ? size - 4 * (one + 8) : one, P.high, T.btn), b[1])
        c.OnEvent("Click", b[2]), c.OnEvent("DoubleClick", b[2])
    }
    W.SetFont("s10 Norm c" T.txt, "Consolas"), W.sum := W.AddText(At_(P.sum*), "")
    W.SetFont("s10 Norm c" T.txt, "Consolas"), W.list := W.AddListBox(At_(P.list*) " AltSubmit -0x800000 -E0x200 Background" T.card, [])
    W.list.OnEvent("Change", (c, *) => ReplayTo(c.Value - 1))
    W.gw := P.graph[3], W.gh := P.graph[4], W.graph := W.AddPicture(At_(P.graph*)), W.graph.OnEvent("Click", GraphHit), W.graph.OnEvent("DoubleClick", (*) => 0)
    x := P.best[1], y := P.best[2], wide := P.best[3]
    W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(At_(x, y, wide), "WINS BY PLAY STYLE")
    W.SetFont("s9 Norm c" T.txt, "Segoe UI"), rows := []
    for name in WinStyles {
        won := StyleCount(name, "Wins"), lost := StyleCount(name, "Losses"), drew := StyleCount(name, "Draws")
        if (won + lost + drew)
            rows.Push([name, won, lost, drew])
    }
    if !rows.Length
        W.AddText(At_(x, y + 18, wide), "Counts from the next game you finish.")
    two := rows.Length > P.rows, col := two ? wide / 2 : wide      ; too many for one row: two next to each other, said shorter
    for i, r in rows {
        at := x + (two ? Mod(i - 1, 2) * col : 0), down := y + 18 + (two ? (i - 1) // 2 : i - 1) * 18
        W.AddText(At_(at, down, two ? 74 : 130), r[1]), W.AddText(At_(at + (two ? 76 : 130), down, col - (two ? 78 : 130)), two ? r[2] "-" r[3] (r[4] ? "-" r[4] : "") : r[2] " won, " r[3] " lost" (r[4] ? ", " r[4] " drew" : ""))
    }
    x := P.graph[1], wide := Min(200, (P.graph[3] - 8) / 2)
    W.SetFont("s10 Bold cFFFFFF"), c := W.AddText(At_(x, P.btnY, wide, P.high) " Center +0x200 Background1E7A52", "SAVE AS GIF"), c.OnEvent("Click", GifSave), W.SetFont("c" T.txt), c := W.AddText(At_(x + wide + 8, P.btnY, wide, P.high) " Center +0x200 Background" T.btn, "BEST MOMENTS"), c.OnEvent("Click", (*) => MomPage())
    PageShow(W), ReplayFill()
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", W.Hwnd, "uint", 20, "int*", 1, "uint", 4)
    if (!IsObject(g) || g.vals.Length || g.busy)
        return
    W.sum.Value := Gm.loop ? "I'll look at this one`nwhen I'm not playing." : "Looking back at the game..."
    if !Gm.loop
        SetTimer LastLook, -50
}

; A game that was stopped by hand, or one from before the player was closed, is looked at now.
LastLook() {
    global Eng
    static busy := false
    if busy {                                                   ; still on another game: that one stops first
        SetTimer LastLook, -200
        return
    }
    if !IsObject(Eng)
        Eng := MakeEngine()
    g := LastG
    if (!IsObject(Eng) || Gm.loop || !GameOpen() || g.vals.Length)
        return
    busy := true
    try ok := Analyse(g, 7000, () => Gm.loop || !GameOpen() || LastG != g)
    finally busy := false
    if (GameOpen() && LastG = g)
        ok ? ReplayFill() : (GameWin.sum.Value := "Open this again after the game.")
}

ReplayFill() {
    W := GameWin, g := LastG
    W.list.Delete()
    if !IsObject(g) {
        BoardPic(W.pic, StartBoard(), false, W.S, W.T), GraphDraw()
        return
    }
    W.judge := Judge(g), rows := ["Start"]
    for i, m in g.moves
        rows.Push(Format("{:-8}", MoveNo(g, i)) UiMoveText(m) (W.judge.mark.Length ? "  " (W.judge.mark[i] = "*" ? Chr(0x2605) : W.judge.mark[i]) : ""))
    W.list.Add(rows)
    if g.vals.Length
        W.sum.Value := StrReplace(Summary(g), "`r")
    ReplayTo(W.at)
}

ReplayTo(k) {
    static says := Map("*", "Best move", "!", "Excellent", "+", "Good", "?!", "Inaccuracy", "?", "Mistake", "??", "Blunder")
    if (!GameOpen() || !IsObject(LastG))
        return
    W := GameWin, g := LastG, k := Max(0, Min(g.moves.Length, k)), W.at := k, b := g.start
    Loop k
        b := ApplyMove(b, g.moves[A_Index])
    opt := {hi: Map(), arrows: []}, txt := "The start. Use the arrow keys or click a move. Hold right click and drag on the board to draw arrows."
    if k {
        m := g.moves[k], opt.hi[Sq(SubStr(m, 1, 2))] := 0x90F5F682, opt.hi[Sq(SubStr(m, 3, 2))] := 0x90F5F682
        txt := (Mod(k, 2) = (g.first = g.my) ? "You" : "Bot") ": " UiMoveText(m)
        if W.judge.mark.Length {
            mark := W.judge.mark[k], txt .= "   " says[mark]
            if (InStr(mark, "?") && StrLen(g.best[k]) >= 4)
                txt .= ". Better was " UiMoveText(g.best[k]), opt.arrows.Push([g.best[k], 0xC081B64C])
        }
    }
    W.now := {b: b, opt: opt}, DrawShow(), W.say.Value := txt, W.list.Choose(k + 1), GraphDraw()
}

; ---- the graph: how likely you were to win after every move. A click on it goes to that move.
GraphChance(g, k) {
    v := Chance(g.vals[k + 1])
    return (Mod(k, 2) = 0) = (g.first = g.my) ? v : 100 - v      ; it's written down for the one whose turn it is
}
GraphDraw() {
    W := GameWin, g := LastG, T := W.T, wide := W.gw, H := W.gh, bg := GBegin(wide, H, W.z), gr := bg[2], n := IsObject(g) ? g.moves.Length : 0
    GFill(gr, Argb(T.card), 0, 0, wide, H), GText(gr, "WIN CHANCE", 10, 5, 120, 14, Argb(T.dim), 10, , 0, 1)
    if (!n || g.vals.Length != n + 1) {
        GText(gr, !n ? "Your game shows up here." : Gm.loop ? "Comes when I'm not playing." : "Looking back at the game...", 0, 8, wide, H - 8, Argb(T.dim), 12), GEnd(W.graph, bg)
        return
    }
    top := 25, low := H - 8, X_(k) => 9 + (wide - 18) * k / n, Y_(p) => top + (low - top) * (1 - p / 100)
    GFill(gr, Argb(T.line), 9, Y_(50), wide - 18, 1), at := 9
    while (at < wide - 9) {                                     ; the part under the line
        k := Min(n - 0.001, (at - 8) / (wide - 18) * n), i := Floor(k), p := GraphChance(g, i) * (1 - k + i) + GraphChance(g, i + 1) * (k - i)
        GFill(gr, Argb(T.acc, 46), at, Y_(p), Min(2, wide - 9 - at), low - Y_(p)), at += 2
    }
    Loop n
        GLine(gr, Argb(T.acc), 2, X_(A_Index - 1), Y_(GraphChance(g, A_Index - 1)), X_(A_Index), Y_(GraphChance(g, A_Index)))
    if W.HasProp("judge")
        for i, lost in W.judge.lost
            if (lost > 10 && Mod(i, 2) = (g.first = g.my))      ; your mistakes
                GFill(gr, 0xFFFF5A5A, X_(i) - 3.5, Y_(GraphChance(g, i)) - 3.5, 7, 7, true)
    k := W.at, p := GraphChance(g, k), GFill(gr, 0x70FFFFFF, X_(k) - 0.5, top - 4, 1, low - top + 4), GFill(gr, 0xFFFFFFFF, X_(k) - 4.5, Y_(p) - 4.5, 9, 9, true)
    GText(gr, (k ? "Move " (k + (g.first = "b" ? 2 : 1)) // 2 : "Start") "   " Round(p) "%", wide - 170, 4, 160, 16, Argb(T.txt), 12, , 2, 1), GEnd(W.graph, bg)
}
GraphHit(*) {
    p := Buffer(8), DllCall("GetCursorPos", "ptr", p), DllCall("ScreenToClient", "ptr", GameWin.graph.Hwnd, "ptr", p), GraphGo(NumGet(p, 0, "int") / GameWin.z)
}
GraphGo(x) {
    if (IsObject(LastG) && LastG.moves.Length && LastG.vals.Length)
        ReplayTo(Round((x - 9) / (GameWin.gw - 18) * LastG.moves.Length))
}

; ---- your own arrows: right click and drag. The same one again takes it away, a left click clears that position.
DrawShow() {
    W := GameWin, o := W.now.opt, all := []
    for a in o.arrows
        all.Push(a)
    if W.draw.Has(W.at)
        for m in W.draw[W.at]
            all.Push([m, 0xD0FFAA00])
    if (IsObject(W.drag) && W.drag.to != "" && W.drag.to != W.drag.from)
        all.Push([W.drag.from W.drag.to, 0x90FFAA00])
    BoardPic(W.pic, W.now.b, LastG.flip, W.S, W.T, {hi: o.hi, arrows: all})
}
DrawReady() => IsObject(Ui) && Ui.page = "games" && GameOpen() && IsObject(LastG) && GameWin.HasProp("now")
; The square under the mouse, "" when it isn't on that board.
DrawAt() {
    pt := Buffer(8), DllCall("GetCursorPos", "ptr", pt), r := Buffer(16), DllCall("GetWindowRect", "ptr", GameWin.pic.Hwnd, "ptr", r)
    l := NumGet(r, 0, "int"), u := NumGet(r, 4, "int"), size := (NumGet(r, 8, "int") - l) / 8
    return DrawSquare((NumGet(pt, 0, "int") - l) / size, (NumGet(pt, 4, "int") - u) / size)
}
DrawSquare(x, y) {
    x := Floor(x), y := Floor(y)
    return x < 0 || y < 0 || x > 7 || y > 7 ? "" : Chr(97 + (LastG.flip ? 7 - x : x)) (LastG.flip ? y + 1 : 8 - y)
}
DrawStart(*) {
    if (!DrawReady() || (at := DrawAt()) = "")
        return
    GameWin.drag := {from: at, to: "", k: GameWin.at}, SetTimer(DrawStep, 30)
    return 0
}
DrawStep() {
    if (!DrawReady() || !IsObject(d := GameWin.drag) || d.k != GameWin.at) {
        SetTimer DrawStep, 0
        if DrawReady()
            GameWin.drag := ""
        return
    }
    at := DrawAt()
    if !GetKeyState("RButton") {
        SetTimer(DrawStep, 0), GameWin.drag := "", DrawPut(d.from, at)
        return
    }
    if (at != d.to)
        d.to := at, DrawShow()
}
DrawPut(from, to) {
    W := GameWin
    if (to != "" && to != from) {
        if !W.draw.Has(W.at)
            W.draw[W.at] := []
        for i, m in W.draw[W.at]
            if (m = from to) {
                W.draw[W.at].RemoveAt(i)
                return DrawShow()
            }
        W.draw[W.at].Push(from to)
    }
    DrawShow()
}
DrawClear(*) {
    if (DrawReady() && GameWin.draw.Has(GameWin.at) && DrawAt() != "")
        GameWin.draw.Delete(GameWin.at), DrawShow()
}

ReplayMistake() {
    if (!GameOpen() || !IsObject(LastG) || !GameWin.judge.mark.Length)
        return
    n := LastG.moves.Length
    Loop n {
        i := Mod(GameWin.at + A_Index - 1, n) + 1
        if (GameWin.judge.lost[i] > 10)
            return ReplayTo(i)
    }
    GameWin.say.Value := "No mistakes in this one."
}

; ---------------------------------------------------------------- Pacifist, Speedrun and Random
; What this game is played in: a kind, or the style itself for a mix. Random picks another one for every move.
GameStyle() {
    static last := "", all := ["Aggressive", "Attack", "Checks", "Sacrifice", "Pawn storm", "Troll", "King walk", "Rook army", "Knight army", "Queen army", "Bishop army", "Speedrun", "Pacifist", "Humiliation", "Copycat"]
    kind := KindOf(PlayStyle)
    if (kind != "Random")
        return kind = "" || kind = "Mix" ? PlayStyle : kind
    while (Gm.roll = "") {
        x := all[Random(1, all.Length)]
        if (x != last)
            Gm.roll := last := x, Gm.rollAt := Gm.moves.Length
    }
    return Gm.roll
}
; Random gets a new style for this move. Looking at the same move again keeps it.
StyleRoll() {
    if (GameKind() = "Random" && Gm.rollAt != Gm.moves.Length)
        Gm.roll := "", GameStyle(), Note("Style for this move: " Gm.roll), UiInfo()
}
; What the whole game counts as.
GameKind() => KindOf(PlayStyle) = "Random" ? "Random" : GameStyle()

; The kind of this style that's picked, "" for a style without kinds. How it's called on the screen. And in which style a kind is.
KindOf(how) => StyleKinds.Has(how) ? KindNow[how] : ""
StyleName(how) => OldStyles.Has(how) ? OldStyles[how] ": " how : how

StyleNow(name) {
    for style, kinds in StyleKinds
        for k in kinds
            if (k = name && k != "Mix")
                return style
    return name
}

; Games with a style, counting the older ones that are part of it now.
StyleCount(name, res) {
    n := Number(IniRead(Ini, "Styles", name " " res, 0))
    for old, now in OldStyles
        n += now = name ? Number(IniRead(Ini, "Styles", old " " res, 0)) : 0
    return n
}

Takes(m) {
    a := Sq(SubStr(m, 1, 2)), b := Sq(SubStr(m, 3, 2))
    return Gm.board[b + 1] != "." || Gm.board[a + 1] = "p" && Mod(a, 8) != Mod(b, 8)
}

; Pacifist: takes nothing unless it has to. It still wants to win, so it won't stand worse for it.
CalmMove(lines) {
    top := lines[1], pick := top, seen := Been(&idle), most := -99999, foe := Gm.my = "w" ? "b" : "w"
    if (idle >= 30)                                             ; getting nowhere: just finish it
        return top
    for x in lines {
        drop := top.val - x.val, after := ApplyMove(Gm.board, x.m), k := Letters(after) foe, times := seen.Has(k) ? seen[k] : 0
        if (top.val > 90000) {
            if (x.val < 90000 || x.score > top.score + 2)
                continue
            like := -30 * x.score
        } else {
            if (times >= 2 || x.val < Min(top.val, -80) || top.val > 100 && !x.val || top.val > 500 && x.val < 200)     ; 0 on the dot is a draw
                continue
            like := -Min(drop, 1500) * 0.3 + Attacking(x.m, Gm.my, foe) * 0.5
            Loop 64 {                                           ; no offering trades either: those end in taking back
                c := SubStr(k, A_Index, 1)
                if (c != "." && (Gm.my = "w") = !!IsUpper(c) && Cheapest(after, A_Index - 1, foe))
                    like -= 40
            }
        }
        like -= (Takes(x.m) ? 1000 : 0) + times * 100
        if (like > most)
            most := like, pick := x
    }
    return pick
}

; Speedrun: checks, moves at the king, and above all threats of mate, because a bot that misses one is done.
RushMove(lines, foe, ms, only) {
    top := lines[1], pick := top, most := -99999, seen := Been(&idle), looked := 0, queens := InStr(Letters(Gm.board), Gm.my = "w" ? "Q" : "q", true)
    if (top.val > 90000)
        return top                                              ; the shortest mate there is
    if (top.val >= 350 && ms) {                                 ; winning: look further, only for the mate
        r := Eng.Rate(ms, only)
        if (r.val > 90000)
            return {m: r.m, val: r.val, score: 100000 - r.val, mate: true, depth: top.depth, pv: [r.m]}
        for x in lines
            if (x.m = r.m)
                top := pick := x
    }
    for x in lines {
        drop := top.val - x.val, after := ApplyMove(Gm.board, x.m), k := Letters(after) foe
        if (seen.Has(k) || (top.val >= 300 ? drop > 150 || x.val < 250 : drop > 60 || x.val < Min(top.val, -60)))
            continue
        hits := KingInCheck(after, foe), like := Attacking(x.m, Gm.my, foe) * 0.6 - drop + (hits ? 30 : 0)
        if (queens && !InStr(Letters(after), Gm.my = "w" ? "Q" : "q", true) || queens && Cheapest(after, InStr(Letters(after), Gm.my = "w" ? "Q" : "q", true) - 1, foe))
            like -= 40                                          ; no queen swaps: she does the mating
        if (!hits && ++looked <= 14 && MateNext(after))
            like += 110
        if (like > most)
            most := like, pick := x
    }
    Eng.Position(Gm.moves, Gm.fen)
    return pick
}

; Would it be mate at once if they did nothing about it?
MateNext(board) {
    Eng.Position([], BoardFen(board) " " Gm.my " - - 0 1"), Eng.Send("go depth 2")
    for line in Eng.Until("^bestmove", 3000)
        if InStr(line, "score mate 1 ")
            return true
    return false
}

; ---------------------------------------------------------------- achievements
; Looked at when a game ends. Kept in the settings file as [Awards] name = day.
AwardList() {
    static list := [["win1", "First blood", "Win a game"], ["win10", "Double digits", "Win 10 games"], ["win50", "Half a hundred", "Win 50 games"], ["win100", "Bot hunter", "Win 100 games"]
        , ["run5", "On fire", "Win 5 in a row"], ["run10", "Unstoppable", "Win 10 in a row"], ["fast", "Speedrunner", "Win in 15 moves or less"], ["long", "Marathon", "Win after 80 moves or more"]
        , ["rook4", "Rook factory", "Make 4 rooks in one game"], ["rook7", "Rook apocalypse", "Make 7 rooks in one game"], ["knight5", "The cavalry", "Make 5 knights in one game"]
        , ["pawns", "Pawn guardian", "Win without losing a pawn"], ["clean", "Untouchable", "Win without losing anything"], ["calm", "Peaceful", "Win taking 3 pieces or less"]
        , ["king", "Tourist", "Win after your king reached the far side"], ["back", "Comeback", "Win after being 5 points behind"], ["noqueen", "Who needs a queen?", "Win after losing your queen"]
        , ["pawnmate", "Embarrassing", "Checkmate with a pawn"], ["horse", "Neigh", "Checkmate with a knight"], ["styles", "All-rounder", "Win with 5 different styles"], ["bare", "Humiliated", "Win after taking every single piece"], ["parrot", "Parrot", "Copy 10 of their moves in one game"]]
    return list
}

GameFacts(g) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9)
    f := {moves: 0, took: 0, lost: 0, pawns: 0, queen: false, r: 0, n: 0, b: 0, q: 0, far: 0, low: 0, last: "", bare: false, copied: 0, most: Map("r", 0, "n", 0, "b", 0, "q", 0)}, b := g.start, side := g.first, was := ""
    for m in g.moves {
        me := side = g.my, a := Sq(SubStr(m, 1, 2)), t := Sq(SubStr(m, 3, 2)), p := StrLower(b[a + 1]), got := StrLower(b[t + 1]), new := StrLower(SubStr(m, 5))
        if (got = "." && p = "p" && Mod(a, 8) != Mod(t, 8))
            got := "p"
        b := ApplyMove(b, m), side := side = "w" ? "b" : "w", before := was, was := m
        if !me {
            if (got != ".")
                f.lost++, f.pawns += got = "p", f.queen := f.queen || got = "q"
            continue
        }
        f.moves++, f.took += got != ".", f.r += new = "r", f.n += new = "n", f.b += new = "b", f.q += new = "q", f.copied += before != "" && m = Mirrored(before), f.last := new = "" ? p : new, have := Map("r", 0, "n", 0, "b", 0, "q", 0), theirs := 0
        if (p = "k")
            f.far := Max(f.far, g.my = "w" ? t // 8 + 1 : 8 - t // 8)
        diff := 0
        for q in b
            if (q != "." && q != "k") {
                own := IsUpper(q) = (g.my = "w"), diff += worth[StrLower(q)] * (own ? 1 : -1), theirs += !own
                if (own && q != "p")
                    have[StrLower(q)]++
            }
        f.low := Min(f.low, diff), f.bare := !theirs
        for q, n in have
            f.most[q] := Max(f.most[q], n)
    }
    return f
}

AwardCheck(g, show := true) {
    f := GameFacts(g), won := g.res = "Wins", whole := g.fen = "", wins := Number(IniRead(Ini, "Stats", "Wins", 0)), run := Number(IniRead(Ini, "Stats", "Streak", 0)), kinds := 0
    for name in WinStyles
        kinds += StyleCount(name, "Wins") > 0
    ok := Map("win1", won, "win10", won && wins >= 10, "win50", won && wins >= 50, "win100", won && wins >= 100, "run5", won && run >= 5, "run10", won && run >= 10
        , "fast", won && whole && f.moves <= 15, "long", won && f.moves >= 80, "rook4", f.r >= 4, "rook7", f.r >= 7, "knight5", f.n >= 5
        , "pawns", won && whole && !f.pawns, "clean", won && whole && !f.lost, "calm", won && whole && f.took <= 3, "king", won && f.far = 8, "back", won && f.low <= -5
        , "noqueen", won && f.queen, "pawnmate", won && f.last = "p", "horse", won && f.last = "n", "styles", won && kinds >= 5, "bare", won && f.bare, "parrot", f.copied >= 10)
    got := []
    for a in AwardList()
        if (ok[a[1]] && IniRead(Ini, "Awards", a[1], "") = "")
            IniWrite(FormatTime(, "yyyy-MM-dd"), Ini, "Awards", a[1]), got.Push(a)
    if (show && got.Length)
        AwardShow(got)
    return got
}

; A small box by the panel for a few seconds. It never takes a click meant for the game.
AwardShow(got, head := "") {
    static box := ""
    try box.Destroy()
    T := Ui.T, W := 340, rows := Min(got.Length, 4), H := 48 + rows * 40 + (got.Length > rows ? 20 : 0)
    box := g := ZGui("+AlwaysOnTop -Caption +ToolWindow +E0x08000020 -DPIScale", "Chess Player - Achievement", Min(1.25, Ui.z))
    WinSetTransparent 250, g.Hwnd
    g.BackColor := T.card, g.Paint(DecoPop.Bind(W, H, 0x2605, "FFC83D"))
    g.SetFont("s9 Bold cFFC83D", "Segoe UI"), g.AddText(Format("x18 y14 w{}", W - 36), head != "" ? head : got.Length > 1 ? got.Length " ACHIEVEMENTS UNLOCKED" : "ACHIEVEMENT UNLOCKED")
    Loop rows {
        a := got[A_Index], y := A_Index * 40 - 2
        g.SetFont("s11 Bold c" T.txt), g.AddText(Format("x18 y{} w{} h20", y, W - 36), Chr(0x2605) " " a[2])
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x36 y{} w{} h18", y + 20, W - 54), a[3])
    }
    if (got.Length > rows)
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y{} w{} h18", H - 26, W - 36), "and " got.Length - rows " more")
    W := Round(W * g.z), H := Round(H * g.z), at := UpdateSpot(W, H, true)
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g)
    SetTimer () => Shut(g), -7000
    Shut(x) {
        try x.Destroy()
    }
}

AwardsOpen(*) {
    T := Ui.T, list := AwardList(), have := 0, g := PageStart("awards", 700, 60 + Ceil(list.Length / 2) * 50, 68)
    for a in list
        have += IniRead(Ini, "Awards", a[1], "") != ""
    PageHead(g, "Achievements", have " of " list.Length " unlocked."), g.AddProgress(Format("x22 y8 w656 h10 Range0-{} cFFC83D Background{}", list.Length, T.line), have)
    for i, a in list {
        day := IniRead(Ini, "Awards", a[1], ""), half := Ceil(list.Length / 2), x := i > half ? 354 : 22, y := 30 + Mod(i - 1, half) * 50
        g.Paint(Award_.Bind(x, y, day != "", a[2], a[3]))
    }
    Award_(x, y, on, name, says, gr) {
        Glass(gr, x, y, 324, 45, 11, T.card)
        if on
            GPill(gr, x, y, 324, 45, 11, 0x38FFC83D, 0x04FFC83D, true), GEdge(gr, x + 0.5, y + 0.5, 323, 44, 11, 0x70FFC83D)
        GText(gr, Chr(on ? 0x2605 : 0x2606), x + 5, y, 40, 44, on ? 0xFFFFC83D : Argb(T.dim, 90), 27, "Segoe UI Symbol"), GText(gr, name, x + 50, y + 4, 268, 20, Argb(on ? "FFFFFF" : T.dim), 14, , 0, 1), GText(gr, says, x + 50, y + 23, 268, 17, Argb(T.dim, on ? 255 : 150), 11, , 0, 1)
    }
    PageShow(g)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 20, "int*", 1, "uint", 4)
}

; ---------------------------------------------------------------- the win screen
; Over the board for about four seconds. Clicks go straight through it.
; Puts a drawing on a see-through window, a = how solid (0 to 1). The drawing is gone after this.
Layer(hwnd, bg, W, H, a := 1) {
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", bg[1], "ptr*", &hbm := 0, "uint", 0)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr"), old := DllCall("SelectObject", "ptr", dc, "ptr", hbm, "ptr")
    ok := DllCall("UpdateLayeredWindow", "ptr", hwnd, "ptr", 0, "ptr", 0, "int64*", W | H << 32, "ptr", dc, "int64*", 0, "uint", 0, "uint*", 0x01000000 | Round(255 * Max(0, Min(1, a))) << 16, "uint", 2)
    DllCall("SelectObject", "ptr", dc, "ptr", old), DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", hbm)
    return ok
}

; How wide a bold text comes out.
GWide(txt, size) {
    bg := GBegin(4, 4)
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &fam := 0)
    DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", 1, "int", 2, "ptr*", &fnt := 0)
    DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &fmt := 0)
    rc := Buffer(16, 0), NumPut("float", 9000, "float", 900, rc, 8), box := Buffer(16, 0)
    DllCall("gdiplus\GdipMeasureString", "ptr", bg[2], "wstr", txt, "int", -1, "ptr", fnt, "ptr", rc, "ptr", fmt, "ptr", box, "ptr", 0, "ptr", 0)
    DllCall("gdiplus\GdipDeleteFont", "ptr", fnt), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fam)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    return NumGet(box, 8, "float")
}

; Trash talk in a big speech bubble right by the board. Clicks go through it and it never covers the board
; if there's room anywhere next to it.
TalkShow(txt, col) {
    static g := "", t0 := 0, say := "", tint := 0, W := 0, H := 0, z := 1
    if !Brd.w
        return
    k := Max(0.75, Min(1.3, Brd.w / 900)), z := k, say := txt, tint := col
    W := Round((GWide(txt, 34) + 130) * k), H := Round(84 * k), at := TalkSpot(W, H)
    if !IsObject(g)
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020 -DPIScale", "Chess Player - Talk")
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g)
    t0 := A_TickCount
    SetTimer Frame_, 16
    Frame_()
    Frame_() {
        local s := (A_TickCount - t0) / 1000, pop, bg, w1, h1
        if (s > 4.2) {
            SetTimer Frame_, 0
            g.Destroy(), g := ""
            return
        }
        if (s > 0.4 && s < 3.7) {                               ; nothing moves: draw it once more and wait
            SetTimer Frame_, -Max(20, Round(3700 - s * 1000))
            pop := 1
        } else {
            SetTimer Frame_, 16
            pop := s < 0.16 ? 0.7 + 0.35 * s / 0.16 : s < 0.28 ? 1.05 - 0.05 * (s - 0.16) / 0.12 : 1
        }
        bg := GBegin(W, H), w1 := W / z, h1 := H / z
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", bg[2], "float", W / 2, "float", H / 2, "int", 0)
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", bg[2], "float", z * pop * 0.95, "float", z * pop * 0.95, "int", 0)
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", bg[2], "float", -w1 / 2, "float", -h1 / 2, "int", 0)
        GRound(bg[2], tint, 0, 0, w1, h1, 22), GRound(bg[2], 0xFFFFFFFF, 5, 5, w1 - 10, h1 - 10, 18)
        GFill(bg[2], tint, 17, 17, 50, 50, true), GText(bg[2], Chr(0x265E), 17, 14, 50, 54, 0xFFFFFFFF, 36, "Segoe UI Symbol")
        GText(bg[2], say, 72, 5, w1 - 84, h1 - 12, 0xFF14161C, 34)
        Layer(g.Hwnd, bg, W, H, s > 3.7 ? (4.2 - s) / 0.5 : 1)
    }
}

; Above the board, under it, or next to it. If it all is full: over the top edge of the board (my own pictures don't show it).
TalkSpot(W, H) {
    mid := Brd.x + (Brd.w - W) // 2
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (Brd.x + Brd.w // 2 < l || Brd.x + Brd.w // 2 >= r || Brd.y + Brd.h // 2 < t || Brd.y + Brd.h // 2 >= b)
            continue
        x := Max(l + 4, Min(r - W - 4, mid))
        for at in [[x, Brd.y - H - 6], [x, Brd.y + Brd.h + 6], [Brd.x + Brd.w + 12, Brd.y + Brd.h // 3], [Brd.x - W - 12, Brd.y + Brd.h // 3]]
            if (at[1] >= l && at[1] + W <= r && at[2] >= t && at[2] + H <= b)
                return at
        return [x, Max(t, Brd.y)]
    }
    return [mid, Brd.y]
}

; The win, on the board itself: the piece that gives mate strikes their king on its own square, the king breaks
; into pieces, the board goes dark in a wave from there and the word comes up.
WinScreen(line) {
    static on := ""
    if IsObject(on)
        return
    o := WinMake(line, Brd.w, Brd.h)
    if !IsObject(o)
        return
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020 -DPIScale", "Chess Player - Checkmate")
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", StreamOn && !QueueOn ? 0 : 0x11)
    g.Show(Format("x{} y{} w{} h{} NoActivate", Brd.x, Brd.y, o.w, o.h))
    on := g, t0 := A_TickCount
    SetTimer Frame_, 16
    Frame_() {
        local s := (A_TickCount - t0) / 1000
        if (s > o.ends) {
            SetTimer Frame_, 0
            on := "", g.Destroy(), WinFree(o)
            return
        }
        WinDraw(o, s), WinPut(o, g.Hwnd, s > o.ends - 0.45 ? (o.ends - s) / 0.45 : 1)
        if (s > o.still && s < o.ends - 0.45)                   ; nothing moves: wait for the end
            SetTimer Frame_, -Max(16, Round((o.ends - 0.45 - s) * 1000))
        else
            SetTimer Frame_, 16
    }
}

; Everything that's worked out once: where the king and the pieces that hit it are, the letters and the pieces it breaks into.
WinMake(line, W, H) {
    mine := Gm.my = "w", king := mine ? "k" : "K", at := -1, by := [], S := W / 8, V := H / 8
    for i, p in Gm.board
        if (p == king)
            at := i - 1
    if (at < 0)
        return ""
    X_(i) => (Gm.flip ? 7 - Mod(i, 8) : Mod(i, 8)) * S
    Y_(i) => (Gm.flip ? i // 8 : 7 - i // 8) * V
    Mine_(p) => p != "." && !!IsUpper(p) = mine
    for i, p in Gm.board {
        if !Mine_(p)
            continue
        one := Gm.board.Clone()                                 ; the others only stand in the way
        for j, q in Gm.board
            if (j != i && Mine_(q))
                one[j] := mine ? "x" : "X"
        if KingInCheck(one, mine ? "b" : "w")
            by.Push([X_(i - 1) + S / 2, Y_(i - 1) + V / 2])
    }
    o := {w: W, h: H, s: S, v: V, x: X_(at), y: Y_(at), by: by, line: line, hit: 0.62, still: 2.5, ends: 4.4, far: 0, sq: [], bits: [], chips: []}
    Loop 64 {
        x := Mod(A_Index - 1, 8) * S, y := (A_Index - 1) // 8 * V, d := Sqrt(((x - o.x) / S) ** 2 + ((y - o.y) / V) ** 2)
        o.sq.Push([Round(x), Round(y), Round(x + S) - Round(x), Round(y + V) - Round(y), d]), o.far := Max(o.far, d)
    }
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI Symbol", "ptr", 0, "ptr*", &fam := 0)
    bg := GBegin(Ceil(S), Ceil(V)), GFill(bg[2], 0xFFD82C36, 0, 0, S + 1, V + 1), GPiece(bg[2], fam, king, 0, 0, S), DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fam)
    DllCall("gdiplus\GdipCreateTexture", "ptr", bg[1], "int", 4, "ptr*", &tx := 0), o.pic := bg[1], o.tex := tx
    n := 5, pt := []                                            ; a crooked grid, each cell cut in two
    Loop (n + 1) ** 2 {
        c := Mod(A_Index - 1, n + 1), r := (A_Index - 1) // (n + 1), j := S / n * 0.32
        pt.Push([c * S / n + (c && c < n ? Random(-j, j) : 0), r * V / n + (r && r < n ? Random(-j, j) : 0)])
    }
    Loop n * n {
        c := Mod(A_Index - 1, n), r := (A_Index - 1) // n, a := r * (n + 1) + c + 1
        for tri in [[a, a + 1, a + n + 1], [a + 1, a + n + 2, a + n + 1]] {
            p := [pt[tri[1]], pt[tri[2]], pt[tri[3]]], cx := (p[1][1] + p[2][1] + p[3][1]) / 3, cy := (p[1][2] + p[2][2] + p[3][2]) / 3
            pts := Buffer(24)
            for i, q in p
                NumPut("float", q[1] - cx, "float", q[2] - cy, pts, (i - 1) * 8)
            o.bits.Push({p: pts, x: cx, y: cy, vx: (cx - S / 2) * Random(3.0, 7.5) + Random(-0.6, 0.6) * S, vy: (cy - V / 2) * Random(2.0, 5.0) - Random(1.5, 5.0) * V, spin: Random(-620, 620)})
        }
    }
    Loop 26
        o.chips.Push({a: Random(0, 628) / 100, v: Random(1.5, 6.5) * S, s: Random(0.03, 0.09) * S})
    word := "Checkmate", o.size := 100, full := 0, o.letters := []
    for c in StrSplit(word)
        full += GWide(c, 100)
    o.size := 100 * W * 0.8 / full, x := W * 0.1
    for c in StrSplit(word)
        wide := GWide(c, 100) * o.size / 100, o.letters.Push([c, x + wide / 2]), x += wide
    o.top := o.y + V / 2 < H / 2 ? H * 0.56 : H * 0.30          ; away from the king's square
    bi := Buffer(40, 0), NumPut("uint", 40, "int", W, "int", -H, "ushort", 1, "ushort", 32, bi), o.dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")      ; drawn on over and over, a new one each time is slow
    o.dib := DllCall("CreateDIBSection", "ptr", o.dc, "ptr", bi, "uint", 0, "ptr*", &px := 0, "ptr", 0, "uint", 0, "ptr"), o.old := DllCall("SelectObject", "ptr", o.dc, "ptr", o.dib, "ptr")
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", W, "int", H, "int", W * 4, "int", 0xE200B, "ptr", px, "ptr*", &bmp := 0), DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &gr := 0), o.bmp := bmp, o.gr := gr
    DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
    o.acc := Ui.T.HasProp("acc") ? Integer("0x" Ui.T.acc) : 0x4DF0A0
    return o
}
WinFree(o) {
    DllCall("gdiplus\GdipDeleteBrush", "ptr", o.tex), DllCall("gdiplus\GdipDisposeImage", "ptr", o.pic), DllCall("gdiplus\GdipDeleteGraphics", "ptr", o.gr), DllCall("gdiplus\GdipDisposeImage", "ptr", o.bmp)
    DllCall("SelectObject", "ptr", o.dc, "ptr", o.old), DllCall("DeleteObject", "ptr", o.dib), DllCall("DeleteDC", "ptr", o.dc)
}
WinPut(o, hwnd, a) {
    DllCall("gdiplus\GdipFlush", "ptr", o.gr, "int", 1)
    return DllCall("UpdateLayeredWindow", "ptr", hwnd, "ptr", 0, "ptr", 0, "int64*", o.w | o.h << 32, "ptr", o.dc, "int64*", 0, "uint", 0, "uint*", 0x01000000 | Round(255 * Max(0, Min(1, a))) << 16, "uint", 2)
}

; One picture of it, s seconds in.
WinDraw(o, s) {
    gr := o.gr, u := o.s, cx := o.x + u / 2, cy := o.y + o.v / 2, after := s - o.hit
    Ease_(k) => 1 - (1 - Max(0, Min(1, k))) ** 3
    Move_(x, y) => DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", x, "float", y, "int", 0)
    DllCall("gdiplus\GdipGraphicsClear", "ptr", gr, "uint", 0), DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 3)
    for q in o.sq {
        dark := 110 * Ease_((s - q[5] * 0.02) / 0.3)            ; a little darker at first, nearly black in a wave after the hit
        if (after > 0)
            dark += 122 * Ease_((after - q[5] * 0.055) / 0.35)
        if q[5]
            GFill(gr, Round(dark) << 24 | 0x0B0D12, q[1], q[2], q[3], q[4])
        ring := after > 0 ? 1 - Abs(after - q[5] * 0.055 - 0.05) / 0.085 : 0
        if (ring > 0 && q[5])
            GFill(gr, Round(190 * ring * (1 - q[5] / (o.far + 3))) << 24 | o.acc, q[1], q[2], q[3], q[4])
    }
    ; the king's square: goes red, and leaves a hole
    red := Ease_((s - 0.2) / 0.4), hot := after > 0 ? 0.45 * Max(0, 1 - after / 0.9) : red
    GFill(gr, Round(255 * Ease_(s / 0.15)) << 24 | Round(40 + 176 * hot) << 16 | Round(14 + 30 * hot) << 8 | Round(20 + 34 * hot), Round(o.x), Round(o.y), Round(o.x + u) - Round(o.x), Round(o.y + o.v) - Round(o.y))
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4)
    k := (s - 0.3) / (o.hit - 0.3)
    if (k > 0 && after < 0.35)                                  ; the strike
        for p in o.by {
            a := Min(1, k) ** 2, z := Max(0, after / 0.35), x1 := p[1] + (cx - p[1]) * Ease_(z), y1 := p[2] + (cy - p[2]) * Ease_(z), x2 := p[1] + (cx - p[1]) * a, y2 := p[2] + (cy - p[2]) * a
            GLine(gr, 0x50000000 | o.acc, u * 0.3 * (1 - z), x1, y1, x2, y2), GLine(gr, 0xFF000000 | o.acc, u * 0.13 * (1 - z), x1, y1, x2, y2), GLine(gr, 0xFFFFFFFF, u * 0.05 * (1 - z), x1, y1, x2, y2)
        }
    if (after < 0) {                                            ; the king, shaking more and more
        DllCall("gdiplus\GdipSetClipRect", "ptr", gr, "float", o.x, "float", o.y, "float", u, "float", o.v, "int", 0)
        j := u * 0.035 * Max(0, k), Move_(o.x + j * Sin(s * 130), o.y + j * Cos(s * 110))
        DllCall("gdiplus\GdipFillRectangle", "ptr", gr, "ptr", o.tex, "float", 0, "float", 0, "float", u, "float", o.v)
        DllCall("gdiplus\GdipResetWorldTransform", "ptr", gr), DllCall("gdiplus\GdipResetClip", "ptr", gr)
        if (red < 1)                                            ; still turning red
            GFill(gr, Round(200 * (1 - red)) << 24 | 0x0B0D12, o.x, o.y, u, o.v)
    } else {
        if (after < 0.16)
            GFill(gr, Round(235 * (1 - after / 0.16)) << 24 | 0xFFFFFF, cx - u * (0.5 + 5 * after), cy - u * (0.5 + 5 * after), u * (1 + 10 * after), u * (1 + 10 * after), true)
        if (after < 0.7)
            for c in o.chips
                d := c.v * after * (1 - after * 0.5), z := c.s * (1 - after / 0.7), GFill(gr, 0xFF000000 | (Mod(A_Index, 2) ? o.acc : 0xFFFFFF), cx + Cos(c.a) * d - z / 2, cy + Sin(c.a) * d - z / 2, z, z, true)
        if (after < 1.5)
            for b in o.bits {
                y := o.y + b.y + b.vy * after + 7 * o.v * after * after, z := 1.25 * Min(1, (1.5 - after) / 0.5)
                if (y > o.h + u)
                    continue
                Move_(o.x + b.x + b.vx * after, y), DllCall("gdiplus\GdipRotateWorldTransform", "ptr", gr, "float", b.spin * after, "int", 0), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", z, "float", z, "int", 0)
                DllCall("gdiplus\GdipTranslateTextureTransform", "ptr", o.tex, "float", -b.x, "float", -b.y, "int", 0)
                DllCall("gdiplus\GdipFillPolygon", "ptr", gr, "ptr", o.tex, "ptr", b.p, "int", 3, "int", 0)
                DllCall("gdiplus\GdipResetTextureTransform", "ptr", o.tex), DllCall("gdiplus\GdipResetWorldTransform", "ptr", gr)
            }
    }
    ; the word rises out of a line, one letter after the other
    t := after - 0.5, tall := o.size * 1.3, base := o.top + tall
    if (t > 0) {
        DllCall("gdiplus\GdipSetClipRect", "ptr", gr, "float", 0, "float", o.top - tall, "float", o.w, "float", tall * 2, "int", 0)
        for i, c in o.letters
            if ((k := (t - i * 0.035) / 0.42) > 0)
                GText(gr, c[1], c[2] - o.size, o.top + tall * (1 - Ease_(k)), o.size * 2, tall, 0xFFFFFFFF, o.size)
        DllCall("gdiplus\GdipResetClip", "ptr", gr)
        wide := o.w * 0.8 * Ease_(t / 0.5), GFill(gr, 0xFF000000 | o.acc, o.w / 2 - wide / 2, base, wide, Max(2, o.w * 0.005))
        if ((k := Ease_((t - 0.55) / 0.4)) > 0)
            GText(gr, o.line, 0, base + o.w * (0.02 + 0.02 * (1 - k)), o.w, o.w * 0.07, Round(225 * k) << 24 | 0xFFFFFF, o.w * 0.038)
    }
}

; ---------------------------------------------------------------- the chess clock
; Its own clock, only for the moves it plays by itself. At 0:00 it keeps playing, as fast as it can.
ClockNew(left := "") {
    Ck.on := ClockMins > 0, Ck.left := left != "" ? Number(left) : ClockMins * 60000, Ck.at := 0, Ck.gave := 0
    ClockShow()
}
ClockGo() {
    if (PlayMode = "Manual")
        return ClockStop()
    if (Ck.on && !Ck.at)
        Ck.at := A_TickCount, Ck.gave := 0, SetTimer(ClockShow, 200), ClockShow()
}
ClockStop(moved := false) {
    if Ck.at {
        used := A_TickCount - Ck.at, Ck.left := Max(0, Ck.left - used), Ck.at := 0
        if (moved && Ck.gave)                                   ; how long the mouse and the board take
            Ck.lag := Min(3000, Ck.lag * 0.7 + Max(0, used - Ck.gave) * 0.3)
    }
    SetTimer(ClockShow, 0), ClockShow()
}
ClockNow() => Max(0, Ck.left - (Ck.at ? A_TickCount - Ck.at : 0))
; The think time you picked, or less when the clock says so.
ClockThink(ms) {
    if (!Ck.on || !Ck.at)
        return ms
    return Ck.gave := Round(Min(ms, Max(50, ClockNow() / Max(25, 45 - Gm.moves.Length // 2) - Ck.lag)))
}
ClockShow() {
    if !IsObject(Ui)
        return
    s := Ceil(ClockNow() / 1000), txt := Ck.on && PlayMode != "Manual" ? "CLOCK  " s // 60 ":" Format("{:02}", Mod(s, 60)) : ""
    col := s <= 30 ? "FF6B6B" : Ck.at ? "4DF0A0" : Ui.T.txt
    for c in [Ui.clock, Ui.mini.clock]
        if (c.Value != txt || c.col != col)
            c.col := col, c.SetFont("c" col), c.Value := txt
}

; ---------------------------------------------------------------- openings
; Kept in "Chess Games.ini": won|lost|drew as white, then the same as black.
OpeningBook(way := false) {
    static book := "", spots := Map(), lines := []
    if IsObject(book)
        return way = 2 ? lines : way ? spots : book
    book := Map(), book.CaseSense := "On", spots.CaseSense := "On", spots[Together(StartBoard(), "") 0] := 1
    for line in StrSplit("
    (
King's Pawn|e2e4
Queen's Pawn|d2d4
English Opening|c2c4
Reti Opening|g1f3
Bird's Opening|f2f4
Larsen's Opening|b2b3
Polish Opening|b2b4
King's Fianchetto|g2g3
Grob's Attack|g2g4
Van Geet Opening|b1c3
Van 't Kruijs Opening|e2e3
Mieses Opening|d2d3
Saragossa Opening|c2c3
Anderssen's Opening|a2a3
Ware Opening|a2a4
Barnes Opening|f2f3
Clemenz Opening|h2h3
Kadas Opening|h2h4
Sodium Attack|b1a3
Amar Opening|g1h3
King's Pawn Game|e2e4 e7e5
Sicilian Defense|e2e4 c7c5
Sicilian Najdorf|e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6
Sicilian Dragon|e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 g7g6
Sicilian Alapin|e2e4 c7c5 c2c3
Closed Sicilian|e2e4 c7c5 b1c3
Smith-Morra Gambit|e2e4 c7c5 d2d4 c5d4 c2c3
French Defense|e2e4 e7e6
French Winawer|e2e4 e7e6 d2d4 d7d5 b1c3 f8b4
French Advance|e2e4 e7e6 d2d4 d7d5 e4e5
French Exchange|e2e4 e7e6 d2d4 d7d5 e4d5
Caro-Kann Defense|e2e4 c7c6
Caro-Kann Advance|e2e4 c7c6 d2d4 d7d5 e4e5
Caro-Kann Exchange|e2e4 c7c6 d2d4 d7d5 e4d5
Alien Gambit|e2e4 c7c6 d2d4 d7d5 b1c3 d5e4 c3e4 g8f6 e4g5 h7h6 g5f7
Halloween Gambit|e2e4 e7e5 g1f3 b8c6 b1c3 g8f6 f3e5
Cochrane Gambit|e2e4 e7e5 g1f3 g8f6 f3e5 d7d6 e5f7
Wing Gambit|e2e4 c7c5 b2b4
Goring Gambit|e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 c2c3
Muzio Gambit|e2e4 e7e5 f2f4 e5f4 g1f3 g7g5 f1c4 g5g4 e1g1
Allgaier Gambit|e2e4 e7e5 f2f4 e5f4 g1f3 g7g5 h2h4 g5g4 f3g5
Bishop's Gambit|e2e4 e7e5 f2f4 e5f4 f1c4
Jerome Gambit|e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c4f7
Milner-Barry Gambit|e2e4 e7e6 d2d4 d7d5 e4e5 c7c5 c2c3 b8c6 g1f3 d8b6 f1d3
Staunton Gambit|d2d4 f7f5 e2e4
Tennison Gambit|g1f3 d7d5 e2e4
Urusov Gambit|e2e4 e7e5 f1c4 g8f6 d2d4 e5d4 g1f3
Boden-Kieseritzky Gambit|e2e4 e7e5 g1f3 g8f6 f1c4 f6e4 b1c3
Nakhmanson Gambit|e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d4 e5d4 e1g1 f6e4 b1c3
Geller Gambit|d2d4 d7d5 c2c4 c7c6 g1f3 g8f6 b1c3 d5c4 e2e4
Alapin-Diemer Gambit|e2e4 e7e6 d2d4 d7d5 c1e3
Stafford Gambit|e2e4 e7e5 g1f3 g8f6 f3e5 b8c6
Marshall Attack|e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1 b7b5 a4b3 e8g8 c2c3 d7d5
Icelandic Gambit|e2e4 d7d5 e4d5 g8f6 c2c4 e7e6
Portuguese Gambit|e2e4 d7d5 e4d5 g8f6 d2d4 c8g4
Blackburne Shilling Gambit|e2e4 e7e5 g1f3 b8c6 f1c4 c6d4
Falkbeer Countergambit|e2e4 e7e5 f2f4 d7d5
Rousseau Gambit|e2e4 e7e5 g1f3 b8c6 f1c4 f7f5
Schliemann Gambit|e2e4 e7e5 g1f3 b8c6 f1b5 f7f5
Blumenfeld Gambit|d2d4 g8f6 c2c4 e7e6 g1f3 c7c5 d4d5 b7b5
Fajarowicz Gambit|d2d4 g8f6 c2c4 e7e5 d4e5 f6e4
Traxler Counterattack|e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5 f8c5
Hennig-Schara Gambit|d2d4 d7d5 c2c4 e7e6 b1c3 c7c5 c4d5 c5d4
Scandinavian Defense|e2e4 d7d5
Pirc Defense|e2e4 d7d6
Modern Defense|e2e4 g7g6
Alekhine's Defense|e2e4 g8f6
Nimzowitsch Defense|e2e4 b8c6
Owen's Defense|e2e4 b7b6
St. George Defense|e2e4 a7a6
King's Gambit|e2e4 e7e5 f2f4
Vienna Game|e2e4 e7e5 b1c3
Vienna Gambit|e2e4 e7e5 b1c3 g8f6 f2f4
Bishop's Opening|e2e4 e7e5 f1c4
Center Game|e2e4 e7e5 d2d4
Danish Gambit|e2e4 e7e5 d2d4 e5d4 c2c3
Wayward Queen Attack|e2e4 e7e5 d1h5
King's Knight Opening|e2e4 e7e5 g1f3
Petrov's Defense|e2e4 e7e5 g1f3 g8f6
Philidor Defense|e2e4 e7e5 g1f3 d7d6
Damiano Defense|e2e4 e7e5 g1f3 f7f6
Latvian Gambit|e2e4 e7e5 g1f3 f7f5
Elephant Gambit|e2e4 e7e5 g1f3 d7d5
Scotch Game|e2e4 e7e5 g1f3 b8c6 d2d4
Scotch Gambit|e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 f1c4
Ponziani Opening|e2e4 e7e5 g1f3 b8c6 c2c3
Three Knights Game|e2e4 e7e5 g1f3 b8c6 b1c3
Four Knights Game|e2e4 e7e5 g1f3 b8c6 b1c3 g8f6
Italian Game|e2e4 e7e5 g1f3 b8c6 f1c4
Giuoco Piano|e2e4 e7e5 g1f3 b8c6 f1c4 f8c5
Evans Gambit|e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 b2b4
Two Knights Defense|e2e4 e7e5 g1f3 b8c6 f1c4 g8f6
Fried Liver Attack|e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5 d7d5 e4d5 f6d5 g5f7
Ruy Lopez|e2e4 e7e5 g1f3 b8c6 f1b5
Ruy Lopez Berlin|e2e4 e7e5 g1f3 b8c6 f1b5 g8f6
Ruy Lopez Exchange|e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5c6
Closed Queen's Pawn|d2d4 d7d5
Queen's Gambit|d2d4 d7d5 c2c4
Queen's Gambit Accepted|d2d4 d7d5 c2c4 d5c4
Queen's Gambit Declined|d2d4 d7d5 c2c4 e7e6
Slav Defense|d2d4 d7d5 c2c4 c7c6
Semi-Slav Defense|d2d4 d7d5 c2c4 c7c6 g1f3 g8f6 b1c3 e7e6
Albin Countergambit|d2d4 d7d5 c2c4 e7e5
Chigorin Defense|d2d4 d7d5 c2c4 b8c6
London System|d2d4 d7d5 c1f4
London System|d2d4 g8f6 c1f4
London System|d2d4 d7d5 g1f3 g8f6 c1f4
London System|d2d4 g8f6 g1f3 e7e6 c1f4
London System|d2d4 g8f6 g1f3 g7g6 c1f4
Colle System|d2d4 d7d5 g1f3 g8f6 e2e3
Blackmar-Diemer Gambit|d2d4 d7d5 e2e4
Veresov Attack|d2d4 d7d5 b1c3 g8f6 c1g5
Jobava London|d2d4 d7d5 b1c3 g8f6 c1f4
Indian Defense|d2d4 g8f6
Trompowsky Attack|d2d4 g8f6 c1g5
King's Indian Defense|d2d4 g8f6 c2c4 g7g6
Grunfeld Defense|d2d4 g8f6 c2c4 g7g6 b1c3 d7d5
Nimzo-Indian Defense|d2d4 g8f6 c2c4 e7e6 b1c3 f8b4
Queen's Indian Defense|d2d4 g8f6 c2c4 e7e6 g1f3 b7b6
Bogo-Indian Defense|d2d4 g8f6 c2c4 e7e6 g1f3 f8b4
Catalan Opening|d2d4 g8f6 c2c4 e7e6 g2g3
Benoni Defense|d2d4 g8f6 c2c4 c7c5
Benko Gambit|d2d4 g8f6 c2c4 c7c5 d4d5 b7b5
Budapest Gambit|d2d4 g8f6 c2c4 e7e5
Old Benoni|d2d4 c7c5
Dutch Defense|d2d4 f7f5
Englund Gambit|d2d4 e7e5
Symmetrical English|c2c4 c7c5
King's English|c2c4 e7e5
From's Gambit|f2f4 e7e5
King's Indian Attack|g1f3 d7d5 g2g3
    )", "`n", " `t`r") {
        p := StrSplit(line, "|"), b := StartBoard(), n := 0, lines.Push({name: p[1], moves: StrSplit(p[2], " ")})
        for m in StrSplit(p[2], " ")
            b := ApplyMove(b, m), n++, spots[Together(b, "") Mod(n, 2)] := 1
        book[Together(b, "") Mod(n, 2)] := p[1]
    }
    return way = 2 ? lines : way ? spots : book
}

; ---- the opening it plays
; White openings end with a move of white, black ones with a move of black.
OpeningNames(my) {
    out := [], had := Map()
    for x in OpeningBook(2)
        if (Mod(x.moves.Length, 2) = (my = "w") && !had.Has(x.name))
            had[x.name] := 1, out.Push(x.name)
    return StrSplit(Sort(Together(out, "`n")), "`n")
}
; The next move of the opening you picked, "" when there is none (any more).
OpeningNext() {
    want := Gm.my = "w" ? OpenW : OpenB, n := Gm.moves.Length
    if (want = "" || Gm.fen != "" || Gm.first != "w" || n > 24 || Gm.board.Length != 64)
        return ""
    here := Together(Gm.board, "")
    if (want = "Random") {
        if (Gm.openAs = "") {
            if (Turn() != Gm.my)
                return ""
            can := [], had := Map()
            for x in OpeningBook(2)
                if (Mod(x.moves.Length, 2) = (Gm.my = "w") && !had.Has(x.name) && Step_(x.moves) != "")
                    had[x.name] := 1, can.Push(x.name)
            Gm.openAs := can.Length ? can[Random(1, can.Length)] : "none", Note("Opening this game: " Gm.openAs)
        }
        want := Gm.openAs
    }
    for x in OpeningBook(2)
        if (x.name = want && Mod(x.moves.Length, 2) = (Gm.my = "w") && (m := Step_(x.moves)) != "")
            return m
    return ""
    Step_(moves) {                                              ; what comes next in this one, if this is how it goes
        if (n >= moves.Length)
            return ""
        b := StartBoard()
        Loop n
            b := ApplyMove(b, moves[A_Index])
        return Together(b, "") == here ? moves[n + 1] : ""
    }
}
; Plays it, unless it lost here before or it would throw something away.
OpeningMove(ms, only, legal) {
    m := OpeningNext()
    if (m = "" || !HasValue(legal, m) || only != "" && !HasValue(StrSplit(only, " "), m))
        return ""
    if (Gm.my = "w" && OpenW ~= "^(Alien|Jerome) Gambit$")         ; giving a piece away is the whole idea
        return Eng.Best(ms, "", m)
    top := Eng.Rate(120), it := Eng.Rate(120, m)
    if (Min(top.val, 2000) - Min(it.val, 2000) > ((Gm.my = "w" ? OpenW : OpenB) = "Random" ? 150 : 280)) {      ; one you picked yourself may be a bit cheeky
        Note("Left the opening: " m " isn't good here")
        return ""
    }
    return Eng.Best(Max(150, ms - 240), "", m)
}
; A quick answer is enough: a well known opening spot, or they did what I was already thinking about.
QuickNow() {
    if (PlayMode = "Manual")
        return false
    if IsObject(Gm.ahead)
        return true
    n := Gm.moves.Length
    return Gm.fen = "" && Gm.first = "w" && n < 24 && OpeningBook(true).Has(Together(Gm.board, "") Mod(n, 2))
}

; The last known position in the first 12 moves gives the name, so another order of moves is fine too.
OpeningOf(g) {
    if (g.fen != "" || g.first != "w" || !(Together(g.start, "") == Together(StartBoard(), "")))
        return ""
    book := OpeningBook(), b := g.start, name := ""
    for i, m in g.moves {
        if (i > 24)
            break
        b := ApplyMove(b, m), k := Together(b, "") Mod(i, 2)
        if book.Has(k)
            name := book[k]
    }
    return name = "" ? "Something else" : name
}

OpeningAdd(g, res) {
    at := (g.my = "w" ? 0 : 3) + (res = "Wins" ? 1 : res = "Losses" ? 2 : 3), name := OpeningOf(g)
    if (name = "")
        return
    n := StrSplit(IniRead(GamesIni, "Openings", name, "0|0|0|0|0|0"), "|"), n[at] := Number(n[at]) + 1
    IniWrite Together(n, "|"), GamesIni, "Openings", name
}
; The first time: the finished games that are still kept count too.
OpeningFill() {
    if (IniRead(GamesIni, "Games", "Opened", "") != "")
        return
    IniWrite 1, GamesIni, "Games", "Opened"
    Loop 20 {
        g := LoadGame(GamesIni, "Game" A_Index, A_Index)
        if (IsObject(g) && g.res != "")
            OpeningAdd(g, g.res)
    }
}

; [{name, w, l, d, n}], the most played first. side: 1 = all, 2 = as white, 3 = as black
OpeningList(side) {
    out := []
    for line in StrSplit(IniRead(GamesIni, "Openings", , ""), "`n", "`r") {
        at := InStr(line, "=", , -1), n := StrSplit(SubStr(line, at + 1), "|")
        if (!at || n.Length != 6)
            continue
        x := {name: SubStr(line, 1, at - 1), w: 0, l: 0, d: 0}
        if (side != 3)
            x.w += n[1], x.l += n[2], x.d += n[3]
        if (side != 2)
            x.w += n[4], x.l += n[5], x.d += n[6]
        x.n := x.w + x.l + x.d, i := out.Length + 1
        while (i > 1 && (out[i - 1].n < x.n || out[i - 1].n = x.n && out[i - 1].w < x.w))
            i--
        if x.n
            out.InsertAt(i, x)
    }
    return out
}

OpeningsPage(side := 1, page := 1, *) {
    try OpeningFill()
    list := OpeningList(side), pages := Max(1, Ceil(list.Length / 9)), page := Max(1, Min(pages, page)), best := "", worst := ""
    W := PageStart("openings", 880, 720), T := Ui.T, PageHead(W, "Openings", "Which openings you win and lose with. Counts games that ended in checkmate or stalemate.")
    for x in list {
        if (x.w && (!IsObject(best) || x.w > best.w || x.w = best.w && x.l < best.l))
            best := x
        if (x.l && (!IsObject(worst) || x.l > worst.l || x.l = worst.l && x.w < worst.w))
            worst := x
    }
    for i, c in [["WINS THE MOST", best, "4DF0A0", "w", " won"], ["LOSES THE MOST", worst, "FF6B6B", "l", " lost"]] {
        x := 24 + (i - 1) * 420, o := c[2]
        W.AddText(Format("x{} y84 w412 h74 Background{}", x, T.card))
        W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y92 w380 h16 BackgroundTrans", x + 18), c[1])
        W.SetFont("s14 Bold c" (IsObject(o) ? c[3] : T.dim)), W.AddText(Format("x{} y108 w380 h26 BackgroundTrans", x + 18), IsObject(o) ? o.name : "Nothing yet")
        W.SetFont("s9 Norm c" T.dim), W.AddText(Format("x{} y134 w380 h18 BackgroundTrans", x + 18), IsObject(o) ? o.%c[4]% c[5] " out of " o.n : "")
    }
    Chips(W, 24, 170, 832, 34, ["All games", "As white", "As black"], side, (i) => SetTimer(OpeningsPage.Bind(i, 1), -10))
    if !list.Length
        W.SetFont("s12 Norm c" T.txt, "Segoe UI"), W.AddText("x24 y230 w832 h60", "Nothing here yet. Finish a game from the first move and it shows up.")
    Loop Min(9, list.Length - (page - 1) * 9) {
        o := list[(page - 1) * 9 + A_Index], y := 216 + (A_Index - 1) * 48
        W.AddText(Format("x24 y{} w832 h42 Background{}", y, T.card))
        W.SetFont("s11 Bold c" T.txt, "Segoe UI"), W.AddText(Format("x42 y{} w280 h24 BackgroundTrans", y + 10), o.name)
        W.SetFont("s10 Norm c" T.dim), W.AddText(Format("x326 y{} w230 h22 BackgroundTrans", y + 11), o.w " won, " o.l " lost" (o.d ? ", " o.d " drew" : ""))
        W.AddProgress(Format("x566 y{} w210 h10 Range0-1000 c{} Background{}", y + 16, T.acc, T.line), Round(1000 * o.w / o.n))
        W.SetFont("s11 Bold c" T.txt), W.AddText(Format("x784 y{} w60 h24 Right BackgroundTrans", y + 10), Round(100 * o.w / o.n) "%")
    }
    if (pages > 1) {
        W.SetFont("s10 Bold c" T.txt, "Segoe UI")
        UiBtn(W, 584, 664, 80, 38, Chr(0x25C0), (*) => OpeningsPage(side, page - 1), T.btn, T.btnH), UiBtn(W, 776, 664, 80, 38, Chr(0x25B6), (*) => OpeningsPage(side, page + 1), T.btn, T.btnH)
        W.AddText("x670 y664 w100 h38 Center +0x200", page " / " pages)
    }
    PageShow(W)
}

; ---------------------------------------------------------------- best moments
; The 20 coolest wins, each with its best move. They have a file of their own, so they stay when the game itself makes room for a new one.
MomOf(g) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9, "k", 0), mates := Map("p", 80, "n", 60, "b", 40, "r", 22, "q", 15, "k", 90)
    n := g.moves.Length
    if (g.res != "Wins" || n < 3 || (Mod(n, 2) = 1) != (g.first = g.my))
        return ""
    all := [], b := g.start, j := g.vals.Length ? Judge(g) : "", side := g.first, mine := 0, low := 25, lowAt := 0, gave := 0, gaveAt := 0, gaveWhat := "", army := 0, armyAt := 0, armyWhat := ""
    for i, m in g.moves {
        me := side = g.my, side := side = "w" ? "b" : "w", t := SubStr(m, 3, 2), p := StrLower(b[Sq(SubStr(m, 1, 2)) + 1]), new := StrLower(SubStr(m, 5)), got := StrLower(b[Sq(t) + 1]), after := ApplyMove(b, m)
        if me {
            mine++
            if IsObject(j) {
                if (Chance(g.vals[i]) < low)
                    low := Chance(g.vals[i]), lowAt := i
                if (i + 2 <= n && j.lost[i] <= 5 && Chance(g.vals[i + 2]) >= 60) {       ; they took something big, and it was a good move all the same
                    o := g.moves[i + 1], took := StrLower(after[Sq(SubStr(o, 3, 2)) + 1])
                    if (took != "." && worth[took] >= 3) {
                        net := worth[took] - (got = "." ? 0 : worth[got])
                        if (SubStr(g.moves[i + 2], 3, 2) = SubStr(o, 3, 2))
                            net -= worth[StrLower(after[Sq(SubStr(o, 1, 2)) + 1])]
                        if (net >= 2 && net > gave)
                            gave := net, gaveAt := i, gaveWhat := PieceOne(took)
                    }
                }
            }
            if (new != "") {
                have := 0
                for q in after
                    have += StrLower(q) = new && IsUpper(q) = (g.my = "w")
                if (have >= (new = "q" ? 3 : 4) && have > army)
                    army := have, armyAt := i, armyWhat := PieceName(new)
            }
            if (i = n) {
                castled := p = "k" && Abs(Ord(m) - Ord(t)) = 2
                all.Push(castled ? [110, n, "Checkmate by castling"] : new != "" ? [new = "q" ? 45 : 75, n, "Checkmate with a new " PieceOne(new)] : [mates[p], n, "Checkmate with the " PieceOne(p)])
            }
        }
        b := after
    }
    if (g.fen = "" && mine <= 10)
        all.Push([40 + (10 - mine) * 8, n, "Won in " mine " moves"])
    if gave
        all.Push([40 + gave * 6, gaveAt, "Gave the " gaveWhat " away and won"])
    if lowAt
        all.Push([30 + (25 - low) * 2, lowAt, "Came back from " Max(1, Round(low)) "%"])
    if army
        all.Push([30 + army * 8, armyAt, army " " armyWhat " at once"])
    top := all[1], sum := 0
    for x in all
        sum += x[1] / 4, top := x[1] > top[1] ? x : top
    return {score: Round(top[1] * 0.75 + sum), at: top[2], what: top[3]}
}
PieceOne(p) => Map("p", "pawn", "n", "knight", "b", "bishop", "r", "rook", "q", "queen", "k", "king")[p]

; Keeps a win if it's cool enough. The same game again (now that it's been looked at) takes its old place.
MomKeep(g) {
    if (g.at = "" || !IsObject(x := MomOf(g)))
        return false
    place := 0, free := 0, worst := 0, least := 9999
    Loop 20 {
        s := "M" A_Index, at := IniRead(MomIni, s, "At", ""), score := Number(IniRead(MomIni, s, "Score", 0))
        if (at = g.at)
            place := A_Index
        else if (at = "")
            free := free ? free : A_Index
        else if (score < least)
            least := score, worst := A_Index
    }
    if !place {
        if (x.score < 40 || !free && x.score <= least)
            return false
        place := free ? free : worst
    }
    s := "M" place, GamePut(g, MomIni, s)
    IniWrite(x.score, MomIni, s, "Score"), IniWrite(x.at, MomIni, s, "Move"), IniWrite(x.what, MomIni, s, "What")
    return true
}

; Best first. The first time, the games that are still there are looked through.
MomList() {
    if (IniRead(MomIni, "Moments", "Filled", "") = "") {
        IniWrite 1, MomIni, "Moments", "Filled"
        Loop 20 {
            g := LoadGame(GamesIni, "Game" A_Index, A_Index)
            if IsObject(g)
                MomKeep(g)
        }
    }
    list := []
    Loop 20 {
        s := "M" A_Index, g := LoadGame(MomIni, s, 0)
        if !IsObject(g)
            continue
        g.moment := s, g.what := IniRead(MomIni, s, "What", ""), g.key := Max(1, Min(g.moves.Length, Number(IniRead(MomIni, s, "Move", 1)))), g.score := Number(IniRead(MomIni, s, "Score", 0)), k := 1
        while (k <= list.Length && list[k].score >= g.score)
            k++
        list.InsertAt(k, g)
    }
    return list
}

MomPage(page := 1, *) {
    if !IsObject(Ui)
        return
    list := MomList(), pages := Max(1, Ceil(list.Length / 6)), page := Max(1, Min(pages, page))
    W := PageStart("moments", 880, 720), T := Ui.T, PageHead(W, "Best moments", "Your coolest wins. It keeps the top 20 by itself. Click one to watch it.")
    if !list.Length
        W.SetFont("s12 Norm c" T.txt), W.AddText("x24 y120 w832 h60", "Nothing here yet. Win a game with something cool, like a pawn checkmate, a sacrifice or a big comeback.")
    Loop Min(6, list.Length - (page - 1) * 6) {
        g := list[(page - 1) * 6 + A_Index], x := 24 + Mod(A_Index - 1, 3) * 280, y := 84 + (A_Index - 1) // 3 * 286, b := g.start, go := MomWatch.Bind(g)
        Loop g.key
            b := ApplyMove(b, g.moves[A_Index])
        m := g.moves[g.key], hi := Map(Sq(SubStr(m, 1, 2)), 0x90F5F682, Sq(SubStr(m, 3, 2)), 0x90F5F682)
        W.AddText(Format("x{} y{} w272 h278 Background{}", x, y, T.card))
        c := W.AddPicture(Format("x{} y{} w200 h200", x + 36, y + 14)), BoardPic(c, b, g.flip, 25, T, {hi: hi}), c.OnEvent("Click", go)
        W.SetFont("s11 Bold c" T.txt, "Segoe UI"), c := W.AddText(Format("x{} y{} w256 h24 Center BackgroundTrans", x + 8, y + 222), g.what), c.OnEvent("Click", go)
        W.SetFont("s9 Norm c" T.dim), c := W.AddText(Format("x{} y{} w256 h20 Center BackgroundTrans", x + 8, y + 247), g.style "  " Chr(0xB7) "  " (g.moves.Length + 1) // 2 " moves  " Chr(0xB7) "  " FormatTime(g.at, "d MMM")), c.OnEvent("Click", go)
    }
    W.SetFont("s10 Bold c" T.txt, "Segoe UI"), UiBtn(W, 24, 664, 272, 38, "ALL GAMES", NavGo.Bind("games"), T.btn, T.btnH)
    if (pages > 1) {
        UiBtn(W, 584, 664, 80, 38, Chr(0x25C0), (*) => MomPage(page - 1), T.btn, T.btnH), UiBtn(W, 776, 664, 80, 38, Chr(0x25B6), (*) => MomPage(page + 1), T.btn, T.btnH)
        W.AddText("x670 y664 w100 h38 Center +0x200", page " / " pages)
    }
    PageShow(W)
}

; Opens the game and plays the moment by itself, from a few moves before it. Clicking anything in the replay takes over.
MomWatch(g, *) {
    global LastG := g
    SetTimer Open_, -30                                         ; not from inside a click on a page that goes away
    Open_() {
        if (LastG != g)
            return
        LastOpen()
        W := GameWin, k := Max(0, g.key - 5), ends := Min(g.moves.Length, g.key + 4), ReplayTo(k)
        SetTimer Step_, 900
        Step_() {
            if (!GameOpen() || GameWin != W || LastG != g || W.at != k)
                return SetTimer(Step_, 0)
            if (k >= ends) {
                SetTimer Step_, 0
                return
            }
            k++, ReplayTo(k)
            if (k = g.key)
                W.say.Value := Chr(0x2605) " " g.what "   " UiMoveText(g.moves[k])
        }
    }
}

; ---------------------------------------------------------------- the last 20 games
; Each has a place of its own in "Chess Games.ini"; the newest takes the place of the oldest.
SaveGame(g) {
    if g.HasProp("guest")                                      ; a friend's game
        return
    if g.HasProp("moment")
        return GamePut(g, MomIni, g.moment)
    if !g.slot
        g.slot := Mod(Number(IniRead(GamesIni, "Games", "Last", 0)), 20) + 1, IniWrite(g.slot, GamesIni, "Games", "Last")
    GamePut(g, GamesIni, "Game" g.slot)
    try MomKeep(g)
    catch as e
        Note("Best moments: " e.Message " line " e.Line)
}
GamePut(g, file, s) {
    for k, v in Map("Start", Together(g.start, ""), "First", g.first, "My", g.my, "Flip", g.flip, "Fen", g.fen, "Moves", Together(g.moves), "Result", g.res, "Style", g.style, "Vals", Together(g.vals), "Best", Together(g.best), "At", g.at)
        IniWrite v, file, s, k
}

LoadGame(file, s, slot) {
    Get(k) => IniRead(file, s, k, "")
    if (StrLen(Get("Start")) != 64 || Get("Moves") = "")
        return ""
    g := {start: StrSplit(Get("Start")), first: Get("First"), my: Get("My"), flip: Get("Flip") = "1", fen: Get("Fen"), moves: StrSplit(Get("Moves"), " "), res: Get("Result"), style: Get("Style"), vals: [], best: [], busy: false, slot: slot, at: Get("At")}
    if (Get("Vals") != "" && Get("Best") != "") {
        for v in StrSplit(Get("Vals"), " ")
            g.vals.Push(Number(v))
        g.best := StrSplit(Get("Best"), " ")
    }
    if (g.vals.Length != g.moves.Length + 1 || g.best.Length != g.vals.Length)
        g.vals := [], g.best := []
    return g
}

LoadLast() {
    global LastG
    if IsObject(LastG)
        return
    n := Number(IniRead(GamesIni, "Games", "Last", 0))
    LastG := n ? LoadGame(GamesIni, "Game" n, n) : LoadGame(Ini, "LastGame", 0)       ; the second one is from before 3.4
    if (IsObject(LastG) && !LastG.slot)
        SaveGame(LastG)
}

; The kept games, newest first: [place, what to call it].
GameList() {
    out := [], n := Number(IniRead(GamesIni, "Games", "Last", 0))
    if n
        Loop 20 {
            i := Mod(n - A_Index + 20, 20) + 1, s := "Game" i, mv := IniRead(GamesIni, s, "Moves", "")
            if (mv = "")
                continue
            res := IniRead(GamesIni, s, "Result", ""), at := IniRead(GamesIni, s, "At", "")
            out.Push([i, (res = "Wins" ? "Won" : res = "Losses" ? "Lost" : res = "Draws" ? "Draw" : "Stopped") "  " Chr(0xB7) "  " IniRead(GamesIni, s, "Style", "") "  " Chr(0xB7) "  " (StrSplit(mv, " ").Length + 1) // 2 " moves" (at != "" ? "  " Chr(0xB7) "  " FormatTime(at, "d MMM HH:mm") : "")])
        }
    return out
}

GamePick(slot) {
    global LastG
    if (IsObject(LastG) && LastG.slot = slot)
        return
    g := LoadGame(GamesIni, "Game" slot, slot)
    if IsObject(g)
        LastG := g, SetTimer(LastOpen, -30)
}

; ---------------------------------------------------------------- a game as a GIF
; Windows packs each picture; this only puts them behind each other. Every picture holds just the part that changed.
GifSave(*) {
    static busy := false
    if (busy || !IsObject(LastG) || !GameOpen())
        return
    g := LastG, S := 48, B := 8 * S, H := B + 34, T := GameWin.T, n := g.moves.Length, k := 0, board := g.start, was := [], out := Buffer(65536), at := 0, pal := Buffer(1032, 0)
    each := Max(25, Min(80, 6000 // (n + 1))), side := g.first
    dir := A_ScriptDir "\Chess GIFs", res := g.res = "Wins" ? "won" : g.res = "Losses" ? "lost" : g.res = "Draws" ? "draw" : "stopped"
    file := dir "\" FormatTime(g.at != "" ? g.at : A_Now, "yyyy-MM-dd HH-mm") " " g.style " " res ".gif"
    busy := true
    SetTimer Step_, 10
    Put(size) {
        if (at + size > out.Size)
            out.Size := Max(out.Size * 2, at + size)
        at += size
        return out.Ptr + at - size
    }
    Step_() {
        Critical
        try {
            hi := Map()
            if k
                m := g.moves[k], board := ApplyMove(board, m), hi[Sq(SubStr(m, 1, 2))] := 0x90F5F682, hi[Sq(SubStr(m, 3, 2))] := 0x90F5F682
            now := [], x1 := 8, y1 := 8, x2 := -1, y2 := -1
            Loop 64 {
                i := A_Index - 1, now.Push(board[A_Index] hi.Has(i)), x := g.flip ? 7 - Mod(i, 8) : Mod(i, 8), y := g.flip ? i // 8 : 7 - i // 8
                if (!k || !(now[A_Index] == was[A_Index]))
                    x1 := Min(x1, x), y1 := Min(y1, y), x2 := Max(x2, x), y2 := Max(y2, y)
            }
            was := now, bg := GBegin(B, H), gr := bg[2]
            BoardDraw(gr, board, g.flip, S, T, {hi: hi})
            if !k {
                GFill(gr, 0xFF15171C, 0, B, B, 34)
                GText(gr, g.style "  " Chr(0xB7) "  " (res = "won" ? "won in " (n + 1) // 2 " moves" : res) "  " Chr(0xB7) "  playing " (g.my = "w" ? "white" : "black"), 0, B, B, 34, 0xFFE8EAF0, 14)
                all := Map()                                    ; the colours: every piece, on plain and on marked squares
                Loop 64
                    if (Mod(A_Index, 3) = 0)
                        all[A_Index - 1] := 0x90F5F682
                pg := GBegin(B, H), BoardDraw(pg[2], StrSplit("RNBQKBNRPPPPPPPPKQRBNPKQPPPPPPPP" "kqrbnpkqppppppppPPPPppppkqrbnprn"), false, S, T, {hi: all})
                GFill(pg[2], 0xFF15171C, 0, B, B, 34), GText(pg[2], "Rook army won in 45 moves playing", 0, B, B, 34, 0xFFE8EAF0, 14)
                NumPut("uint", 0, "uint", 256, pal)
                bad := DllCall("gdiplus\GdipInitializePalette", "ptr", pal, "int", 1, "int", 256, "int", 0, "ptr", pg[1])
                DllCall("gdiplus\GdipDeleteGraphics", "ptr", pg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", pg[1])
                if bad
                    throw Error("Windows can't make the colours (" bad ")")
            }
            w_ := k ? (x2 - x1 + 1) * S : B, h_ := k ? (y2 - y1 + 1) * S : H, x_ := k ? x1 * S : 0, y_ := k ? y1 * S : 0
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr)
            DllCall("gdiplus\GdipCloneBitmapAreaI", "int", x_, "int", y_, "int", w_, "int", h_, "int", 0x26200A, "ptr", bg[1], "ptr*", &part := 0)
            DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
            bad := DllCall("gdiplus\GdipBitmapConvertFormat", "ptr", part, "int", 0x30803, "int", 1, "int", 0, "ptr", pal, "float", 0)
            id := Buffer(16), DllCall("ole32\CLSIDFromString", "wstr", "{557CF402-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
            DllCall("ole32\CreateStreamOnHGlobal", "ptr", 0, "int", 1, "ptr*", &st := 0)
            bad := bad || DllCall("gdiplus\GdipSaveImageToStream", "ptr", part, "ptr", st, "ptr", id, "ptr", 0)
            DllCall("gdiplus\GdipDisposeImage", "ptr", part)
            if bad {
                ObjRelease(st)
                throw Error("Windows can't make this picture (" bad ")")
            }
            DllCall("ole32\GetHGlobalFromStream", "ptr", st, "ptr*", &hg := 0), p := DllCall("GlobalLock", "ptr", hg, "ptr")
            flags := NumGet(p, 10, "uchar"), many := 2 << (flags & 7), i := 13 + 3 * many
            while (NumGet(p, i, "uchar") = 0x21) {              ; notes: skipped
                i += 2
                while (q := NumGet(p, i, "uchar"))
                    i += q + 1
                i++
            }
            laced := NumGet(p, i + 9, "uchar") & 0x40, i += 10, from := i++
            while (q := NumGet(p, i, "uchar"))
                i += q + 1
            i++
            if !k {
                q := Put(6), StrPut("GIF89a", q, 6, "CP0"), q := Put(7), NumPut("ushort", B, "ushort", H, "uchar", 0x70, "uchar", 0, "uchar", 0, q)
                q := Put(19), NumPut("uchar", 0x21, "uchar", 0xFF, "uchar", 11, q), StrPut("NETSCAPE2.0", q + 3, 11, "CP0"), NumPut("uchar", 3, "uchar", 1, "ushort", 0, "uchar", 0, q, 14)
            }
            wait := !k ? 100 : k = n ? 350 : each
            q := Put(18), NumPut("uchar", 0x21, "uchar", 0xF9, "uchar", 4, "uchar", 4, "ushort", wait, "uchar", 0, "uchar", 0, q)
            NumPut("uchar", 0x2C, "ushort", x_, "ushort", y_, "ushort", w_, "ushort", h_, "uchar", 0x80 | laced | flags & 7, q, 8)
            DllCall("RtlMoveMemory", "ptr", Put(3 * many), "ptr", p + 13, "uptr", 3 * many)
            DllCall("RtlMoveMemory", "ptr", Put(i - from), "ptr", p + from, "uptr", i - from)
            DllCall("GlobalUnlock", "ptr", hg), ObjRelease(st)
            if (Mod(k, 5) = 0)
                Tell("Making the GIF... " Round(100 * k / Max(1, n)) "%")
            if (++k <= n)
                return
            NumPut("uchar", 0x3B, Put(1))
            DirCreate dir
            f := FileOpen(file, "w"), f.RawWrite(out, at), f.Close()
            SetTimer Step_, 0
            busy := false, ClipFile(file), Tell("GIF saved and copied. Press Ctrl+V in Discord to send it."), GifShow(file)
        } catch as e {
            SetTimer Step_, 0
            busy := false, Note("GIF: " e.Message " line " e.Line), Tell("Couldn't make the GIF: " e.Message)
        }
    }
    Tell(msg) {
        if GameOpen()
            GameWin.say.Value := msg
    }
}

GifShow(file) => Run('explorer.exe /select,"' file '"')

; Puts a file on the clipboard, the way Ctrl+C in a folder does.
ClipFile(file) {
    size := 20 + (StrLen(file) + 2) * 2, h := DllCall("GlobalAlloc", "uint", 0x42, "uptr", size, "ptr"), p := DllCall("GlobalLock", "ptr", h, "ptr")
    NumPut("uint", 20, p), NumPut("uint", 1, p, 16), StrPut(file, p + 20, "UTF-16"), DllCall("GlobalUnlock", "ptr", h)
    Loop 10 {
        if DllCall("OpenClipboard", "ptr", A_ScriptHwnd) {
            DllCall("EmptyClipboard"), ok := DllCall("SetClipboardData", "uint", 15, "ptr", h, "ptr"), DllCall("CloseClipboard")
            return ok
        }
        Sleep 30
    }
    DllCall("GlobalFree", "ptr", h)
    return false
}

; ---------------------------------------------------------------- Copycat and Humiliation
; Copycat: their last move, mirrored, for as long as it's possible and doesn't lose anything big.
Mirrored(m) => SubStr(m, 1, 1) (9 - SubStr(m, 2, 1)) SubStr(m, 3, 1) (9 - SubStr(m, 4, 1)) SubStr(m, 5)

CopyMove(lines, foe) {
    top := lines[1]
    if (!Gm.moves.Length || top.val > 90000)
        return top
    want := Mirrored(Gm.moves[Gm.moves.Length]), seen := Been(&idle)
    for x in lines
        if (x.m = want) {
            k := Letters(ApplyMove(Gm.board, x.m)) foe
            if ((!seen.Has(k) || seen[k] < 2) && (top.val >= 300 ? x.val >= 200 && top.val - x.val <= 300 : top.val - x.val <= 130 && x.val >= -130))
                return x
        }
    return top
}

; Humiliation: win first, then take every single piece, and only then checkmate.
StripMove(lines, mine, foe) {
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9, "k", 0)
    top := lines[1], pick := top, left := 0, most := -99999
    for q in Gm.board
        left += q != "." && q != "k" && !!IsUpper(q) = (foe = "w")
    seen := Been(&idle)
    if (!left || top.val < 300 || idle >= 30 || Gm.moves.Length > 280)
        return top
    for x in lines {
        if (x.val < 250 || x.mate && x.score = 1)
            continue
        got := Gm.board[Sq(SubStr(x.m, 3, 2)) + 1], after := ApplyMove(Gm.board, x.m), k := Letters(after) foe, times := seen.Has(k) ? seen[k] : 0
        if (times >= 2)
            continue
        like := (got != "." ? 220 + worth[StrLower(got)] * 20 : Takes(x.m) ? 240 : 0) + (SubStr(x.m, 5) = "q" ? 90 : 0) - times * 90 - (Min(top.val, 1500) - Min(x.val, 1500)) / 12 + Swept(x.pv) * 45
        for i, q in after {
            if (q = "." || q = "k")
                continue
            hit := Cheapest(after, i - 1, !!IsUpper(q) = (mine = "w") ? foe : mine), kept := Cheapest(after, i - 1, !!IsUpper(q) = (mine = "w") ? mine : foe)
            if (!!IsUpper(q) = (mine = "w"))
                like -= hit ? 28 * (kept ? (hit = 100 ? 0 : Max(0, worth[StrLower(q)] - hit)) : worth[StrLower(q)]) : 0
            else if hit
                like += kept ? 10 : 34
        }
        if (like > most)
            most := like, pick := x
    }
    return pick
}

; How many pieces I take if the game goes the way the engine expects.
Swept(pv) {
    b := Gm.board, n := 0
    Loop Min(9, pv.Length) {
        n += Mod(A_Index, 2) && b[Sq(SubStr(pv[A_Index], 3, 2)) + 1] != "."
        b := ApplyMove(b, pv[A_Index])
    }
    return n
}

; ---------------------------------------------------------------- levels, records, the days, challenges
ProfileStart() {
    if (IniRead(Ini, "Profile", "XP", "") != "")
        return
    got := 0
    for a in AwardList()
        got += IniRead(Ini, "Awards", a[1], "") != ""
    IniWrite(Format("{:08X}", Random(0, 0xFFFFFFFF)), Ini, "Profile", "Id")
    n := Number(IniRead(GamesIni, "Games", "Last", 0))          ; what is still known about the games so far
    if n
        Loop 20 {
            g := LoadGame(GamesIni, "Game" Mod(n - A_Index + 20, 20) + 1, 0)
            if (!IsObject(g) || g.res = "")
                continue
            RecordCheck(g, GameFacts(g))
            if (StrLen(g.at) >= 8)
                DayAdd(SubStr(g.at, 1, 8), g.res)
        }
    IniWrite(Number(IniRead(Ini, "Stats", "Wins", 0)) * 100 + Number(IniRead(Ini, "Stats", "Draws", 0)) * 40 + Number(IniRead(Ini, "Stats", "Losses", 0)) * 20 + got * 50, Ini, "Profile", "XP")
}

XpNow() => Number(IniRead(Ini, "Profile", "XP", 0))
XpFor(lvl) => 75 * lvl * (lvl - 1)                               ; all the XP it takes to be this level
LevelOf(xp) => Max(1, Floor((1 + Sqrt(1 + xp * 4 / 75)) / 2 + 0.0000001))

TitleOf(lvl) {
    static names := [[1, "Pawn"], [3, "Pawn Pusher"], [5, "Knight Rider"], [8, "Bishop Basher"], [12, "Rook Enjoyer"], [16, "Queen Collector"], [20, "King Hunter"], [26, "Bot Bully"], [33, "Bot Slayer"], [40, "Checkmate Machine"], [50, "Grandmaster"], [75, "Final Boss"]]
    out := ""
    for n in names
        out := lvl >= n[1] ? n[2] : out
    return out
}

DayAdd(day, res) {
    d := StrSplit(IniRead(Ini, "Days", day, "0|0|0"), "|"), i := res = "Wins" ? 1 : res = "Losses" ? 2 : 3
    if (d.Length != 3)
        d := [0, 0, 0]
    d[i] := Number(d[i]) + 1, IniWrite(d[1] "|" d[2] "|" d[3], Ini, "Days", day)
}

PieceName(p, n := 2) => Map("p", "pawn", "n", "knight", "b", "bishop", "r", "rook", "q", "queen")[p] (n = 1 ? "" : "s")
Best_(key) => Number(IniRead(Ini, "Records", key, 0))

; The records this game broke, as lines for the popup.
RecordCheck(g, f) {
    out := []
    if (g.res = "Wins" && g.fen = "" && f.moves && (!Best_("Fast") || f.moves < Best_("Fast"))) {
        if Best_("Fast")
            out.Push(["rec", "New record: won in " f.moves " moves", "It was " Best_("Fast") "."])
        IniWrite(f.moves, Ini, "Records", "Fast")
    }
    for p, n in f.most
        if (n > (p = "q" ? 1 : 2) && n > Best_(p)) {
            out.Push(["rec", "New record: " n " " PieceName(p) " at once", Best_(p) ? "It was " Best_(p) "." : "Your first one."])
            IniWrite(n, Ini, "Records", p)
        }
    return out
}

; Three a day, the same ones for everybody: [what, how it reads, how many times, XP].
ChallengeAll() {
    static list := [["win3", "Win 3 games", 3, 150], ["fast", "Win in 25 moves or less", 1, 120], ["rooks", "Have 4 rooks at once", 1, 150], ["army", "Win with an army", 1, 120], ["take", "Take 12 pieces in one game", 1, 100]
        , ["rookmate", "Checkmate with a rook", 1, 130], ["promo", "Promote 3 pawns in one game", 1, 120], ["black", "Win as black", 1, 100], ["queen", "Win without losing your queen", 1, 100], ["pawns", "Win losing 3 pawns or less", 1, 120]
        , ["troll", "Win with a Troll style", 1, 120], ["mean", "Win with an Aggressive style", 1, 100], ["white", "Win as white", 1, 100], ["bare", "Take every piece, then win", 1, 180], ["play5", "Play 5 games", 5, 120], ["run2", "Win 2 in a row", 1, 100]]
    return list
}

ChallengeList(day := "") {
    day := day = "" ? FormatTime(, "yyyyMMdd") : day, all := ChallengeAll(), n := DateDiff(day, "20260101", "Days"), out := [], same := IniRead(Ini, "Challenges", "Day", "") = day
    Loop 3 {
        c := all[Mod(Mod(n * 7 + (A_Index - 1) * 5, all.Length) + all.Length, all.Length) + 1]
        out.Push({id: c[1], txt: c[2], need: c[3], xp: c[4], n: same ? Min(c[3], Number(IniRead(Ini, "Challenges", "N" A_Index, 0))) : 0})
    }
    return out
}

ChallengeHit(id, g, f, how, run) {
    won := g.res = "Wins"
    switch id {
        case "win3": return won
        case "fast": return won && g.fen = "" && f.moves <= 25
        case "rooks": return f.most["r"] >= 4
        case "army": return won && StyleNow(how) = "Armies"
        case "take": return f.took >= 12
        case "rookmate": return won && f.last = "r"
        case "promo": return f.r + f.n + f.b + f.q >= 3
        case "black": return won && g.my = "b"
        case "white": return won && g.my = "w"
        case "queen": return won && !f.queen
        case "pawns": return won && g.fen = "" && f.pawns <= 3
        case "troll": return won && StyleNow(how) = "Troll"
        case "mean": return won && StyleNow(how) = "Aggressive"
        case "bare": return won && f.bare
        case "play5": return true
        case "run2": return won && run >= 2
    }
    return false
}

; After every finished game: XP, records, today's challenges. Gives back what's worth a popup.
Progress(g, how) {
    f := GameFacts(g), won := g.res = "Wins", run := Number(IniRead(Ini, "Stats", "Streak", 0)), day := FormatTime(, "yyyyMMdd"), out := RecordCheck(g, f)
    gain := won ? 100 + (how != "Normal" ? 20 : 0) + (f.moves <= 25 && g.fen = "" ? 25 : 0) + Min(50, 10 * (f.r + f.n + f.b + f.q)) + Max(0, Min(50, 5 * (run - 1))) : g.res = "Draws" ? 40 : 20
    DayAdd(day, g.res), list := ChallengeList(day)
    for i, c in list {
        if (c.n < c.need && ChallengeHit(c.id, g, f, how, run)) {
            c.n++
            if (c.n = c.need)
                gain += c.xp, out.Push(["day", "Challenge done: " c.txt, "+" c.xp " XP"])
        }
        IniWrite(c.n, Ini, "Challenges", "N" i)
    }
    IniWrite(day, Ini, "Challenges", "Day")
    return {gain: gain, got: out}
}

; Puts the XP on. A new level goes in front of the rest.
XpAdd(n, got) {
    if BoostOn()
        n *= 2
    was := LevelOf(XpNow()), IniWrite(XpNow() + n, Ini, "Profile", "XP"), now := LevelOf(XpNow()), Gm.gain := n
    if (now > was)
        got.InsertAt(1, ["lvl", "Level " now "!", TitleOf(now) != TitleOf(was) ? "New title: " TitleOf(now) : TitleOf(now)])
    LevelShow()
}

LevelShow() {
    if (!IsObject(Ui) || !Ui.HasProp("lvl"))
        return
    xp := XpNow(), l := LevelOf(xp), a := XpFor(l), b := XpFor(l + 1)
    Ui.lvl.Value := "Level " l "  " Chr(0xB7) "  " StrReplace(TitleFor(Net.id, xp), "&", "&&") "`n" (BoostOn() ? "2x XP  " Chr(0xB7) "  " : "") (Gm.HasProp("gain") && Gm.gain ? "+" Gm.gain " XP" : (b - xp) " XP to go")
    Ui.lvlBar.Value := Round(1000 * (xp - a) / (b - a))
}

; How many of the army's pieces I have right now, and the most I ever had at once.
CountShow() {
    static armies := Map("Rook army", "r", "Knight army", "n", "Queen army", "q", "Bishop army", "b")
    if (!IsObject(Ui) || !Ui.HasProp("count"))
        return
    how := GameKind(), p := armies.Has(how) ? armies[how] : "r", n := 0, c := Gm.my = "w" ? StrUpper(p) : p, best := Best_(p)
    for q in Gm.board
        n += q == c
    Ui.count.Value := Chr(Map("q", 0x265B, "r", 0x265C, "b", 0x265D, "n", 0x265E)[p]) " " (Gm.board.Length = 64 ? PieceName(p) " now: " n "    " : "") (n > (p = "q" ? 1 : 2) && n > best ? "new record!" : "record: " (best ? best : "none yet"))
}

; ---------------------------------------------------------------- skins for the boards and pieces I draw
BoardSkin(T) {
    static c := Map("Wood", ["E3C191", "9C6137"], "Green", ["EBECD0", "779556"], "Blue", ["DEE6EC", "6C8FAE"], "Purple", ["E8DDF7", "8A6BBE"], "Pink", ["FBE4EE", "DE86AB"], "Ice", ["F2FAFD", "9CCBDD"], "Night", ["58627A", "2C3346"], "Lava", ["F2B179", "A63A2B"])
    return c.Has(BoardLook) ? {light: c[BoardLook][1], dark: c[BoardLook][2]} : {light: T.light, dark: T.dark}
}

; White's body and edge, black's body, edge and lines.
PieceSkin() {
    static c := Map("Classic", [0xFFFAFAFA, 0xFF262421, 0xFF3C3A37, 0xFF141414, 0xFF8A8A8A], "Gold and silver", [0xFFFFD257, 0xFF6B4A00, 0xFF8D97A8, 0xFF252B36, 0xFFE8EDF5], "Fire and ice", [0xFFBDEBFF, 0xFF12557A, 0xFFE5482D, 0xFF4A0D05, 0xFFFFC27A]
        , "Neon", [0xFF5CFFC4, 0xFF053B2C, 0xFFB03CFF, 0xFF1D0433, 0xFFF0C8FF], "Candy", [0xFFFFF0F6, 0xFFC2447C, 0xFF7A4BC9, 0xFF2D1458, 0xFFFFB3D9], "Wood", [0xFFF0D2A0, 0xFF5A3516, 0xFF6B3E1E, 0xFF2A1506, 0xFFD9A56B], "Ghost", [0xFFFFFFFF, 0xFF7C8AA5, 0xFF1B1F2A, 0xFF000000, 0xFF6FE3FF])
    return c[c.Has(PieceLook) ? PieceLook : "Classic"]
}

; ---------------------------------------------------------------- friends: a code with your stats in it, sent by hand
MyStats() {
    Num(sec, k) => Number(IniRead(Ini, sec, k, 0))
    got := 0
    for a in AwardList()
        got += IniRead(Ini, "Awards", a[1], "") != ""
    name := CleanName(IniRead(Ini, "Profile", "Name", ""))
    return {id: IniRead(Ini, "Profile", "Id", "00000000"), xp: XpNow(), w: Num("Stats", "Wins"), l: Num("Stats", "Losses"), d: Num("Stats", "Draws"), run: Max(0, Num("Stats", "Best"), Num("Stats", "Streak")), fast: Best_("Fast"), rooks: Best_("r"), got: got, name: Net.user != "" ? Net.user : name = "" ? "Player" : name}
}

CleanName(s) => Trim(SubStr(RegExReplace(s, "[\x00-\x1F|=\[\]]"), 1, 16))
WinRate(s) => s.w + s.l + s.d ? Round(100 * s.w / (s.w + s.l + s.d)) : 0

CodeMake(s) {
    txt := "1|" s.id "|" s.xp "|" s.w "|" s.l "|" s.d "|" s.run "|" s.fast "|" s.rooks "|" s.got "|" s.name, b := Buffer(StrPut(txt, "UTF-8")), StrPut(txt, b, "UTF-8"), out := "", sum := 7
    Loop b.Size - 1
        c := NumGet(b, A_Index - 1, "uchar"), out .= Format("{:02X}", c), sum := Mod(sum * 31 + c, 65521)
    return "CHESS-" out Format("{:04X}", sum)
}

; A code somebody sent, anywhere in the text. "" when there's none, or when it isn't whole.
CodeRead(txt) {
    if !RegExMatch(txt, "i)CHESS-([0-9A-F]{40,400})", &m)
        return ""
    h := m[1], n := (StrLen(h) - 4) // 2, sum := 7
    if Mod(StrLen(h), 2)
        return ""
    b := Buffer(n + 1, 0)
    Loop n
        c := Integer("0x" SubStr(h, A_Index * 2 - 1, 2)), NumPut("uchar", c, b, A_Index - 1), sum := Mod(sum * 31 + c, 65521)
    if (sum != Integer("0x" SubStr(h, -4)))
        return ""
    p := StrSplit(StrGet(b, "UTF-8"), "|")
    if (p.Length != 11 || p[1] != "1" || !(p[2] ~= "^[0-9A-F]{8}$"))
        return ""
    Loop 8
        if !(p[A_Index + 2] ~= "^\d{1,8}$")
            return ""
    name := CleanName(p[11])
    return {id: p[2], xp: Number(p[3]), w: Number(p[4]), l: Number(p[5]), d: Number(p[6]), run: Number(p[7]), fast: Number(p[8]), rooks: Number(p[9]), got: Number(p[10]), name: name = "" ? "Player" : name}
}

FriendList() {
    out := []
    for line in StrSplit(IniRead(Ini, "Friends", , ""), "`n", "`r")
        if IsObject(s := CodeRead(SubStr(line, InStr(line, "=") + 1)))
            out.Push(s)
    return out
}

; Everyone with the most XP first, me among them.
Ranking() {
    all := FriendList(), me := MyStats(), me.me := true, all.Push(me), out := []
    for s in all {
        at := 1
        while (at <= out.Length && out[at].xp >= s.xp)
            at++
        out.InsertAt(at, s)
    }
    return out
}

FriendAdd(txt) {
    s := CodeRead(txt)
    if !IsObject(s)
        return "No friend code found. Copy the whole code they sent you first, then press this."
    if (s.id = IniRead(Ini, "Profile", "Id", ""))
        return "That's your own code. Send it to a friend!"
    new := IniRead(Ini, "Friends", s.id, "") = "", IniWrite(CodeMake(s), Ini, "Friends", s.id)
    return new ? s.name " is on your list now." : s.name "'s stats are up to date."
}

; ---------------------------------------------------------------- the profile window: stats, challenges, leaderboard, feed
ProfileOpen(say := "", *) {
    global ProWin
    say := IsObject(say) ? "" : say
    if Locked()
        return LoginOpen(say)
    T := Ui.T, me := MyStats(), l := LevelOf(me.xp), W := PageStart("profile", 758, 494, 76), PageHead(W, "Profile", "Your level, your stats and how everyone else is doing."), ProWin := W, W.BackColor := T.bg
    live := NetIn() && !Net.codes, page := 0, spots := [], base := 0, burns := []
    Btn(x, y, wide, label, fn, col := "", fg := "", high := 34) {
        W.SetFont((high < 34 ? "s9" : "s10") " Bold c" (fg = "" ? T.txt : fg), "Segoe UI"), c := W.AddText(Format("x{} y{} w{} h{} Center +0x200 Background{}", x, y, wide, high, col = "" ? T.btn : col), label), c.OnEvent("Click", fn)
        return c
    }
    Head(x, y, txt) => (W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y{} w330", x, y), txt))
    e := ""
    if NetIn() {
        x := Net.info.Has(Net.id) ? Net.info[Net.id] : {pic: 0, col: 0}, av := W.AddPicture("x22 y12 w42 h42"), bg := GBegin(42, 42, W.z), BackDraw(bg[2], W, 22, 12, 42, 42), Avatar(bg[2], x.pic, x.col, 0, 0, 42, l), GEnd(av, bg)
        W.SetFont("s15 Bold c" T.txt, "Segoe UI"), c := W.AddText("x74 y17 w200 h30 +0x80", Net.user)
        for c in [av, c]
            c.OnEvent("Click", (*) => PersonOpen(Net.id))
    } else {
        W.SetFont("s14 Bold c" T.txt, "Segoe UI")
        e := W.AddEdit("x22 y18 w230 h32 -E0x200 Limit16 Background" T.card, me.name = "Player" ? "" : me.name), SendMessage(0x1501, 1, StrPtr("Your name"), e)
        e.OnEvent("Change", (c, *) => IniWrite(CleanName(c.Value), Ini, "Profile", "Name"))
    }
    W.SetFont("s10 Bold c" T.acc, "Segoe UI"), W.AddText("x274 y25 w90 Right", "Level " l)
    W.SetFont("s10 Norm c" T.txt), W.AddText("x22 y58 w342 +0x80", TitleFor(Net.id, me.xp) "  " Chr(0xB7) "  " me.xp - XpFor(l) " of " XpFor(l + 1) - XpFor(l) " XP to level " l + 1)
    W.AddProgress(Format("x22 y80 w342 h8 Range0-1000 c{} Background{}", T.acc, T.line), Round(1000 * (me.xp - XpFor(l)) / (XpFor(l + 1) - XpFor(l))))
    for i, b in [["WIN RATE", WinRate(me) "%"], ["WINS", me.w], ["BEST STREAK", me.run], ["FASTEST WIN", me.fast ? me.fast " moves" : "-"], ["MOST ROOKS", me.rooks ? me.rooks : "-"], ["ACHIEVEMENTS", me.got "/" AwardList().Length]] {
        x := 22 + Mod(i - 1, 3) * 116, y := 102 + (i - 1) // 3 * 58
        W.AddText(Format("x{} y{} w110 h52 Background{}", x, y, T.card)), W.SetFont("s7 Bold c" T.dim), W.AddText(Format("x{} y{} w100 h14 BackgroundTrans", x + 8, y + 6), b[1])
        W.SetFont("s14 Bold c" T.txt), W.AddText(Format("x{} y{} w100 h26 BackgroundTrans", x + 8, y + 20), b[2])
    }
    Head(22, 226, "THE LAST 14 DAYS")
    pic := W.AddPicture("x22 y244 w342 h150"), bg := GBegin(342, 150, W.z), DayGraph(bg[2], 342, 150, T, W), GEnd(pic, bg)
    Btn(22, 408, 168, "SHARE CARD", (*) => (Done_(CardSave())), "1E7A52", "FFFFFF"), Btn(196, 408, 168, "ACHIEVEMENTS", AwardsOpen)
    if NetIn()
        Btn(22, 448, 168, "EDIT PROFILE", (*) => EditOpen()), Btn(196, 448, 168, "LOG OUT", (*) => MsgBox("Log out of " Net.user " on this PC?", "Chess Player", "YesNo 0x40000 Owner" Ui.Hwnd) = "Yes" ? NetLogout() : 0)
    Head(388, 20, "TODAY'S CHALLENGES")
    for i, c in ChallengeList() {
        y := 40 + (i - 1) * 40, ok := c.n >= c.need
        W.SetFont("s15 Norm c" (ok ? T.acc : T.line), "Segoe UI Symbol"), W.AddText(Format("x388 y{} w26 h30 +0x200", y), Chr(ok ? 0x2714 : 0x25CB))
        W.SetFont("s10 Bold c" (ok ? T.dim : T.txt), "Segoe UI"), W.AddText(Format("x418 y{} w300 h20", y - 2), c.txt)
        W.SetFont("s9 Norm c" T.dim), W.AddText(Format("x418 y{} w300 h17", y + 18), ok ? "Done, +" c.xp " XP" : (c.need > 1 ? c.n " of " c.need "  " Chr(0xB7) "  " : "") c.xp " XP")
    }
    if live {
        tabs := Map()
        for i, b in [["board", "LEADERBOARD"], ["week", "THIS WEEK"], ["feed", "FEED"]]
            tabs[b[1]] := Btn(388 + (i - 1) * 118, 166, 112, b[2], Tab_.Bind(b[1]), Net.view = b[1] ? "1E7A52" : "", Net.view = b[1] ? "FFFFFF" : "", 28)
        pic2 := W.AddPicture("x388 y202 w348 h198"), pic2.OnEvent("Click", Hit_), pic2.OnEvent("DoubleClick", (*) => 0)
        Btn(388, 408, 44, Chr(0x25B2), (*) => Turn_(-1)), Btn(438, 408, 44, Chr(0x25BC), (*) => Turn_(1))
        Btn(488, 408, Net.owner ? 122 : 248, "FRIEND CODES", (*) => (Net.codes := true, ProfileOpen()))
        if Net.owner
            Btn(616, 408, 120, "ADMIN PANEL", (*) => NavGo("admin"), "1E7A52", "FFFFFF")
    } else {
        Head(388, 170, "FRIEND CODES")
        W.SetFont("s8 Norm c" T.dim)
        for p in [[388, 120, "NAME"], [524, 40, "LEVEL"], [576, 38, "WINS"], [626, 44, "WIN %"], [680, 42, "ROOKS"]]
            W.AddText(Format("x{} y190 w{}", p[1], p[2]), p[3])
        W.SetFont("s10 Norm c" T.txt), lv := W.AddListView("x386 y208 w350 h150 -Hdr -Multi -E0x200 +0x4 +LV0x10000 Background" T.card, ["n", "l", "w", "p", "r", "id"])
        for i, s in Ranking()
            lv.Add(, i ".  " s.name (s.HasProp("me") ? " (you)" : ""), LevelOf(s.xp), s.w, WinRate(s), s.rooks ? s.rooks : "-", s.HasProp("me") ? "" : s.id)
        for i, wide in [134, 52, 50, 54, 40, 0]
            lv.ModifyCol(i, Round(wide * W.z))
        Btn(388, 366, 110, "COPY MY CODE", (*) => (A_Clipboard := CodeMake(MyStats()), Done_("Copied. Send it to a friend: they copy it and press ADD FRIEND.")))
        Btn(506, 366, 110, "ADD FRIEND", (*) => ProfileOpen(FriendAdd(A_Clipboard)), NetIn() ? "" : "1E7A52", NetIn() ? "" : "FFFFFF"), Btn(624, 366, 112, "REMOVE", (*) => Gone_())
        if NetIn()
            Btn(388, 408, 348, "BACK TO THE LEADERBOARD", (*) => (Net.codes := false, ProfileOpen()), "1E7A52", "FFFFFF")
        else if (BoardAt != "")
            Btn(388, 408, 348, "LOG IN OR SIGN UP", (*) => LoginOpen(), "1E7A52", "FFFFFF")
    }
    W.SetFont("s9 Norm c" T.dim, "Segoe UI")
    line := W.AddText("x388 y448 w348 h34", NetIn() ? "" : Net.state = "member" ? "Your spot on the leaderboard is kept. Sign up to get your profile." : "Sign up for a profile, the live leaderboard, the weekly race and the feed.")
    Done_(txt) => line.Value := txt
    Tab_(name, *) {
        Net.view := name, page := 0
        for k, c in tabs
            c.Opt("Background" (k = name ? "1E7A52" : T.btn)), c.SetFont("c" (k = name ? "FFFFFF" : T.txt)), c.Redraw()
        Fill_()
    }
    Turn_(by) => (page := Max(0, page + by), Fill_())
    Fill_() {
        local i, s, x, y, who, list, bg, gr, j, b, txt
        if !live
            return
        Cold_()
        list := Net.view = "feed" ? Net.feed : NetRanked(Net.view = "week"), page := Min(page, Max(0, Ceil(list.Length / 6) - 1)), spots := []
        bg := GBegin(348, 198, W.z), gr := bg[2], PanelBack(gr, W, 388, 202, 348, 198)
        if !list.Length
            GText(gr, Net.heard ? "Nothing here yet." : "Getting it...", 0, 80, 348, 30, Argb(T.dim), 14)
        Loop Min(6, list.Length - page * 6) {
            i := page * 6 + A_Index, s := list[i], y := (A_Index - 1) * 33, spots.Push(s)
            who := Net.view = "feed" ? s.who : s.id, x := Net.info.Has(who) ? Net.info[who] : {pic: 0, col: 0, week: 0, crowns: 0}
            if (who = Net.id)
                GFill(gr, Argb(T.acc, 28), 0, y, 348, 33)
            GFill(gr, Argb(T.line), 0, y + 32, 348, 1)
            if (Net.view = "feed") {
                Avatar(gr, x.pic, x.col, 6, y + 4, 25, LevelBy(who)), GText(gr, s.name " " FeedText(s), 37, y + 1, 212, 17, Argb(T.txt), 12, , 0, 1), GText(gr, s.ago < 90 ? "just now" : Ago(s.ago) " ago", 37, y + 16, 150, 14, Argb(T.dim), 10, , 0, 1)
                for j, b in [["GG", s.gg, 252], [Chr(0x265B), s.crown, 300]]
                    GFill(gr, Argb(s.did ? T.line : T.btn), b[3], y + 6, 44, 21), GText(gr, b[1] (b[2] ? " " b[2] : ""), b[3], y + 6, 44, 21, Argb(b[2] ? T.acc : T.dim), 11, j = 2 ? "Segoe UI Symbol" : "Segoe UI")
                continue
            }
            GText(gr, i, 2, y, 24, 32, Argb(i = 1 ? "FFC93C" : T.dim), 13), Avatar(gr, x.pic, x.col, 28, y + 4, 25, LevelOf(s.xp))
            txt := s.name (x.crowns ? "  " Chr(0x265B) (x.crowns > 1 ? x.crowns : "") : "")
            if FireOf(s.id)
                burns.Push({txt: txt, y: y, f: FireOf(s.id), wide: Min(150, TextWide(gr, s.name, 13, "Segoe UI Symbol") - 5), gold: IsGold(s.id), no: i})
            else
                GText(gr, txt, 60, y + 1, 150, 17, Argb(IsGold(s.id) ? "FFC93C" : T.txt), 13, "Segoe UI Symbol", 0, 1)
            GText(gr, s.playing ? "playing now" : "Level " LevelOf(s.xp) "  " Chr(0xB7) "  " Ago(s.ago) (s.ago < 90 ? "" : " ago"), 60, y + 16, 150, 14, Argb(s.playing ? T.acc : T.dim), 10, , 0, 1)
            GText(gr, Net.view = "week" ? x.week " XP" : s.w " won  " Chr(0xB7) "  " WinRate(s) "%" (s.rooks ? "  " Chr(0xB7) "  " Chr(0x265C) s.rooks : ""), 200, y, 140, 32, Argb(T.txt), 12, "Segoe UI Symbol", 2, 1)
        }
        if burns.Length
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), base := bg[1], Burn_(), SetTimer(Burn_, 70)
        else
            GEnd(pic2, bg)
        line.Value := Net.bad = "offline" ? "Can't reach the leaderboard right now. It keeps trying." : Net.view = "week" ? "Starts over every Monday. The one with the most XP gets a crown." : Net.view = "feed" ? "Press GG or the crown to send it." : "Click someone to see their profile." (burns.Length ? " A burning name has won 5 or more in a row." : "")
    }
    Burn_() {                                                   ; only the flames and those names are drawn again
        local bg, b
        if !base
            return SetTimer(Burn_, 0)
        try {
            if (Ui.cur != W)
                return Cold_()
            if (!Ui.shown || Ui.small || WinGetMinMax("ahk_id " Ui.Hwnd) = -1)
                return
            bg := GAgain(base, W.z)
            for b in burns
                FlameDraw(bg[2], 61, b.y + 17, b.wide, b.f, b.no), GText(bg[2], b.txt, 60.8, b.y + 1.8, 150, 17, 0xD0200400, 13, "Segoe UI Symbol", 0, 1), GText(bg[2], b.txt, 60, b.y + 1, 150, 17, b.gold ? 0xFFFFE08A : 0xFFFFFFFF, 13, "Segoe UI Symbol", 0, 1)
            GEnd(pic2, bg)
        } catch
            Cold_()
    }
    Cold_() {
        SetTimer(Burn_, 0), burns := []
        if base
            DllCall("gdiplus\GdipDisposeImage", "ptr", base), base := 0
    }
    Hit_(*) {
        p := Buffer(8), DllCall("GetCursorPos", "ptr", p), DllCall("ScreenToClient", "ptr", pic2.Hwnd, "ptr", p), HitAt_(NumGet(p, 0, "int") / W.z, NumGet(p, 4, "int") / W.z)
    }
    HitAt_(x, y) {
        local i, s
        i := y // 33 + 1
        if (i < 1 || i > spots.Length)
            return
        s := spots[i]
        if (Net.view != "feed" || x < 250)
            return PersonOpen(Net.view = "feed" ? s.who : s.id)
        if (s.who = Net.id)
            return Done_("That's yours. Others can send you one.")
        if s.did
            return Done_("You already sent one for this.")
        s.did := 1, x < 298 ? s.gg++ : s.crown++, Fill_(), NetSend("react", s.no "`n" (x < 298 ? "g" : "c")), Done_("Sent.")
    }
    W.fill := (*) => Fill_(), W.say := (this_, txt) => Done_(txt), W.hit := (this_, x, y) => HitAt_(x, y), Fill_()
    if (say != "")
        Done_(say)
    if (live && A_TickCount - Net.looked > 5000)
        NetSend("look")
    Gone_() {
        r := lv.GetNext(), id := r ? lv.GetText(r, 6) : ""
        if (id = "")
            return Done_("Click a friend in the list first.")
        name := RegExReplace(lv.GetText(r, 1), "^\d+\.\s+"), IniDelete(Ini, "Friends", id), ProfileOpen(name " is off your list.")
    }
    PageShow(W)
    if e
        SendMessage(0xB1, -1, 0, e), DllCall("SetFocus", "ptr", lv.Hwnd)
    DarkBar(W)
}

DarkBar(W) {
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", W.Hwnd, "uint", 20, "int*", 1, "uint", 4)
}

; ---------------------------------------------------------------- how a profile looks
Pics() => ["White king", "White queen", "White rook", "White bishop", "White knight", "White pawn", "Black king", "Black queen", "Black rook", "Black bishop", "Black knight", "Black pawn"]
Tints() => [["Green", "1E7A52"], ["Blue", "2F6FDE"], ["Purple", "7A3FD0"], ["Pink", "D8488C"], ["Red", "C83737"], ["Orange", "DD7A22"], ["Gold", "C79A1B"], ["Teal", "17929B"], ["Grey", "6B7486"], ["Night", "2A3350"]]
Banners() => [["Forest", "0E3B2A", "2FA56F"], ["Ocean", "0C2352", "3C8CE7"], ["Sunset", "5B1A5E", "F2784B"], ["Candy", "7A2A8C", "FF8AC0"], ["Lava", "2B0A0A", "E2471D"], ["Gold", "3B2A05", "E3B23C"], ["Ice", "17405A", "A8E4F5"], ["Midnight", "0B0E1C", "3A4375"]]

; A picture with the frame its level has earned around it.
Avatar(gr, pic, col, x, y, s, lvl := 0) {
    c := Tints(), dark := pic >= 6
    if (f := FrameOf(lvl)) {
        FrameDraw(gr, f, x, y, s), d := s * 0.09, x += d, y += d, s -= d * 2
        GFill(gr, 0xFF0B0B0D, x - s * 0.025, y - s * 0.025, s * 1.05, s * 1.05, true)
    }
    GFill(gr, Argb(c[Min(col, c.Length - 1) + 1][2]), x, y, s, s, true)
    GText(gr, Chr(0x265A + Mod(pic, 6)), x, y - s * 0.02, s, s, dark ? 0xFF14161C : 0xFFFFFFFF, s * 0.68, "Segoe UI Symbol")
}
; The frames: from which level, its name, its light and its dark colour.
Frames() => [[5, "Bronze", 0xFFE8A56C, 0xFF7E4420], [10, "Silver", 0xFFF4F7FC, 0xFF7E899E], [15, "Gold", 0xFFFFE27A, 0xFFB87A08], [20, "Emerald", 0xFF6DFFC0, 0xFF067A4B], [30, "Diamond", 0xFFC9F6FF, 0xFF2B7BE4], [50, "Rainbow", 0, 0]]
FrameOf(lvl) {
    n := 0
    for i, f in Frames()
        n := lvl >= f[1] ? i : n
    return n
}
FrameSay(lvl) {
    n := FrameOf(lvl), all := Frames()
    return (n ? "You have the " all[n][2] " frame. " : "") (n < all.Length ? all[n + 1][2] " comes at level " all[n + 1][1] "." : "It's the best one there is.")
}
FrameDraw(gr, n, x, y, s) {
    f := Frames()[n]
    if (n = 6) {
        for i, c in [0xFFFF4D5E, 0xFFFF9A3C, 0xFFFFE04D, 0xFF4DF08A, 0xFF3CC8FF, 0xFF5A78FF, 0xFFB45CFF, 0xFFFF5CC0]
            DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &br := 0), DllCall("gdiplus\GdipFillPie", "ptr", gr, "ptr", br, "float", x, "float", y, "float", s, "float", s, "float", (i - 1) * 45 - 90, "float", 46), DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
    } else
        br := GLineBrush(x, y - 1, x + s * 0.6, y + s + 1, f[3], f[4]), DllCall("gdiplus\GdipFillEllipse", "ptr", gr, "ptr", br, "float", x, "float", y, "float", s, "float", s), DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
    if (n < 3 || s < 40)
        return
    gems := n = 3 ? 4 : n = 4 ? 6 : 8, r := s * (n = 3 ? 0.045 : 0.055)      ; from gold on, with stones in it
    Loop gems {
        a := (A_Index - 1) * 6.2832 / gems - 1.5708, cx := x + s / 2 + Cos(a) * s * 0.455, cy := y + s / 2 + Sin(a) * s * 0.455
        GFill(gr, 0xFF0B0B0D, cx - r - s * 0.012, cy - r - s * 0.012, r * 2 + s * 0.024, r * 2 + s * 0.024, true), GFill(gr, n = 3 ? 0xFFFF5A4D : 0xFFFFFFFF, cx - r, cy - r, r * 2, r * 2, true)
    }
}
LevelBy(id) {
    for s in Net.list
        if (s.id = id)
            return LevelOf(s.xp)
    return 0
}

BannerDraw(gr, n, W, H) {
    b := Banners()[Min(n, 7) + 1]
    Mix(i, at) => Round(Integer("0x" SubStr(b[2], i, 2)) * (1 - at) + Integer("0x" SubStr(b[3], i, 2)) * at)
    Loop W // 4
        k := (A_Index - 1) * 4 / W, GFill(gr, 0xFF000000 | Mix(1, k) << 16 | Mix(3, k) << 8 | Mix(5, k), (A_Index - 1) * 4, 0, 5, H)
    Loop Ceil(W / 20) {
        i := A_Index
        for j in [0, 1, 2, 3, 4, 5, 6]
            if (Mod(i + j, 2) && j * 20 < H)
                GFill(gr, 0x12FFFFFF, (i - 1) * 20, j * 20, 20, 20)
    }
}

FeedText(f) {
    n := f.n
    switch f.what {
        case "joined": return "joined"
        case "level": return "is now level " n
        case "rooks": return "had " n " rooks at once"
        case "fast": return "won in only " n " moves"
        case "streak": return "won " n " in a row"
        case "wins": return "has " n " wins now"
        case "crown": return "won the week"
        case "gift": return "got a crown from the owner"
        case "gotxp": return "got " f.n " XP from the owner"
    }
    return "did something"
}

; ---------------------------------------------------------------- somebody's profile
PersonOpen(id, *) {
    global PerWin
    s := ""
    for x in Net.list
        if (x.id = id)
            s := x
    if !s
        return
    T := Ui.T, mine := id = Net.id, x := Net.info.Has(id) ? Net.info[id] : {pic: 0, col: 0, ban: 0, week: 0, crowns: 0, acc: 0}, d := Net.seen.Has(id) ? Net.seen[id] : ""
    W := PageStart("person", 560, 526, 12), PerWin := W, W.BackColor := T.bg, W.id := id, WW := 560
    top := W.AddPicture("x0 y0 w560 h118"), bg := GBegin(WW, 118, W.z), gr := bg[2], BackDraw(gr, W, 0, 0, WW, 118), GClip(gr, WW, 118, 16), BannerDraw(gr, x.ban, WW, 118), GFill(gr, 0x66000000, 0, 84, WW, 34)
    GFill(gr, Argb(T.bg), 17, 17, 84, 84, true), Avatar(gr, x.pic, x.col, 21, 21, 76, LevelOf(s.xp)), GText(gr, s.name, 116, 22, 420, 38, IsGold(s.id) ? 0xFFFFC93C : 0xFFFFFFFF, 28, , 0, 1)
    GText(gr, "Level " LevelOf(s.xp) "  " Chr(0xB7) "  " TitleFor(s.id, s.xp) (x.crowns ? "  " Chr(0xB7) "  " Chr(0x265B) " " x.crowns (x.crowns = 1 ? " week won" : " weeks won") : ""), 116, 88, 300, 24, 0xFFFFFFFF, 14, "Segoe UI Symbol", 0, 1)
    GText(gr, s.playing ? "playing now" : "seen " (s.ago < 90 ? "just now" : Ago(s.ago) " ago"), 400, 88, 144, 24, s.playing ? 0xFF7CFFC0 : 0xFFD6DAE4, 12, , 2, 1), GEnd(top, bg)
    W.SetFont("s10 Italic c" T.txt, "Segoe UI"), W.AddText("x20 y128 w520 h20 +0x80", !IsObject(d) ? "Getting the profile..." : d.bio != "" ? d.bio : mine ? "No bio yet. Press EDIT PROFILE to write one." : "No bio yet.")
    W.SetFont("s9 Norm c" T.dim), more := ""
    if IsObject(d) {
        for n in StrSplit(d.badges, ",")
            if (n != "" && n < AwardList().Length)
                more .= Chr(0x2605) " " AwardList()[n + 1][2] "    "
        W.SetFont("s9 Bold cFFC93C", "Segoe UI Symbol"), W.AddText("x20 y150 w520 h18 +0x80", more), W.SetFont("s9 Norm c" T.dim, "Segoe UI")
        W.AddText("x20 y170 w520 h18", (d.style != "" ? "Plays mostly " d.style "  " Chr(0xB7) "  " : "") "joined " (d.days < 1 ? "today" : d.days " day" (d.days = 1 ? "" : "s") " ago") (d.chess != "" ? "  " Chr(0xB7) "  chess.com: " d.chess : ""))
    }
    ; head to head
    me := ""
    for y in Net.list
        if y.me
            me := y
    rows := [["LEVEL", LevelOf(s.xp), me ? LevelOf(me.xp) : 0, 1], ["WINS", s.w, me ? me.w : 0, 1], ["WIN RATE", WinRate(s), me ? WinRate(me) : 0, 1], ["BEST STREAK", s.run, me ? me.run : 0, 1], ["FASTEST WIN", s.fast, me ? me.fast : 0, -1], ["MOST ROOKS", s.rooks, me ? me.rooks : 0, 1], ["ACHIEVEMENTS", s.got, me ? me.got : 0, 1], ["XP THIS WEEK", x.week, Net.info.Has(Net.id) ? Net.info[Net.id].week : 0, 1]]
    W.SetFont("s8 Bold c" T.dim, "Segoe UI"), head_ := W.AddText("x20 y198 w250", mine ? "STATS" : "HEAD TO HEAD"), pc := W.AddPicture("x20 y216 w250 h214"), bg := GBegin(250, 214, W.z), gr := bg[2], PanelBack(gr, W, 20, 216, 250, 214), won := 0, lost := 0
    if !mine
        GText(gr, "YOU", 6, 4, 60, 18, Argb(T.dim), 10), GText(gr, StrUpper(s.name), 164, 4, 84, 18, Argb(T.dim), 10)
    Show_(what, v) => what = "WIN RATE" ? v "%" : what = "FASTEST WIN" ? (v ? v " mv" : "-") : v
    for i, r in rows {
        y := (mine ? 6 : 22) + (i - 1) * (mine ? 25 : 23.5)
        a := r[3], b := r[2], win := a = b ? 0 : r[4] = 1 ? (a > b ? 1 : -1) : !a ? -1 : !b ? 1 : a < b ? 1 : -1
        won += win = 1, lost += win = -1, GText(gr, r[1], mine ? 12 : 66, y, mine ? 130 : 100, 22, Argb(T.dim), 11, , mine ? 0 : 1, 1)
        if mine
            GText(gr, String(Show_(r[1], b)), 140, y, 98, 22, Argb(T.txt), 14, , 2, 1)
        else
            GText(gr, String(Show_(r[1], a)), 6, y, 60, 22, Argb(win = 1 ? T.acc : T.txt), 14), GText(gr, String(Show_(r[1], b)), 172, y, 68, 22, Argb(win = -1 ? T.acc : T.txt), 14)
    }
    GEnd(pc, bg)
    if !mine
        head_.Value := "HEAD TO HEAD   " (won > lost ? "you lead " won "-" lost : won < lost ? "they lead " lost "-" won : "even, " won "-" lost)
    W.SetFont("s8 Bold c" T.dim), W.AddText("x290 y198 w250", "LAST GAMES AGAINST BOTS")
    if IsObject(d) {
        for i, g in d.games {
            y := 216 + (i - 1) * 43, W.AddText(Format("x290 y{} w250 h39 Background{}", y, T.card))
            W.SetFont("s10 Bold c" (g.res = "Wins" ? "4DF0A0" : g.res = "Losses" ? "FF6B6B" : T.txt)), W.AddText(Format("x300 y{} w160 h18 BackgroundTrans", y + 3), (g.res = "Wins" ? "Won" : g.res = "Losses" ? "Lost" : "Draw") " in " (g.moves.Length + 1) // 2 " moves")
            W.SetFont("s8 Norm c" T.dim), W.AddText(Format("x300 y{} w160 h15 BackgroundTrans", y + 21), g.style "  " Chr(0xB7) "  " Ago(g.ago) (g.ago < 90 ? "" : " ago"))
            W.SetFont("s9 Bold c" T.txt), c := W.AddText(Format("x468 y{} w64 h27 Center +0x200 Background{}", y + 6, T.btn), "WATCH"), c.OnEvent("Click", Watch_.Bind(g))
        }
        if !d.games.Length
            W.SetFont("s10 Norm c" T.dim), W.AddText("x290 y220 w250", "None yet. They show up after the next game.")
    }
    Watch_(g, *) {
        global LastG := {start: StartBoard(), first: "w", my: g.my, flip: g.my = "b", fen: "", moves: g.moves, res: g.res, style: g.style, vals: [], best: [], busy: false, slot: 0, at: "", guest: s.name}
        LastOpen()
    }
    Btn(x, wide, label, fn, col := "", fg := "") => (W.SetFont("s10 Bold c" (fg = "" ? T.txt : fg), "Segoe UI"), c := W.AddText(Format("x{} y446 w{} h34 Center +0x200 Background{}", x, wide, col = "" ? T.btn : col), label), c.OnEvent("Click", fn), c)
    if mine
        Btn(20, 520, "EDIT PROFILE", (*) => EditOpen())
    else {
        Btn(20, Net.owner ? 250 : 520, "PLAY ON CHESS.COM", (*) => Play_(), "1E7A52", "FFFFFF")
        if Net.owner
            Btn(280, 125, "KICK", (*) => MsgBox("Kick " s.name " off the leaderboard? They can't log in again.", "Chess Player", "YesNo 0x40000 Owner" Ui.Hwnd) = "Yes" ? (NetSend("kick", id), NavGo("profile")) : 0), Btn(415, 125, "NEW PASSWORD", (*) => NewPass_())
    }
    W.SetFont("s9 Norm c" T.dim, "Segoe UI"), line := W.AddText("x20 y488 w520 h34", mine ? "This is what others see. " FrameSay(LevelOf(s.xp)) : "PLAY asks them and opens chess.com. Your chess player stays off for that game.")
    Play_() {
        if !x.acc
            return line.Value := s.name " has no login yet, so I can't ask them."
        NetSend("play", id, , (said) => said != "ok" ? NetSay(NetWhy(said)) : 0), FriendGame(s.name, IsObject(d) ? d.chess : "")
        line.Value := "Asked " s.name ". They get a popup within two minutes if their chess player is open."
    }
    NewPass_() {
        if (!x.acc || MsgBox("Give " s.name " a new password? The old one stops working and they get logged out.", "Chess Player", "YesNo 0x40000 Owner" Ui.Hwnd) != "Yes")
            return
        p := Secret_(5), NetSend("reset", id "`n" PassHash(s.name, p), , (said) => said = "ok" ? (A_Clipboard := p, MsgBox("New password for " s.name ": " p "`n`nIt's copied, so you can send it to them. They can change it in EDIT PROFILE.", "Chess Player", 0x40000)) : NetSay(NetWhy(said)))
    }
    PageShow(W)
    if (!IsObject(d) || A_TickCount - d.at > 60000)
        NetSend("profile", id, , (said) => said = "ok" && PerIs(id) ? PersonOpen(id) : 0)
}
PerIs(id) {
    try return WinExist("ahk_id " PerWin.Hwnd) && PerWin.id = id
    return false
}

; ---------------------------------------------------------------- logging in
; The password itself never leaves this PC. What's sent is 200,000 rounds of PBKDF2 over it, with the login name as the salt.
PassHash(user, pass) {
    salt := "chess-player|" StrLower(user), a := Buffer(StrPut(pass, "UTF-8")), StrPut(pass, a, "UTF-8"), b := Buffer(StrPut(salt, "UTF-8")), StrPut(salt, b, "UTF-8"), out := Buffer(32), s := ""
    if DllCall("bcrypt\BCryptDeriveKeyPBKDF2", "ptr", 0xB1, "ptr", a, "uint", a.Size - 1, "ptr", b, "uint", b.Size - 1, "int64", 200000, "ptr", out, "uint", 32, "uint", 0, "uint")
        throw Error("Windows couldn't scramble the password")
    Loop 32
        s .= Format("{:02x}", NumGet(out, A_Index - 1, "uchar"))
    return s
}
Secret_(bytes) {
    b := Buffer(bytes), s := ""
    if DllCall("bcrypt\BCryptGenRandom", "ptr", 0, "ptr", b, "uint", bytes, "uint", 2)
        throw Error("Windows couldn't make a random key")
    Loop bytes
        s .= Format("{:02x}", NumGet(b, A_Index - 1, "uchar"))
    return s
}
NetIn() => BoardAt != "" && Net.user != "" && Net.state = "member"

; Nothing works before you're logged in. Offline counts as logged in when you were before.
Locked() => BoardAt != "" && !NetIn()
LockNow(txt := "You got logged out. Log in again to play.") {
    if (!IsObject(Ui) || !Locked())
        return
    if (Gm.running || Gm.loop)
        Gm.running := false, Gm.quit := true
    if Ui.small
        UiSmall(false)
    if (Ui.page = "login")
        LogWin.line.Value := txt
    else
        LoginOpen(txt)
}

LoginOpen(first := "", *) {
    global LogWin
    T := Ui.T, W := PageStart("login", 340, 340, 62), PageHead(W, "Log in", "You need a profile to play."), W.Paint(DecoCard.Bind(8, -2, 324, 334, T.card)), LogWin := W, W.BackColor := T.bg, busy := false
    W.SetFont("s8 Bold c" T.dim), W.AddText("x24 y12 w292", "USERNAME"), W.AddText("x24 y76 w292", "PASSWORD")
    W.SetFont("s12 Norm c" T.txt), u := W.AddEdit("x31 y36 w278 h24 -E0x200 Limit16 Background" T.card, IniRead(Ini, "Online", "LastUser", "")), p := W.AddEdit("x31 y100 w278 h24 -E0x200 Limit64 Password Background" T.card)
    W.SetFont("s10 Bold cFFFFFF"), a := W.AddText("x24 y148 w141 h38 Center +0x200 Background1E7A52", "LOG IN"), a.OnEvent("Click", (*) => Go_("login"))
    W.SetFont("s10 Bold c" T.txt), b := W.AddText("x175 y148 w141 h38 Center +0x200 Background" T.btn, "SIGN UP"), b.OnEvent("Click", (*) => Go_("signup"))
    W.SetFont("s9 Norm c" T.dim), line := W.AddText("x24 y200 w292 h126", "New here? Pick a name and a password and press SIGN UP. Use a password you don't use anywhere else.`n`nEveryone who logs in can see your name, stats, profile and finished games. Forgot your password? Ask the owner for a new one."), W.line := line
    enter := W.AddButton("x-100 y-100 w10 h10 Default", "ok"), enter.OnEvent("Click", (*) => Go_("login"))
    Say_(txt) => line.Value := txt
    Go_(how) {
        if busy
            return
        name := Trim(u.Value), pass := p.Value
        if !(name ~= "^[A-Za-z0-9_]{3,16}$")
            return Say_("Usernames are 3 to 16 letters, numbers or _.")
        if (StrLen(pass) < (how = "signup" ? 6 : 1))
            return Say_(how = "signup" ? "Pick a password with at least 6 characters." : "Type your password.")
        busy := true, Say_(how = "login" ? "Logging in..." : "Making your profile...")
        if (Net.key = "")
            Net.key := Secret_(16), IniWrite(Net.key, Ini, "Online", "Key")
        NetSend(how, name "`n" PassHash(name, pass) (how = "signup" ? "`n" NetStats() : ""), (said) => Said_(how, name, said))
    }
    Said_(how, name, said) {
        busy := false
        if (said != "ok" || !NetIn()) {
            try Say_(Net.state = "no" ? "This account was kicked by the owner." : NetWhy(said))
            return
        }
        IniWrite(Net.user, Ini, "Online", "LastUser"), Net.codes := false, Net.view := "board"
        NetPush(), ProfileOpen(how = "signup" ? "Welcome, " Net.user "! Press EDIT PROFILE to make it yours." : "Welcome back, " Net.user ".")
    }
    if (first is String && first != "")
        line.Value := first
    PageShow(W), (u.Value = "" ? u : p).Focus()
}

NetLogout() {
    NetSend("logout", , (said) => 0)
    NetForget(), ProfileOpen("Logged out. Your stats stay on this PC.")
}
; This PC isn't anybody any more. The key goes too: the next login makes a new one.
NetForget() {
    IniWrite("", Ini, "Online", "State"), IniWrite("", Ini, "Online", "User"), IniWrite("0", Ini, "Online", "Owner"), IniWrite("", Ini, "Online", "Key")
    Net.user := "", Net.state := "", Net.owner := false, Net.key := "", Net.id := "", Net.list := [], Net.feed := [], Net.info := Map(), Net.seen := Map(), Net.likes := "", Net.queue := []
    try PerWin.Destroy()
    try EdWin.Destroy()
}

; The account's numbers, when they're ahead of this PC's (played somewhere else). swap = this PC was someone else: take them all.
NetTake(s, swap := false) {
    m := MyStats(), did := false
    for k, at in Map("w", ["Stats", "Wins"], "l", ["Stats", "Losses"], "d", ["Stats", "Draws"], "run", ["Stats", "Best"], "xp", ["Profile", "XP"], "rooks", ["Records", "r"], "fast", ["Records", "Fast"])
        if (swap ? s.%k% != m.%k% : k = "fast" ? s.fast && (!m.fast || s.fast < m.fast) : s.%k% > m.%k%)
            IniWrite(s.%k%, Ini, at[1], at[2]), did := true
    if swap
        IniWrite(0, Ini, "Stats", "Streak")
    if did
        UiStats(), LevelShow(), CountShow()
}

; ---------------------------------------------------------------- changing your profile
EditOpen(*) {
    if Net.seen.Has(Net.id)
        return EditShow(Net.seen[Net.id])
    NetSay("Getting your profile..."), NetSend("profile", Net.id, (said) => said = "ok" && Net.seen.Has(Net.id) ? EditShow(Net.seen[Net.id]) : NetSay(NetWhy(said)))
}
EditShow(d) {
    global EdWin
    T := Ui.T, W := PageStart("edit", 400, 476), EdWin := W, W.BackColor := T.bg
    show := W.AddPicture("x0 y0 w400 h96")
    Lab(x, y, txt, wide := 120) => (W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y{} w{}", x, y, wide), txt), W.SetFont("s10 Norm c000000"))
    Drop_(x, y, wide, items, now) => W.AddDropDownList(Format("x{} y{} w{} Choose{}", x, y, wide, Min(now + 1, items.Length)), items)
    tn := [], bn := []
    for x in Tints()
        tn.Push(x[1])
    for x in Banners()
        bn.Push(x[1])
    Lab(20, 108, "PICTURE"), a := Drop_(20, 126, 140, Pics(), d.pic), Lab(170, 108, "COLOUR"), b := Drop_(170, 126, 100, tn, d.col), Lab(280, 108, "BANNER"), c := Drop_(280, 126, 100, bn, d.ban)
    for x in [a, b, c]
        x.OnEvent("Change", (*) => Draw_())
    ids := [""], names := ["(none)"], had := StrSplit(d.badges, ","), pick := []
    for i, x in AwardList()
        if (IniRead(Ini, "Awards", x[1], "") != "" || HasValue(had, String(i - 1)))
            ids.Push(i - 1), names.Push(x[2])
    Lab(20, 162, "BADGES TO SHOW OFF", 200)
    Loop 3 {
        now := 0
        for i, id in ids
            if (id != "" && had.Length >= A_Index && String(id) = had[A_Index])
                now := i - 1
        pick.Push(Drop_(20 + (A_Index - 1) * 121, 180, 118, names, now))
    }
    Lab(20, 212, "BIO"), W.SetFont("s10 Norm c" T.txt), bio := W.AddEdit("x25 y234 w350 h26 -E0x200 Limit80 Background" T.card, d.bio)
    Lab(20, 266, "YOUR CHESS.COM NAME, SO FRIENDS CAN FIND YOU", 340), W.SetFont("s10 Norm c" T.txt), ch := W.AddEdit("x25 y288 w350 h26 -E0x200 Limit25 Background" T.card, d.chess)
    W.SetFont("s10 Bold cFFFFFF"), ok := W.AddText("x20 y326 w360 h34 Center +0x200 Background1E7A52", "SAVE"), ok.OnEvent("Click", (*) => Save_())
    W.SetFont("s9 Norm c" T.dim), line := W.AddText("x20 y366 w360 h20", "")
    Lab(20, 388, "OLD PASSWORD"), Lab(154, 388, "NEW PASSWORD"), W.SetFont("s10 Norm c" T.txt), p1 := W.AddEdit("x25 y410 w112 h26 -E0x200 Password Limit64 Background" T.card), p2 := W.AddEdit("x154 y410 w112 h26 -E0x200 Password Limit64 Background" T.card)
    W.SetFont("s9 Bold c" T.txt), x := W.AddText("x280 y410 w100 h26 Center +0x200 Background" T.btn, "CHANGE"), x.OnEvent("Click", (*) => Pass_())
    if !Net.owner
        W.SetFont("s9 Norm c" T.dim), x := W.AddText("x20 y448 w360 h20", "Delete my account"), x.OnEvent("Click", (*) => Leave_())
    Say_(txt) {
        try line.Value := txt
    }
    Draw_() {
        bg := GBegin(400, 96, W.z), gr := bg[2], BackDraw(gr, W, 0, 0, 400, 96), GClip(gr, 400, 96, 14), BannerDraw(gr, c.Value - 1, 400, 96), GFill(gr, Argb(T.bg), 16, 12, 72, 72, true), Avatar(gr, a.Value - 1, b.Value - 1, 20, 16, 64, LevelOf(XpNow())), GText(gr, Net.user, 100, 20, 290, 34, 0xFFFFFFFF, 24, , 0, 1), GText(gr, TitleOf(LevelOf(XpNow())), 101, 54, 290, 20, 0xFFFFFFFF, 13, , 0, 1), GEnd(show, bg)
    }
    Save_() {
        name := Trim(ch.Value), bad := "", list := ""
        if !(name ~= "^[A-Za-z0-9_\-]{0,25}$")
            return Say_("Just the chess.com name, not a link.")
        for x in pick
            if (x.Value > 1 && !InStr("," list ",", "," ids[x.Value] ","))
                list .= (list = "" ? "" : ",") ids[x.Value]
        Say_("Saving..."), NetSend("edit", LookText(a.Value - 1, b.Value - 1, c.Value - 1) "`n" list "`n" name "`n" StrReplace(StrReplace(bio.Value, "|", " "), "`n", " "), Saved_)
    }
    Saved_(said) {
        if (said != "ok")
            return Say_(NetWhy(said))
        try Net.seen.Delete(Net.id)
        NetSend("profile", Net.id, (said) => PerIs(Net.id) ? PersonOpen(Net.id) : 0)
        if (Ui.page = "edit")
            PersonOpen(Net.id)
    }
    Pass_() {
        if (StrLen(p2.Value) < 6)
            return Say_("The new password needs at least 6 characters.")
        Say_("Changing it..."), NetSend("pass", PassHash(Net.user, p1.Value) "`n" PassHash(Net.user, p2.Value), (said) => (said = "ok" ? (p1.Value := "", p2.Value := "") : 0, Say_(said = "ok" ? "Password changed. Other PCs got logged out." : said = "wrong" ? "The old password isn't right." : NetWhy(said))))
    }
    Leave_() {
        if (MsgBox("Delete your account? Your profile, your spot on the leaderboard and your crowns are gone for good. The stats on this PC stay.", "Chess Player", "YesNo 0x40000 Default2 Owner" Ui.Hwnd) = "Yes")
            NetSend("leave", , (said) => said = "ok" ? (NetForget(), ProfileOpen("Your account is deleted.")) : Say_(NetWhy(said)))
    }
    PageShow(W), Draw_(), DllCall("SetFocus", "ptr", ok.Hwnd)
}

; ---------------------------------------------------------------- playing a friend: just the two of you
; Opens chess.com and turns me off. No moves and no hints until the person says that game is over.
FriendGame(name, chess := "") {
    Gm.friend := ""
    if (Gm.running || Gm.loop)
        ToggleRun()
    Gm.friend := name, Say("Friend game with " name ": your chess player is off. Good luck!")
    try Run("https://www.chess.com/" (chess ~= "^[A-Za-z0-9_\-]{1,25}$" ? "member/" chess : "friends"))
}
; Said when somebody presses START or HINT. The second press within 6 seconds means the friend game is over.
FriendOn() {
    static asked := 0
    if (!Gm.HasProp("friend") || Gm.friend = "")
        return false
    if (A_TickCount - asked < 6000) {
        Gm.friend := "", asked := 0, Say("Friend game over. Ready for bots again.")
        return true
    }
    asked := A_TickCount, Say("You're playing " Gm.friend ", so I'm off. Game over? Press it again.")
    return true
}

; Somebody wants to play.
InviteShow() {
    if (Net.win || Upd.win || !Net.inv.Length)
        return
    v := Net.inv.RemoveAt(1), T := Ui.T, W := 340, H := 146
    g := Net.win := ZGui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Invite", Min(1.25, Ui.z)), g.BackColor := T.card
    g.Paint(DecoPop.Bind(W, H, 0x2694, T.acc))
    g.SetFont("s12 Bold c" T.txt, "Segoe UI"), g.AddText(Format("x18 y16 w{} h24 +0x80", W - 36), v.name " wants to play you")
    g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y44 w{} h36", W - 36), "On chess.com, just you two. Your chess player turns off for that game.")
    g.SetFont("s10 Bold cFFFFFF"), yes := g.AddText(Format("x18 y{} w148 h34 Center +0x200 Background1E7A52", H - 50), "Play")
    g.SetFont("c" T.txt), no := g.AddText(Format("x174 y{} w148 h34 Center +0x200 Background{}", H - 50, T.btn), "Not now")
    yes.OnEvent("Click", (*) => (g.Destroy(), Net.win := "", FriendGame(v.name, v.chess), SetTimer(InviteShow, -400))), no.OnEvent("Click", (*) => (g.Destroy(), Net.win := "", SetTimer(InviteShow, -400)))
    W := Round(W * g.z), H := Round(H * g.z), at := UpdateSpot(W, H), DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g), NetSend("seen")
}

; ---------------------------------------------------------------- names on fire
; 5 wins in a row, 10, 20: every step burns higher. Others see it too: it travels as a zero in front of the numbers of your
; look (3 or 03 is the same colour), so the leaderboard itself didn't have to change.
FireStep(run) => run >= 20 ? 3 : run >= 10 ? 2 : run >= 5 ? 1 : 0
FireMine() => FireStep(Number(IniRead(Ini, "Stats", "Streak", 0)))
FireOf(id) => id = Net.id ? FireMine() : Net.info.Has(id) ? Net.info[id].fire : 0
LookText(pic, col, ban) => (f := FireMine(), pic "|" (f & 1 ? "0" : "") col "|" (f & 2 ? "0" : "") ban)
FireShare() {
    id := Net.id, f := FireMine(), mark := id ":" f
    if (!NetIn() || !Net.info.Has(id) || Net.info[id].fire = f || IniRead(Ini, "Online", "Fire", "") = mark || Net.HasProp("fired") && A_TickCount - Net.fired < 60000)
        return
    Net.fired := A_TickCount, NetSend("profile", id, (said) => said = "ok" && Net.seen.Has(id) ? Send_(Net.seen[id]) : 0)
    Send_(d) => NetSend("edit", LookText(d.pic, d.col, d.ban) "`n" d.badges "`n" d.chess "`n" d.bio, (said) => said = "ok" ? IniWrite(mark, Ini, "Online", "Fire") : 0)
}
; Flames from y up, over that width.
FlameDraw(gr, x, y, wide, f, seed) {
    now := A_TickCount / 1000, n := Max(3, Round(wide / 6)), high := [8, 14, 21][f]
    for layer in [[0xC8D8261A, 1, 11], [0xD8FF7A18, 0.7, 8], [0xE8FFC93C, 0.4, 5]] {
        DllCall("gdiplus\GdipCreatePath", "int", 1, "ptr*", &pa := 0)
        Loop n {
            k := A_Index + seed * 7, cx := x + (A_Index - 0.5) * wide / n, h := high * layer[2] * (0.62 + 0.24 * Sin(now * 7 + k * 2.1) + 0.14 * Sin(now * 11.3 + k * 4.7)), tip := cx + 2.2 * Sin(now * 5 + k * 1.7), half := layer[3] / 2
            DllCall("gdiplus\GdipStartPathFigure", "ptr", pa)
            DllCall("gdiplus\GdipAddPathBezier", "ptr", pa, "float", cx - half, "float", y, "float", cx - half * 1.1, "float", y - h * 0.5, "float", tip - 0.5, "float", y - h * 0.6, "float", tip, "float", y - h)
            DllCall("gdiplus\GdipAddPathBezier", "ptr", pa, "float", tip, "float", y - h, "float", tip + 0.5, "float", y - h * 0.6, "float", cx + half * 1.1, "float", y - h * 0.5, "float", cx + half, "float", y)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", pa)
        }
        GPath(gr, pa, layer[1]), DllCall("gdiplus\GdipDeletePath", "ptr", pa)
    }
    Loop [0, 3, 7][f] {                                         ; sparks
        k := A_Index * 0.37 + seed * 0.21, up := Mod(now * (0.7 + Mod(k, 0.5)) + k, 1), s := 2.4 * (1 - up)
        GFill(gr, 0xFFFFB347, x + wide * Mod(k * 2.7, 1) + 8 * up * Sin(k * 9), y - 5 - up * (high + 1), s, s, true)
    }
}
TextWide(gr, txt, size, font := "Segoe UI") {
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", font, "ptr", 0, "ptr*", &fam := 0), DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", 1, "int", 2, "ptr*", &fnt := 0)
    rc := Buffer(16, 0), NumPut("float", 9000, "float", 900, rc, 8), box := Buffer(16, 0), DllCall("gdiplus\GdipMeasureString", "ptr", gr, "wstr", txt, "int", -1, "ptr", fnt, "ptr", rc, "ptr", 0, "ptr", box, "ptr", 0, "ptr", 0)
    DllCall("gdiplus\GdipDeleteFont", "ptr", fnt), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fam)
    return NumGet(box, 8, "float")
}

; ---------------------------------------------------------------- the live leaderboard
; Only for people who logged in. What's sent: their name, stats, profile and finished games against bots.
; The key says which PC I am. It's made here, stays in the ini file, and is never shown to anybody.
NetStats() {
    s := MyStats()
    return s.xp "|" s.w "|" s.l "|" s.d "|" Min(s.run, s.w) "|" s.fast "|" Min(s.rooks, 10) "|" s.got "|" (Gm.running ? 1 : 0) "|" s.name
}

NetPush() {
    if (Net.state = "member" || Net.state = "waiting")
        Net.pushed := A_TickCount, Net.playing := Gm.running, NetSend("push", NetStats())
}

; A finished game, so friends can watch it.
NetGame(g) {
    if (!NetIn() || !(g.res ~= "^(Wins|Losses|Draws)$") || g.fen != "" || g.first != "w" || Together(g.start, "") != Together(StartBoard(), "") || g.moves.Length > 460)
        return
    top := 0, fav := ""
    for name in WinStyles
        if ((n := StyleCount(name, "Wins")) > top)
            top := n, fav := name
    NetSend("game", g.res "|" SubStr(RegExReplace(g.style, "[^A-Za-z :]"), 1, 40) "|" g.my "|" Together(g.moves) "`n" fav)
}

; Best first: by XP, or by the XP of this week.
NetRanked(week := false) {
    out := []
    Val_(s) => week ? (Net.info.Has(s.id) ? Net.info[s.id].week : 0) : s.xp
    for s in Net.list {
        if (week && !Val_(s))
            continue
        at := 1
        while (at <= out.Length && Val_(out[at]) >= Val_(s))
            at++
        out.InsertAt(at, s)
    }
    return out
}

; One at a time, without holding up the game. The newest of each kind is enough.
NetSend(op, arg := "", done := "", then := "") {
    if (BoardAt = "" || Net.key = "")
        return
    done := then ? then : done
    if Net.req {
        for i, x in Net.queue
            if (x[1] = op && (op = "push" || op = "look"))
                return x[2] := arg
        if (Net.queue.Length < 20)
            Net.queue.Push([op, arg, done])
        return
    }
    since := A_TickCount, Net.looked := A_TickCount, key := Net.key
    try {
        r := Net.req := ComObject("WinHttp.WinHttpRequest.5.1"), r.Open("POST", BoardAt, true)
        r.SetRequestHeader("Content-Type", "text/plain; charset=utf-8"), r.Send(op "`n" Net.key "`n" arg)
    } catch
        return Done_("")
    SetTimer Wait_, 150
    Wait_() {
        try here := r.WaitForResponse(0)
        catch
            here := -2
        if (!here && A_TickCount - since < 40000)
            return
        SetTimer Wait_, 0
        txt := ""
        try txt := here && here != -2 && r.Status = 200 ? r.ResponseText : ""
        if !here
            try r.Abort()
        Done_(txt)
    }
    Done_(txt) {
        Net.req := "", said := key = Net.key ? NetHeard(txt, op) : txt ~= "^ok\|" ? "ok" : "offline"   ; logged out meanwhile: nothing to take in
        if done
            try done(said)
            catch as e
                Note("Online: " e.Message " line " e.Line)
        if (Net.queue.Length && !Net.req)
            x := Net.queue.RemoveAt(1), NetSend(x[1], x[2], x[3])
    }
}

; Takes in an answer. Gives back "ok", or what went wrong.
NetHeard(txt, op := "") {
    l := StrSplit(Trim(txt, "`r`n "), "`n", "`r"), h := l.Length ? StrSplit(l[1], "|") : [""]
    if (h[1] != "ok" || h.Length != 4 || !(h[2] ~= "^(member|waiting|none|no)$")) {
        said := h[1] ~= "^(closed|full|bad|name|rude|taken|wrong|locked)$" ? h[1] : "offline"
        Net.bad := said = "offline" ? said : "", NetShow()
        return said
    }
    was := Net.state, boss := Net.owner, who := Net.user, Net.bad := "", Net.state := h[2] = "none" ? "" : h[2], Net.open := h[3] = "1", Net.owner := h[4] = "1", Net.list := [], Net.wait := [], Net.info := Map(), Net.heard := A_TickCount, Net.user := "", feed := [], inv := [], d := "", mine := "", Net.tell := "", Net.outs := [], Net.msg := "", Net.acts := [], Net.vip := Map(), Net.boost := 0, Net.party := "", due := []
    for x in l {
        p := StrSplit(x, "|")
        switch p[1] {
            case "A":
                if (p.Length = 2 && p[2] ~= "^[A-Za-z0-9_]{3,16}$")
                    Net.user := p[2]
            case "W":
                if (p.Length = 3 && p[2] ~= "^[0-9a-f]{12}$")
                    Net.wait.Push({id: p[2], name: CleanName(p[3])})
            case "K":
                if (p.Length = 3 && p[2] ~= "^[0-9a-f]{12}$")
                    Net.outs.Push({id: p[2], name: CleanName(p[3])})
            case "N":
                if (p.Length = 4 && AllNumbers(p, 2, 3))
                    Net.tell := {no: p[2], ago: Number(p[3]), txt: Trim(SubStr(RegExReplace(p[4], "[\x00-\x1F]"), 1, 240)), kind: 0, key: "Told"}
            case "M":
                if (p.Length = 4 && AllNumbers(p, 2, 3))
                    Net.msg := {no: p[2], ago: Number(p[3]), txt: Trim(SubStr(RegExReplace(p[4], "[\x00-\x1F]"), 1, 240)), kind: 1, key: "ToldMe"}
            case "Q":
                if (p.Length = 3 && AllNumbers(p, 2, 2) && p[3] ~= "^-?\d{1,6}$")
                    due.Push([Number(p[2]), Number(p[3])])
            case "B":
                if (p.Length = 3 && AllNumbers(p, 2, 3))
                    Net.boost := A_TickCount + Min(259200, Number(p[3])) * 1000, Net.boostNo := p[2]
            case "Y":
                if (p.Length = 3 && AllNumbers(p, 2, 3) && Number(p[3]) < 300)
                    Net.party := p[2]
            case "T":
                if (p.Length = 4 && p[2] ~= "^[0-9a-f]{12}$")
                    Net.vip[p[2]] := {gold: p[3] = "1", title: Trim(SubStr(RegExReplace(p[4], "[\x00-\x1F]"), 1, 20))}
            case "S":
                if (p.Length = 2 && AllNumbers(p, 2, 2))
                    Net.fresh := Number(p[2])
            case "Z":
                if (p.Length = 3 && AllNumbers(p, 2, 2) && Net.acts.Length < 12)
                    Net.acts.Push({ago: Number(p[2]), txt: SubStr(RegExReplace(p[3], "[\x00-\x1F]"), 1, 90)})
            case "P":
                if (p.Length != 14 || Net.list.Length >= 250 || !(p[2] ~= "^[0-9a-f]{12}$") || !AllNumbers(p, 3, 13))
                    continue
                s := {id: p[2], me: p[3] = "1", xp: Number(p[4]), w: Number(p[5]), l: Number(p[6]), d: Number(p[7]), run: Number(p[8]), fast: Number(p[9]), rooks: Number(p[10]), got: Number(p[11]), playing: p[12] = "1", ago: Number(p[13]), name: CleanName(p[14])}
                Net.list.Push(s)
                if s.me
                    mine := s, Net.id := s.id
            case "X":
                if (p.Length = 8 && AllNumbers(p, 3, 8))
                    Net.info[p[2]] := {pic: Min(11, Number(p[3])), col: Min(9, Number(p[4])), ban: Min(7, Number(p[5])), week: Number(p[6]), crowns: Number(p[7]), acc: Number(p[8]), fire: (p[4] ~= "^0\d") + 2 * (p[5] ~= "^0\d")}
            case "F":
                if (p.Length = 11 && AllNumbers(p, 2, 3) && AllNumbers(p, 7, 10) && feed.Length < 40)
                    feed.Push({no: p[2], ago: Number(p[3]), who: p[4], name: CleanName(p[5]), what: p[6], n: Number(p[7]), gg: Number(p[8]), crown: Number(p[9]), did: Number(p[10]), by: SubStr(p[11], 1, 200)})
            case "I":
                if (p.Length = 5)
                    inv.Push({name: CleanName(p[3]), chess: p[4] ~= "^[A-Za-z0-9_\-]{1,25}$" ? p[4] : ""})
            case "D":
                if (p.Length = 11 && AllNumbers(p, 3, 7))
                    d := {id: p[2], pic: Min(11, Number(p[3])), col: Min(9, Number(p[4])), ban: Min(7, Number(p[5])), crowns: Number(p[6]), days: Number(p[7]), style: RegExReplace(p[8], "[^A-Za-z ]"), chess: p[9] ~= "^[A-Za-z0-9_\-]{1,25}$" ? p[9] : "", badges: p[10] ~= "^[\d,]*$" ? p[10] : "", bio: SubStr(RegExReplace(p[11], "[\x00-\x1F]"), 1, 80), games: [], at: A_TickCount}
            case "G":
                if (d && p.Length = 6 && p[2] ~= "^\d+$" && p[6] ~= "^([a-h][1-8][a-h][1-8][nbrq]?)( [a-h][1-8][a-h][1-8][nbrq]?)*$" && p[5] ~= "^[wb]$" && d.games.Length < 5)
                    d.games.Push({ago: Number(p[2]), res: p[3], style: RegExReplace(p[4], "[^A-Za-z :]"), my: p[5], moves: StrSplit(p[6], " ")})
        }
    }
    if d
        Net.seen[d.id] := d
    if (mine && op = "login")
        last := IniRead(Ini, "Online", "LastUser", ""), NetTake(mine, last != "" && last != Net.user)
    else if (mine && op = "push")
        NetTake(mine)
    else if (mine && op = "signup" && mine.xp < XpNow())
        IniWrite(mine.xp, Ini, "Profile", "XP")
    else if (mine && op = "took" && Net.took = XpNow() && mine.xp != Net.took)
        IniWrite(mine.xp, Ini, "Profile", "XP")                 ; another PC of mine played last
    if (mine && due.Length && op != "took")
        GiftTake(due)
    LevelShow()
    if (Net.party != "" && IniRead(Ini, "Online", "Party", "") != Net.party)
        SetTimer(PartyShow, -500)
    Net.feed := feed
    for v in inv
        Net.inv.Push(v)
    NetLikes()
    if (Net.owner != boss)
        IniWrite(Net.owner ? 1 : 0, Ini, "Online", "Owner")
    if (Net.user != who)
        IniWrite(Net.user, Ini, "Online", "User")
    if (Net.state != was)
        IniWrite(Net.state, Ini, "Online", "State")
    if ((Net.owner != boss || Net.user != who || Net.state != was) && ProOpen() && !(op ~= "^(login|signup|logout|leave)$"))
        SetTimer(ProfileOpen.Bind(""), -10)                     ; other buttons now
    if (who != "" && Locked() && !(op ~= "^(login|signup|logout|leave)$"))
        SetTimer(LockNow, -20)                                  ; kicked, or the password was changed somewhere else
    NetShow()
    if Net.inv.Length
        SetTimer InviteShow, -300
    if TellNew()
        SetTimer TellShow, -600
    if mine
        SetTimer FireShare, -900
    return "ok"
}
AllNumbers(p, a, b) {
    Loop b - a + 1
        if !(p[a + A_Index - 1] ~= "^\d{1,10}$")
            return false
    return true
}

; Somebody sent a GG or a crown for something of mine since last time.
NetLikes() {
    now := Map(), first := !IsObject(Net.likes), new := []
    for f in Net.feed
        if (f.who = Net.id) {
            now[f.no] := f.gg + f.crown
            if (!first && f.gg + f.crown > (Net.likes.Has(f.no) ? Net.likes[f.no] : 0))
                by := StrSplit(f.by, ","), new.Push(["net", (by.Length ? by[by.Length] : "Someone") (f.crown > f.gg ? " gave you a crown" : " says GG"), "You " StrReplace(StrReplace(StrReplace(FeedText(f), "is now", "are now"), "has ", "have "), "did something", "")])
        }
    Net.likes := now
    if new.Length
        AwardShow(new, "YOUR FRIENDS")
}

ProOpen() {
    try return IsObject(ProWin) && WinExist("ahk_id " ProWin.Hwnd)
    return false
}
NetShow() {
    if ProOpen()
        try ProWin.fill()
    if (IsObject(Ui) && Ui.page = "admin")
        try AdmWin.fill()
}

; ---------------------------------------------------------------- announcements and the admin panel
; The popups: heading, colour, sign.
TellKinds() => [["ANNOUNCEMENT", "E3A52C", 0x265B], ["MESSAGE FOR YOU", "9B5CF0", 0x2709], ["A GIFT FOR YOU", "2FA56F", 0x2605], ["DOUBLE XP", "FF7A3C", 0x265E], ["FROM THE OWNER", "C23B45", 0x265F]]
; The one to show next. Older than a week isn't news any more.
TellNext() {
    if Net.gifts.Length
        return Net.gifts[1]
    all := [Net.msg]
    if BoostOn()
        h := Ceil((Net.boost - A_TickCount) / 3600000), all.Push({no: Net.boostNo, ago: 0, txt: "Double XP is on for the next " (h = 1 ? "hour" : h " hours") "! Every game counts twice.", kind: 3, key: "ToldBoost"})
    all.Push(Net.tell)
    for x in all
        if (IsObject(x) && x.txt != "" && x.ago < 604800 && IniRead(Ini, "Online", x.key, "") != x.no)
            return x
    return ""
}
TellNew() => IsObject(TellNext())
BoostOn() => Net.boost > A_TickCount
IsGold(id) => Net.vip.Has(id) && Net.vip[id].gold
TitleFor(id, xp) => Net.vip.Has(id) && Net.vip[id].title != "" ? Net.vip[id].title : TitleOf(LevelOf(xp))

; XP from the owner. Every gift has a number, so it's added once, and then the leaderboard hears that it was.
GiftTake(due) {
    key := "Gave" Net.id, last := Number(IniRead(Ini, "Online", key, 0)), top := last, n := 0
    for q in due
        n += q[1] > last ? q[2] : 0, top := Max(top, q[1])
    n := Max(-XpNow(), Min(9999999 - XpNow(), n))
    if (top > last)
        IniWrite(top, Ini, "Online", key), IniWrite(XpNow() + n, Ini, "Profile", "XP")
    if n
        Net.gifts.Push({no: "", ago: 0, key: "", kind: n > 0 ? 2 : 4, txt: n > 0 ? "The owner gave you " n " XP! You're level " LevelOf(XpNow()) " now." : "The owner took " (-n) " XP. You're level " LevelOf(XpNow()) " now."})
    Net.took := XpNow(), NetSend("took", top "`n" NetStats())
}

; Confetti over the app's own window. Never during a game.
PartyShow() {
    static on := false
    if (on || Net.party = "" || !IsObject(Ui) || IniRead(Ini, "Online", "Party", "") = Net.party)
        return
    if (Gm.running || Net.win)
        return SetTimer(PartyShow, -3000)
    IniWrite(Net.party, Ini, "Online", "Party")
    if (Ui.small || !DllCall("IsWindowVisible", "ptr", Ui.Hwnd) || DllCall("IsIconic", "ptr", Ui.Hwnd))
        return
    WinGetPos(&x, &y, &W, &H, "ahk_id " Ui.Hwnd), on := true, bits := [], cols := ["FFC93C", "4DF0A0", "FF5C7A", "3C8CE7", "B07CFF", "FF7A3C"], o := {w: W, h: H}
    bi := Buffer(40, 0), NumPut("uint", 40, "int", W, "int", -H, "ushort", 1, "ushort", 32, bi), o.dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
    o.dib := DllCall("CreateDIBSection", "ptr", o.dc, "ptr", bi, "uint", 0, "ptr*", &px := 0, "ptr", 0, "uint", 0, "ptr"), o.old := DllCall("SelectObject", "ptr", o.dc, "ptr", o.dib, "ptr")
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", W, "int", H, "int", W * 4, "int", 0xE200B, "ptr", px, "ptr*", &bmp := 0), DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &gr := 0), o.bmp := bmp, o.gr := gr
    Loop 150
        bits.Push([Random(0, W), Random(-H, 0), Random(35, 80) / 100 * H, Random(6, 14) * W / 1100, cols[Mod(A_Index, 6) + 1], Random(0, 628) / 100])
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020 -DPIScale", "Chess Player - Confetti"), DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11), g.Show(Format("x{} y{} w{} h{} NoActivate", x, y, W, H)), t0 := A_TickCount
    SetTimer Fall_, 25
    Fall_() {
        s := (A_TickCount - t0) / 1000
        if (s > 4.2 || Gm.running) {
            SetTimer Fall_, 0
            on := false, g.Destroy(), DllCall("gdiplus\GdipDeleteGraphics", "ptr", o.gr), DllCall("gdiplus\GdipDisposeImage", "ptr", o.bmp), DllCall("SelectObject", "ptr", o.dc, "ptr", o.old), DllCall("DeleteObject", "ptr", o.dib), DllCall("DeleteDC", "ptr", o.dc)
            return
        }
        DllCall("gdiplus\GdipGraphicsClear", "ptr", o.gr, "uint", 0)
        for b in bits
            GFill(o.gr, Argb(b[5]), b[1] + 26 * Sin(s * 2.4 + b[6]), b[2] + b[3] * s, b[4], Max(2, b[4] * 1.5 * Abs(Cos(s * 5 + b[6]))))
        WinPut(o, g.Hwnd, s > 3.5 ? (4.2 - s) / 0.7 : 1)
    }
}

; A crooked line of light, with a glow around it.
Bolt(gr, x1, y1, x2, y2, col, thick, bits := 9) {
    x := x1, y := y1, pts := [[x, y]], far := (Abs(x2 - x1) + Abs(y2 - y1)) / bits * 0.42
    Loop bits
        k := A_Index / bits, x := x1 + (x2 - x1) * k + (A_Index < bits ? Random(-far, far) : 0), y := y1 + (y2 - y1) * k + (A_Index < bits ? Random(-far, far) / 3 : 0), pts.Push([x, y])
    for l in [[thick * 5, 0x26000000 | col], [thick * 2.4, 0x70000000 | col], [thick, 0xFFFFFFFF]]
        Loop bits
            GLine(gr, l[2], l[1], pts[A_Index][1], pts[A_Index][2], pts[A_Index + 1][1], pts[A_Index + 1][2])
    return pts
}

; The popup's picture.
TellDraw(gr, W, H, kind, txt, size := 15) {
    T := Ui.T, k := TellKinds()[kind + 1], GFill(gr, Argb(T.card), 0, 0, W, H), GText(gr, Chr(k[3]), W - 130, H - 118, 130, 130, 0x14FFFFFF, 110, "Segoe UI Symbol")
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 3)            ; no soft edges here, they show as stripes
    Loop 48
        GFill(gr, Argb(k[2], 170 - A_Index * 3), (A_Index - 1) * W / 48, 0, W / 48, 46)
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4)
    GFill(gr, Argb(k[2]), 0, 0, W, 3), GFill(gr, 0x30FFFFFF, 14, 9, 30, 30, true)
    GText(gr, Chr(k[3]), 14, 8, 30, 30, 0xFFFFFFFF, 18, "Segoe UI Symbol"), GText(gr, k[1], 54, 4, W - 70, 40, 0xFFFFFFFF, 16, , 0, 1)
    GSoft(gr, txt, 16, 58, W - 32, H - 62, Argb(T.txt), size)
}
; Text that isn't bold, over as many lines as it needs.
GSoft(gr, txt, x, y, w, h, argb, size) {
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &fam := 0), DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", 0, "int", 2, "ptr*", &fnt := 0)
    DllCall("gdiplus\GdipCreateStringFormat", "int", 0, "int", 0, "ptr*", &fmt := 0), DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br := 0)
    rc := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, rc), DllCall("gdiplus\GdipDrawString", "ptr", gr, "wstr", txt, "int", -1, "ptr", fnt, "ptr", rc, "ptr", fmt, "ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", br), DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fmt), DllCall("gdiplus\GdipDeleteFont", "ptr", fnt), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fam)
}

; Waits for the game to end and for other popups to close.
TellShow() {
    x := TellNext()
    if (!IsObject(x) || !IsObject(Ui))
        return
    if (Gm.running || Net.win || Upd.win)
        return SetTimer(TellShow, -4000)
    W := 380, body := 21 * Ceil(StrLen(x.txt) / 40 + 0.4) + 10, H := 62 + body, up := 0
    g := Net.win := ZGui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Announcement", Min(1.25, Ui.z)), g.BackColor := Ui.T.card
    pic := g.AddPicture(Format("x0 y0 w{} h{}", W, H)), bg := GBegin(W, H, g.z), TellDraw(bg[2], W, H, x.kind, x.txt), GEnd(pic, bg)
    g.SetFont("s10 Bold cFFFFFF", "Segoe UI"), ok := g.AddText(Format("x16 y{} w{} h34 Center +0x200 Background{}", H + 2, W - 32, TellKinds()[x.kind + 1][2]), "OK"), ok.OnEvent("Click", (*) => Gone_())
    w2 := Round(W * g.z), h2 := Round((H + 50) * g.z), at := UpdateSpot(w2, h2), DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    WinSetTransparent(0, g.Hwnd), g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2] + 36, w2, h2)), PopupSeen(g), SetTimer(Rise_, 15)
    Rise_() {                                                   ; slides up into place
        k := Min(1, ++up / 14), k := 1 - (1 - k) ** 3
        try g.Move(at[1], Round(at[2] + 36 * (1 - k))), WinSetTransparent(Round(255 * k), g.Hwnd)
        catch
            up := 14
        if (up >= 14)
            SetTimer Rise_, 0
    }
    Gone_() {
        if (x.key != "")
            IniWrite(x.no, Ini, "Online", x.key)
        else if Net.gifts.Length
            Net.gifts.RemoveAt(1)
        g.Destroy(), Net.win := ""
        if (x.key = "ToldMe")
            NetSend("read", x.no)
        SetTimer(InviteShow, -400), SetTimer(TellShow, -900)
    }
}

; Only for the owner's account. Hiding it is just looks: the leaderboard itself refuses all of this from anybody else.
AdminPage() {
    global AdmWin
    if !Net.owner
        return ProfileOpen()
    T := Ui.T, W := PageStart("admin", 880, 720), AdmWin := W, W.BackColor := T.bg, rows := [], page := 0, pick := "", sums := [0, 0, 0, 0, 0], shown := [0, 0, 0, 0, 0], tick := 0, counting := false, fire := [], said_ := "", over := 0, hot := 0, boom := {txt: "", col: "", at: -999}, spin := 0
    Lab(x, y, txt, wide := 400) => (W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y{} w{} h16", x, y, wide), txt))
    Btn(x, y, wide, label, fn, high := 34) => (W.SetFont("s10 Bold c" T.txt, "Segoe UI"), UiBtn(W, x, y, wide, high, label, fn, T.btn, T.btnH))
    top := W.AddPicture("x24 y14 w832 h112"), tiles := W.AddPicture("x24 y136 w832 h60")
    back := GBegin(832, 112, W.z), Back_(back[2]), DllCall("gdiplus\GdipDeleteGraphics", "ptr", back[2]), back := back[1]
    Loop 70
        fire.Push([Random(0, 832), Random(0, 100), Random(14, 40) / 10, Random(6, 17), Random(26, 74)])
    ; every command: what it's called, colour, sign, and what to type
    cmds := [["xp+", "GIVE XP", "2FD08A", 0x25B2, "Type an amount, like 500. They get that much XP."], ["xp-", "TAKE XP", "FF5C6C", 0x25BC, "Type an amount, like 500. They lose that much XP."], ["title", "SET TITLE", "B07CFF", 0x270E, "Type a title of up to 20 letters. Empty takes it away."]
        , ["gift", "GIVE CROWN", "FFC93C", 0x265B, "Puts one more crown by their name."], ["ungift", "TAKE CROWN", "FF5C6C", 0x2655, "Takes one crown away."], ["gold", "GOLD NAME", "FFC93C", 0x2726, "Makes their name gold. Press it again for a normal one."]
        , ["dm", "MESSAGE", "B07CFF", 0x2709, "Type a message. Only they see it."], ["open", "PROFILE", "8E99B3", 0x263A, "Opens their profile."], ["kick", "KICK", "FF5C6C", 0x2716, "They can't log in until you bring them back."], ["luck", "RANDOM", "4DF0A0", 0x2684, "Picks a random player who's online. Good for giveaways."]
        , ["give", "XP FOR ALL", "2FD08A", 0x25B2, "Type an amount. Every player gets that much XP."], ["boost", "DOUBLE XP", "FF8A3C", 0x2694, "Type how many hours, 1 to 72. Every game counts twice."]
        , ["party", "CONFETTI", "FF6FB5", 0x2744, "Confetti for everyone who has Chess Player open."], ["tell", "ANNOUNCE", "FFC93C", 0x266B, "Type what you want to say. Every player gets it."], ["down", "TAKE DOWN", "8E99B3", 0x2715, "Takes your announcement down."], ["signs", "SIGN-UPS", "8E99B3", 0x2714, "Lets new players sign up, or not."]]

    Lab(24, 206, "AMOUNT OR TEXT", 200), W.SetFont("s12 Norm c" T.txt, "Segoe UI"), box := W.AddEdit("x24 y224 w404 h30 -E0x200 Limit240 Background" T.card, ""), SendMessage(0x1501, 1, StrPtr("500, King of Bots, good game..."), box)
    for i, n in [100, 500, 1000, 5000, 10000]
        Btn(24 + (i - 1) * 82, 260, 76, n, Put_.Bind(n), 24)
    pad := W.AddPicture("x24 y292 w404 h326"), pad.OnEvent("Click", (*) => (i := Under_(), i ? Cmd_(cmds[i][1]) : 0)), pad.OnEvent("DoubleClick", (*) => 0)
    Lab(24, 624, "WHAT YOU DID LATELY"), logs := W.AddPicture("x24 y642 w404 h60")
    card := W.AddPicture("x452 y206 w404 h104"), Lab(452, 320, "PLAYERS", 200), Btn(784, 314, 34, Chr(0x25B2), (*) => (page := Max(0, page - 1), Rows_()), 22), Btn(822, 314, 34, Chr(0x25BC), (*) => (page++, Rows_()), 22)
    list := W.AddPicture("x452 y340 w404 h273"), list.OnEvent("Click", Hit_), list.OnEvent("DoubleClick", (*) => 0)
    W.SetFont("s10 Bold c" T.acc, "Segoe UI"), line := W.AddText("x452 y622 w404 h40", ""), now := Lab(452, 676, "", 290), Btn(756, 668, 100, "BACK", (*) => NavGo("profile"))

    Say_(txt) {
        said_ := txt
        try line.Value := StrReplace(txt, "&", "&&")
    }
    Boom_(txt, col := "FFC93C") => boom := {txt: txt, col: col, at: tick}
    ; ---- the moving part: the banner, and the numbers counting up
    Back_(gr) {
        local i, k
        Loop 104
            k := Abs((A_Index - 1) / 104 - 0.45), GFill(gr, 0xFF000000 | Round(14 + 70 * k) << 16 | Round(8 + 8 * k) << 8 | Round(14 + 14 * k), (A_Index - 1) * 8, 0, 9, 112)
        Loop 42 {
            i := A_Index
            Loop 6
                if Mod(i + A_Index, 2)
                    GFill(gr, 0x0BFFFFFF, (i - 1) * 20, (A_Index - 1) * 20, 20, 20)
        }
        Loop 14
            GFill(gr, 0x10FF7A1C, 60 - A_Index * 9, 50 - A_Index * 9, A_Index * 18, A_Index * 18, true)
    }
    Banner_(gr) {
        local i, s, x, y, a, k, age := tick - boom.at, big, c
        BackDraw(gr, W, 24, 14, 832, 112), GClip(gr, 832, 112, 14), DllCall("gdiplus\GdipDrawImageRect", "ptr", gr, "ptr", back, "float", 0, "float", 0, "float", 832, "float", 112)
        for i, s in fire {                                      ; flames: big and red low down, small and yellow on top
            k := Mod(s[2] + tick * s[3], 100) / 100, y := 116 - k * s[5], a := s[4] * (1 - k * 0.8), x := s[1] + 7 * Sin(tick / 8 + i) * k
            GFill(gr, Round(120 * (1 - k)) << 24 | (k < 0.25 ? 0xFFD24A : k < 0.55 ? 0xFF8A1E : 0xE0301A), x - a, y - a, a * 2, a * 2, true)
        }
        k := Mod(tick, 130)                                     ; lightning now and then, and when a command lands
        if (k < 7 || age < 9)
            x := age < 9 ? 560 : 420 + Mod(tick // 130 * 173, 230), GFill(gr, (age < 9 ? 60 - age * 6 : 26) << 24 | 0xBFD4FF, 0, 0, 832, 112), Bolt(gr, x + 40, -4, x - 30, 112, 0x6FA8FF, 2, 8), Bolt(gr, x, 50, x + 70, 108, 0x6FA8FF, 1, 5)
        a := 2.5 * Sin(tick / 11), GText(gr, Chr(0x265B), 14, 4 + a, 100, 100, 0xA0000000, 78, "Segoe UI Symbol"), GText(gr, Chr(0x265B), 10, a, 100, 100, 0xFFFFC93C, 78, "Segoe UI Symbol")
        if (age < 56 && boom.txt != "") {                       ; slams in
            c := Integer("0x" boom.col), k := Min(1, age / 5), big := Min(42, 1050 / Max(10, StrLen(boom.txt))) * (2.2 - 1.2 * k), a := Round(255 * Min(1, (56 - age) / 10)), x := age < 12 ? Random(-4, 4) : 0
            Loop 3
                s := (age - A_Index * 2) * 24, s > 0 && s < 700 ? (GFill(gr, Round(34 * (1 - s / 700)) << 24 | c, 470 - s, 56 - s / 2, s * 2, s, true)) : 0
            GText(gr, boom.txt, 118 + x + 4, 5, 700, 104, Round(a * 0.7) << 24, big, "Segoe UI Black"), GText(gr, boom.txt, 118 + x, 0, 700, 104, a << 24 | c, big, "Segoe UI Black")
        } else {
            GText(gr, "ADMIN PANEL", 124, 23, 460, 46, 0xD0000000, 40, "Segoe UI Black", 0, 1), GText(gr, "ADMIN PANEL", 120, 19, 460, 46, 0xFFFFFFFF, 40, "Segoe UI Black", 0, 1), GText(gr, "You run this place, " Net.user ".", 124, 66, 460, 24, 0xFFFFD98A, 15, , 0, 1)
            a := Round(120 + 100 * Sin(tick / 9)), GRound(gr, 0xB0000000, 676, 34, 132, 36, 0.1), GFill(gr, a << 24 | 0xFF3B30, 688, 43, 18, 18, true), GFill(gr, 0xFFFF5A3C, 692, 47, 10, 10, true), GText(gr, "OWNER", 712, 34, 92, 36, 0xFFFFFFFF, 16)
        }
        GFill(gr, 0xFFFF8A1E, 0, 109, 832, 3)
    }
    Tiles_(gr) {
        local i, b, x
        BackDraw(gr, W, 24, 136, 832, 60)
        for i, b in [["PLAYERS", "3C8CE7", 0x265F], ["ONLINE NOW", "4DF0A0", 0x25CF], ["PLAYING NOW", "FF7A3C", 0x265E], ["GAMES PLAYED", "E3B23C", 0x265C], ["NEW THIS WEEK", "B07CFF", 0x2605]] {
            x := (i - 1) * 168, GRound(gr, Argb(b[2], 60), x, 0, 160, 60, 0.1), GRound(gr, Argb(T.card), x + 1, 1, 158, 58, 0.1), GFill(gr, Argb(b[2]), x + 14, 58, 132, 2)
            GText(gr, Chr(b[3]), x + 112, 6, 44, 46, Argb(b[2], i = 2 ? Round(150 + 100 * Sin(tick / 9)) : 130), 32, "Segoe UI Symbol")
            GText(gr, String(Round(shown[i])), x + 16, 3, 110, 34, Argb(T.txt), 26, , 0, 1), GText(gr, b[1], x + 16, 37, 130, 16, Argb(T.dim), 10, , 0, 1)
        }
    }
    ; ---- the buttons, all in one picture
    Spot_(i) => i <= 10 ? [Mod(i - 1, 5) * 81.6, 18 + (i - 1) // 5 * 86, 77.6, 80] : [Mod(i - 11, 3) * 136, 216 + (i - 11) // 3 * 56, 132, 51]      ; where, and how big
    Name_(i) {
        local s := Picked_()
        switch cmds[i][1] {
            case "kick": return s && s.out ? "BRING BACK" : "KICK"
            case "gold": return s && IsGold(s.id) ? "NORMAL NAME" : "GOLD NAME"
            case "boost": return BoostOn() ? "STOP 2x XP" : "DOUBLE XP"
            case "signs": return Net.open ? "SIGN-UPS ON" : "SIGN-UPS OFF"
        }
        return cmds[i][2]
    }
    Pad_(gr) {
        local i, c, at, h, me := Picked_(), lit, dead, k, tall, ink, txt_
        BackDraw(gr, W, 24, 292, 404, 326), GText(gr, me ? "TO " StrUpper(me.name) : "TO ONE PLAYER (CLICK ONE IN THE LIST)", 0, 0, 404, 14, Argb(me ? T.acc : T.dim), 11, , 0, 1), GText(gr, "TO EVERYONE", 0, 197, 404, 14, Argb(T.dim), 11, , 0, 1)
        for i, c in cmds {
            at := Spot_(i), h := at[4], lit := i = over, dead := i < 10 && !me, k := i = hot ? 190 : lit ? 130 : dead ? 16 : 52, tall := h > 60
            GPill(gr, at[1] + 0.5, at[2] + 0.5, at[3] - 1, h - 1, 11, 0xE6000000 | Skin.Lite(T.card, 0.07), 0xE6000000 | Skin.Lite(T.card, -0.2)), GPill(gr, at[1] + 0.5, at[2] + 0.5, at[3] - 1, h - 1, 11, Argb(c[3], k), Argb(c[3], k // 5)), GEdge(gr, at[1] + 1, at[2] + 1, at[3] - 2, h - 2, 11, Argb(c[3], lit || i = hot ? 255 : dead ? 40 : 110), lit ? 2 : 1)
            ink := Argb(lit ? "FFFFFF" : c[3], dead && !lit ? 90 : 255), txt_ := Argb(T.txt, dead && !lit ? 110 : 255)
            if tall
                GText(gr, Chr(c[4]), at[1], at[2] + 8, at[3], 40, ink, 31, "Segoe UI Symbol"), GText(gr, Name_(i), at[1] - 4, at[2] + h - 26, at[3] + 8, 18, txt_, 10.5)
            else
                GText(gr, Chr(c[4]), at[1] + 4, at[2], 38, h, ink, 24, "Segoe UI Symbol"), GText(gr, Name_(i), at[1] + 42, at[2], at[3] - 42, h, txt_, 11.5, , 0, 1)
        }
    }
    Under_() {                                                  ; which one the mouse is on
        local p := Buffer(8), i, at, x, y
        DllCall("GetCursorPos", "ptr", p)
        if (DllCall("WindowFromPoint", "int64", NumGet(p, 0, "int64"), "ptr") != pad.Hwnd)
            return 0
        DllCall("ScreenToClient", "ptr", pad.Hwnd, "ptr", p), x := NumGet(p, 0, "int") / W.z, y := NumGet(p, 4, "int") / W.z
        Loop cmds.Length {
            at := Spot_(i := A_Index)
            if (x >= at[1] && x < at[1] + at[3] && y >= at[2] && y < at[2] + at[4])
                return i
        }
        return 0
    }
    Set_(ctl, wide, high, fn) => (bg := GBegin(wide, high, W.z), fn(bg[2]), GEnd(ctl, bg))
    Onto_(ctl, wide, high, fn) {                                ; straight onto the page in one go, so it doesn't flicker
        local bg := GBegin(wide, high, W.z), dc, g2
        fn(bg[2]), dc := DllCall("GetDC", "ptr", ctl.Hwnd, "ptr"), DllCall("gdiplus\GdipCreateFromHDC", "ptr", dc, "ptr*", &g2 := 0)
        DllCall("gdiplus\GdipDrawImageRectI", "ptr", g2, "ptr", bg[1], "int", 0, "int", 0, "int", Round(wide * W.z), "int", Round(high * W.z))
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g2), DllCall("ReleaseDC", "ptr", ctl.Hwnd, "ptr", dc), DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    }
    Move_() {
        local i, v, far := false, was
        if (!IsObject(Ui) || AdmWin != W || Ui.cur != W) {      ; another page is open
            SetTimer(Move_, 0)
            if back
                DllCall("gdiplus\GdipDisposeImage", "ptr", back), back := 0
            return
        }
        if (Gm.running || Ui.small || DllCall("IsIconic", "ptr", Ui.Hwnd))
            return                                              ; not while it has better things to do
        tick++, was := counting
        for i, v in sums
            if (Abs(v - shown[i]) > 0.4)
                shown[i] += (v - shown[i]) * 0.16, far := true
            else
                shown[i] := v
        try {
            Onto_(top, 832, 112, Banner_)
            if (was && !far)
                Still_()
            counting := far
            if (far || Mod(tick, 3) = 0)
                Onto_(tiles, 832, 60, Tiles_)
            if ((i := Under_()) != over)
                over := i, Set_(pad, 404, 326, Pad_), line.Value := i ? cmds[i][5] : StrReplace(said_, "&", "&&")
        }
    }
    Still_() => (Set_(top, 832, 112, Banner_), Set_(tiles, 832, 60, Tiles_))      ; what Windows puts back when something was over the page
    ; ---- commands
    Put_(n, *) {
        box.Value := n
    }
    Text_() => Trim(RegExReplace(box.Value, "[\x00-\x1F|]+", " "))
    Num_() => RegExMatch(StrReplace(StrReplace(Text_(), ","), " "), "i)^\+?(\d{1,6})(xp)?$", &m) ? Number(m[1]) : 0
    Sure_(txt) => MsgBox(txt, "Chess Player", "YesNo 0x40000 Owner" Ui.Hwnd) = "Yes"
    Cool_() {
        hot := 0
        if (AdmWin = W && Ui.cur = W)
            Set_(pad, 404, 326, Pad_)
    }
    Do_(op, arg, good, big, col := "FFC93C", wipe := true) {
        Say_("Doing it..."), NetSend(op, arg, , Said_)
        Said_(said) {
            if (AdmWin != W)
                return
            if (said = "ok" && wipe)
                try box.Value := ""
            if (said = "ok")
                Boom_(big, col)
            Say_(said = "ok" ? good : NetWhy(said))
        }
    }
    Cmd_(what, *) {
        local s := Picked_(), n := Num_(), txt := Text_(), nm, when, i, c
        if spin
            return
        for i, c in cmds
            if (c[1] = what)
                hot := i
        Set_(pad, 404, 326, Pad_), SetTimer(Cool_, -220)
        switch what {                                           ; for everyone
            case "luck": return Luck_()
            case "signs": return Do_("open", Net.open ? 0 : 1, Net.open ? "Nobody new can sign up." : "New players can sign up.", Net.open ? "SIGN-UPS CLOSED" : "SIGN-UPS OPEN", Net.open ? "FF5C6C" : "4DF0A0", false)
            case "party": return Do_("party", "", "Confetti! Everyone with Chess Player open sees it within a few minutes.", "CONFETTI!", "FF6FB5", false)
            case "down": return Do_("tell", "", "It's down. Anyone who hasn't seen it yet won't.", "TAKEN DOWN", "C9D2E6", false)
            case "give":
                if !n
                    return Say_("Type how much XP in the box first, like 500.")
                return Sure_("Give every player " n " XP?") ? Do_("give", "all`n" n, n " XP for everyone!", "+" n " XP FOR ALL", "4DF0A0") : 0
            case "boost":
                if BoostOn()
                    return Do_("boost", "0", "Double XP is off again.", "DOUBLE XP OFF", "C9D2E6", false)
                if (n < 1 || n > 72)
                    return Say_("Type how many hours in the box first, 1 to 72.")
                return Do_("boost", n, "Double XP is on for " n (n = 1 ? " hour!" : " hours!"), "DOUBLE XP ON", "FF8A3C")
            case "tell":
                if (txt = "")
                    return Say_("Type your announcement in the box first.")
                return Sure_("Send this to every player?`n`n" txt) ? Do_("tell", txt, "Sent! Everyone gets it within about 2 minutes, or when their game ends.", "SENT TO ALL") : 0
        }
        if !s
            return Say_("Click a player in the list first.")
        nm := StrUpper(s.name), when := s.me ? "." : " It lands within about 2 minutes, or next time they open Chess Player."
        if (what = "kick" && s.out)
            return Do_("yes", s.id, s.name " can play again.", nm " IS BACK", "4DF0A0", false)
        if s.out
            return Say_(s.name " is kicked. Bring them back first.")
        if (what = "open")
            return PersonOpen(s.id)
        if (s.me && what ~= "^(gift|ungift|dm|kick)$")
            return Say_("That one doesn't work on yourself, boss.")
        switch what {
            case "xp+", "xp-":
                if !n
                    return Say_("Type how much XP in the box first, like 500.")
                Do_("give", s.id "`n" (what = "xp-" ? -n : n), n " XP " (what = "xp-" ? "taken from " : "for ") s.name (what = "xp-" ? "." : "!") when, (what = "xp-" ? "-" : "+") n " XP", what = "xp-" ? "FF5C6C" : "4DF0A0")
            case "title":
                if (StrLen(txt) > 20)
                    return Say_("Titles are 20 letters at most.")
                Do_("title", s.id "`n" txt, txt = "" ? s.name " has their normal title again." : s.name " is now " Chr(0x201C) txt Chr(0x201D) ".", txt = "" ? "TITLE GONE" : StrUpper(txt), "C9A6FF")
            case "gold": Do_("gold", s.id, s.name (IsGold(s.id) ? "'s name is normal again." : " has a gold name now."), IsGold(s.id) ? nm : nm " IS GOLD", IsGold(s.id) ? "FFFFFF" : "FFC93C", false)
            case "gift": Do_("gift", s.id, s.name " got a crown.", "CROWN FOR " nm, , false)
            case "ungift":
                if !(Net.info.Has(s.id) && Net.info[s.id].crowns)
                    return Say_(s.name " has no crown to take.")
                Do_("ungift", s.id, "Took a crown from " s.name ".", "CROWN GONE", "FF5C6C", false)
            case "dm":
                if (txt = "")
                    return Say_("Type your message in the box first.")
                Do_("dm", s.id "`n" txt, "Sent to " s.name ". Only they can see it.", "MESSAGE SENT", "C9A6FF")
            case "kick":
                if Sure_("Kick " s.name "? They can't log in again until you bring them back.")
                    Do_("kick", s.id, s.name " is kicked.", nm " KICKED", "FF5C6C", false)
        }
    }
    Luck_() {                                                   ; runs through the players, slower and slower
        local i, x, on := [], left, wait
        for i, x in rows
            if (!x.me && !x.out && x.ago < 600)
                on.Push(x.id)
        if !on.Length
            return Say_("Nobody else is online right now.")
        spin := 1, left := 20 + Random(0, on.Length - 1), wait := 45, i := 0, Say_("Picking someone..."), SetTimer(Hop_, -10)
        Hop_() {
            local j, y
            if (AdmWin != W || Ui.cur != W)
                return
            i := Mod(i, on.Length) + 1, pick := on[i], left--, wait *= 1.1
            for j, y in rows
                if (y.id = pick)
                    page := (j - 1) // 7
            Rows_(), Card_()
            if left
                return SetTimer(Hop_, -Round(wait))
            spin := 0, y := Picked_(), Set_(pad, 404, 326, Pad_)
            if y
                Boom_("WINNER: " StrUpper(y.name), "4DF0A0"), Say_("The winner is " y.name "! Now give them something.")
        }
    }
    ; ---- the players
    Picked_() {
        local x
        for x in rows
            if (x.id = pick)
                return x
        return ""
    }
    Face_(id) => Net.info.Has(id) ? Net.info[id] : {pic: 0, col: 8, ban: 0, crowns: 0, week: 0}
    Card_() {                                                   ; the one you picked, big
        local s := Picked_(), bg := GBegin(404, 104, W.z), gr := bg[2], x, l, k
        if s {
            x := Face_(s.id), l := LevelOf(s.xp), k := (s.xp - XpFor(l)) / (XpFor(l + 1) - XpFor(l)), BackDraw(gr, W, 452, 206, 404, 104), GClip(gr, 404, 104, 14), BannerDraw(gr, x.ban, 404, 104), GFill(gr, 0x90000000, 0, 0, 404, 104)
            GFill(gr, Argb(IsGold(s.id) ? "FFC93C" : T.acc), 13, 13, 78, 78, true), GFill(gr, 0xFF101218, 16, 16, 72, 72, true), Avatar(gr, x.pic, s.out ? 8 : x.col, 19, 19, 66, LevelOf(s.xp))
            GText(gr, s.name (x.crowns ? "  " Chr(0x265B) (x.crowns > 1 ? x.crowns : "") : ""), 104, 10, 290, 32, IsGold(s.id) ? 0xFFFFC93C : 0xFFFFFFFF, 24, "Segoe UI Symbol", 0, 1)
            GText(gr, s.out ? "Kicked. Can't log in." : "Level " l "  " Chr(0xB7) "  " TitleFor(s.id, s.xp), 104, 42, 290, 18, 0xFFE4E8F2, 13, , 0, 1)
            if !s.out
                GRound(gr, 0x90000000, 104, 65, 284, 9, 0.1), GRound(gr, Argb(T.acc), 104, 65, Max(1, 284 * k), 9, 0.1), GText(gr, s.xp " XP", 104, 78, 120, 18, 0xFFE4E8F2, 12, , 0, 1), GText(gr, s.w (s.w = 1 ? " win" : " wins") "  " Chr(0xB7) "  " x.week " XP this week", 200, 78, 188, 18, 0xFFE4E8F2, 12, , 2, 1)
        } else
            PanelBack(gr, W, 452, 206, 404, 104), GText(gr, Chr(0x265F), 14, 14, 76, 76, Argb(T.dim, 110), 56, "Segoe UI Symbol"), GText(gr, "Nobody picked", 104, 26, 290, 28, Argb(T.txt), 20, , 0, 1), GText(gr, "Click a player in the list.", 104, 54, 290, 20, Argb(T.dim), 13, , 0, 1)
        GEnd(card, bg)
    }
    Rows_() {
        local i, s, x, y, col, bg, gr
        page := Max(0, Min(page, Ceil(rows.Length / 7) - 1)), bg := GBegin(404, 273, W.z), gr := bg[2], PanelBack(gr, W, 452, 340, 404, 273)
        if !rows.Length
            GText(gr, "Getting them...", 0, 110, 404, 40, Argb(T.dim), 15)
        Loop Min(7, rows.Length - page * 7) {
            s := rows[page * 7 + A_Index], y := (A_Index - 1) * 39, x := Face_(s.id), col := s.out ? "FF6B6B" : s.playing ? "FF9A4D" : s.ago < 600 ? "4DF0A0" : T.dim
            if (s.id = pick)
                GFill(gr, Argb(T.acc, 46), 0, y, 404, 38), GFill(gr, Argb(T.acc), 0, y, 4, 38)
            GFill(gr, Argb(T.line), 0, y + 38, 404, 1), Avatar(gr, x.pic, s.out ? 8 : x.col, 12, y + 4, 30, LevelOf(s.xp)), GFill(gr, Argb(T.card), 32, y + 23, 13, 13, true), GFill(gr, Argb(col), 34, y + 25, 9, 9, true)
            GText(gr, s.name (s.me ? "  (you)" : "") (x.crowns ? "  " Chr(0x265B) (x.crowns > 1 ? x.crowns : "") : ""), 54, y + 3, 210, 18, Argb(s.out ? T.dim : IsGold(s.id) ? "FFC93C" : T.txt), 14, "Segoe UI Symbol", 0, 1)
            GText(gr, s.out ? "Can't log in" : "Level " LevelOf(s.xp) "  " Chr(0xB7) "  " TitleFor(s.id, s.xp) "  " Chr(0xB7) "  " s.w (s.w = 1 ? " win" : " wins"), 54, y + 20, 230, 15, Argb(T.dim), 11, , 0, 1)
            GText(gr, s.out ? "KICKED" : s.playing ? "PLAYING" : s.ago < 600 ? "ONLINE" : Ago(s.ago) " ago", 284, y, 108, 38, Argb(col), 12, , 2, 1)
        }
        GEnd(list, bg)
    }
    Hit_(*) {
        local p := Buffer(8)
        DllCall("GetCursorPos", "ptr", p), DllCall("ScreenToClient", "ptr", list.Hwnd, "ptr", p), At_(NumGet(p, 4, "int") / W.z)
    }
    At_(y) {
        local i := page * 7 + Floor(y / 39) + 1
        if (spin || i < 1 || i > rows.Length)
            return
        pick := rows[i].id, Rows_(), Card_(), Set_(pad, 404, 326, Pad_), Say_(rows[i].name " picked.")
    }
    Fill_() {
        local i, s, at, a, bg, on := 0, live := 0, games := 0
        if !Net.owner
            return SetTimer(NavGo.Bind("profile"), -10)
        rows := []
        for s in Net.list {
            on += s.ago < 600, live += s.playing, games += s.w + s.l + s.d, at := 1
            while (at <= rows.Length && (rows[at].playing > s.playing || rows[at].playing = s.playing && rows[at].ago <= s.ago))
                at++
            rows.InsertAt(at, {id: s.id, name: s.name, me: s.me, xp: s.xp, w: s.w, ago: s.ago, playing: s.playing, out: false})
        }
        for s in Net.outs
            rows.Push({id: s.id, name: s.name, me: false, xp: 0, w: 0, ago: 0, playing: false, out: true})
        sums := [Net.list.Length, on, live, games, Net.fresh], Rows_(), Card_(), Set_(pad, 404, 326, Pad_)
        if (Gm.running || Ui.small)
            shown := sums.Clone(), Still_()
        now.Value := IsObject(Net.tell) && Net.tell.txt != "" ? "UP NOW: " StrReplace(SubStr(Net.tell.txt, 1, 34), "&", "&&") (StrLen(Net.tell.txt) > 34 ? "..." : "") : "NOTHING IS UP RIGHT NOW"
        bg := GBegin(404, 60, W.z), PanelBack(bg[2], W, 24, 642, 404, 60)
        if !Net.acts.Length
            GText(bg[2], "Nothing yet.", 12, 0, 380, 60, Argb(T.dim), 12, , 0, 1)
        for i, a in Net.acts
            if (i < 4)
                GText(bg[2], StrLen(a.txt) > 50 ? SubStr(a.txt, 1, 48) "..." : a.txt, 12, 5 + (i - 1) * 17, 320, 17, Argb(i = 1 ? T.txt : T.dim), 12, , 0, 1), GText(bg[2], Ago(a.ago), 330, 5 + (i - 1) * 17, 62, 17, Argb(T.dim), 11, , 2, 1)
        GEnd(logs, bg)
    }
    W.fill := (*) => Fill_(), W.at := (this_, y) => At_(y), W.cmd := (this_, what) => Cmd_(what), W.says := (*) => said_, Fill_(), Still_(), PageShow(W), SetTimer(Move_, 45), NetSend("look")
}
; Every few seconds. Asks for news when somebody is looking, and now and then for invites and GGs.
NetTick() {
    if (BoardAt = "" || Net.key = "" || Net.state = "" || Net.state = "no" || Net.req)
        return
    if (Net.state = "member" && (Gm.running != Net.playing && A_TickCount - Net.pushed > 20000 || Gm.running && A_TickCount - Net.pushed > 300000))
        return NetPush()
    gap := A_TickCount - Net.looked
    if (gap > (Ui.page = "admin" ? 25000 : ProOpen() ? 60000 : 120000) && (ProOpen() || Net.user != "" || Net.owner))
        NetSend("look")
}

NetWhy(said) {
    static why := Map("closed", "New sign-ups are off right now. Ask the owner.", "full", "Too many new people today. Try again tomorrow.", "bad", "That didn't work. Try again.", "name", "Usernames are 3 to 16 letters, numbers or _.", "rude", "Not that one. Keep it friendly.", "taken", "Someone already has that name. Pick another one, or press LOG IN if it's yours.", "wrong", "That name or password isn't right.", "locked", "Too many wrong tries. Wait 15 minutes.")
    return why.Has(said) ? why[said] : "Can't reach the leaderboard. Are you online?"
}
NetSay(txt) {
    if ProOpen()
        try ProWin.say(txt)
}

; "now", "5m", "3h", "2d"
Ago(s) => s < 90 ? "now" : s < 3600 ? s // 60 "m" : s < 86400 ? s // 3600 "h" : s // 86400 "d"

; Wins go up, losses go down, a day per bar.
DayGraph(gr, W, H, T, win := "") {
    days := [], top := 1, low := 1
    Loop 14 {
        d := FormatTime(DateAdd(A_Now, A_Index - 14, "Days"), "yyyyMMdd"), p := StrSplit(IniRead(Ini, "Days", d, "0|0|0"), "|"), won := p.Length = 3 ? Number(p[1]) : 0, lost := p.Length = 3 ? Number(p[2]) : 0
        days.Push([won, lost, d]), top := Max(top, won), low := Max(low, lost)
    }
    win ? PanelBack(gr, win, 22, 244, W, H) : GFill(gr, Argb(T.card), 0, 0, W, H), room := H - 54, unit := room / (top + low), mid := 26 + top * unit, step := (W - 16) / 14
    GFill(gr, Argb(T.dim, 120), 8, mid, W - 16, 1)
    for i, d in days {
        x := 8 + (i - 1) * step + step * 0.2, wide := step * 0.6
        if d[1]
            GFill(gr, Argb("4DF0A0"), x, mid - d[1] * unit, wide, d[1] * unit - 1), GText(gr, String(d[1]), x - 10, mid - d[1] * unit - 15, wide + 20, 14, Argb(T.txt), 10)
        if d[2]
            GFill(gr, Argb("FF6B6B"), x, mid + 2, wide, d[2] * unit - 1), GText(gr, String(d[2]), x - 10, mid + d[2] * unit + 1, wide + 20, 13, Argb(T.txt), 10)
    }
    GText(gr, "won (up)", 10, 5, 70, 14, Argb("4DF0A0"), 10, , 0), GText(gr, "lost (down)", 66, 5, 80, 14, Argb("FF6B6B"), 10, , 0), GText(gr, "today", W - 58, H - 13, 50, 12, Argb(T.dim), 10, , 2), GText(gr, FormatTime(days[1][3], "d MMM"), 8, H - 13, 60, 12, Argb(T.dim), 10, , 0)
}

; A picture of my stats, saved and put on the clipboard.
CardDraw() {
    GuestGone(), LoadLast(), T := Ui.T, s := MyStats(), l := LevelOf(s.xp), W := 900, H := 480, bg := GBegin(W, H), gr := bg[2], g := LastG, b := StartBoard()
    GFill(gr, Argb(T.bg), 0, 0, W, H), GFill(gr, Argb(T.acc), 0, 0, W, 6)
    GText(gr, s.name, 36, 30, 480, 50, Argb(T.txt), 36, , 0)
    GText(gr, "Level " l "  " Chr(0xB7) "  " TitleFor(Net.id, s.xp), 38, 80, 480, 30, Argb(T.acc), 20, , 0) 
    GFill(gr, Argb(T.line), 38, 116, 450, 10), GFill(gr, Argb(T.acc), 38, 116, Max(4, 450 * (s.xp - XpFor(l)) / (XpFor(l + 1) - XpFor(l))), 10)
    for i, x in [["WINS", s.w], ["WIN RATE", WinRate(s) "%"], ["BEST STREAK", s.run], ["FASTEST WIN", s.fast ? s.fast " moves" : "-"], ["MOST ROOKS", s.rooks ? s.rooks : "-"], ["ACHIEVEMENTS", s.got "/" AwardList().Length]] {
        cx := 38 + Mod(i - 1, 2) * 230, cy := 146 + (i - 1) // 2 * 92
        GFill(gr, Argb(T.card), cx, cy, 220, 82), GText(gr, x[1], cx + 14, cy + 12, 200, 16, Argb(T.dim), 13, , 0), GText(gr, String(x[2]), cx + 14, cy + 30, 200, 40, Argb(T.txt), 30, , 0)
    }
    GText(gr, "Chess Player " ChessVer "  " Chr(0xB7) "  against bots", 38, 434, 450, 20, Argb(T.dim), 14, , 0)
    GFill(gr, Argb(T.line), 517, 33, 350, 350), DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", gr, "float", 520, "float", 36, "int", 0)
    BoardDraw(gr, IsObject(g) ? CardBoard(g) : b, IsObject(g) && g.flip, 43, T), DllCall("gdiplus\GdipResetWorldTransform", "ptr", gr)
    GText(gr, IsObject(g) ? "My last game  " Chr(0xB7) "  " g.style "  " Chr(0xB7) "  " (g.res = "Wins" ? "won in " (g.moves.Length + 1) // 2 " moves" : g.res = "Losses" ? "lost" : g.res = "Draws" ? "draw" : "stopped") : "Ready to play", 517, 394, 350, 24, Argb(T.txt), 15)
    return bg
}
CardBoard(g) {
    b := g.start
    for m in g.moves
        b := ApplyMove(b, m)
    return b
}

CardSave() {
    dir := A_ScriptDir "\Chess Cards", file := dir "\Chess card " FormatTime(, "yyyy-MM-dd HH-mm-ss") ".png"
    DirCreate(dir), bg := CardDraw(), id := Buffer(16), DllCall("ole32\CLSIDFromString", "wstr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
    bad := DllCall("gdiplus\GdipSaveImageToFile", "ptr", bg[1], "wstr", file, "ptr", id, "ptr", 0)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    if bad
        return "Couldn't make the picture (" bad ")."
    return ClipFile(file) ? "Card copied. Press Ctrl+V in Discord to send it." : "Card saved in the Chess Cards folder."
}

; ---------------------------------------------------------------- updates
; Looks at the start and every minute and a half for "version.txt" at UpdateFrom: the newest version, the SHA-256 of its
; script, and what's new, each on a line. After those comes a line "version|what was new" for every version, the newest
; first, so someone who skipped a few sees all of what they missed. A small popup asks, and Yes swaps to it even in the middle of a game: the game
; is written down, the new version starts and carries on from there. It only takes a script that arrived whole and that
; AutoHotkey can read. Settings, wins and Stockfish stay. The old script is kept as "Chess Player (last version).ahk".
UpdateCheck() {
    if (UpdateFrom = "" || Upd.req || Upd.new || Upd.win)
        return
    if (UpdateNews = "")
        return UpdateFetch(UpdateFrom "version.txt", UpdateHeard)
    UpdateFetch(UpdateNews, UpdateSaw)
}

; The newest upload. Only a new one is worth looking into. GitHub answers this 60 times an hour; if it won't, the plain address will do.
UpdateSaw(req) {
    id := req ? Trim(req.ResponseText, " `t`r`n") : ""
    if !(id ~= "i)^[0-9a-f]{40}$")
        Upd.seen := "", Upd.from := UpdateFrom
    else if (id = Upd.seen)
        return
    else
        Upd.seen := id, Upd.from := RegExReplace(UpdateFrom, "[^/]+/$", id "/")
    UpdateFetch(Upd.from "version.txt", UpdateHeard)
}

; Gets a file without holding up the game. done(request) is called when it's here, done("") when it isn't coming.
UpdateFetch(url, done) {
    try {
        Upd.req := ComObject("WinHttp.WinHttpRequest.5.1")
        Upd.req.Open("GET", url (url = UpdateNews ? "" : "?" A_Now), true), Upd.req.SetRequestHeader("Accept", url = UpdateNews ? "application/vnd.github.sha" : "*/*"), Upd.req.Send()
    } catch {
        Upd.req := ""
        return done("")
    }
    since := A_TickCount
    Look_() {
        try here := Upd.req.WaitForResponse(0)
        catch
            here := -2
        if (!here && A_TickCount - since < 30000)
            return
        SetTimer Look_, 0
        req := Upd.req, Upd.req := "", ok := false
        try ok := here && here != -2 && req.Status = 200
        if !here
            try req.Abort()
        done(ok ? req : "")
    }
    SetTimer Look_, 150
}

UpdateHeard(req) {
    if !req {
        Upd.seen := ""                                         ; offline: next time
        return
    }
    l := StrSplit(req.ResponseText, "`n", "`r")
    if (l.Length < 2 || !(Trim(l[1]) ~= "^\d+(\.\d+){1,3}$") || !(Trim(l[2]) ~= "i)^[0-9a-f]{64}$"))
        return
    if (VerCompare(Trim(l[1]), ChessVer) <= 0 || Trim(l[1]) = Upd.no)
        return
    new := {v: Trim(l[1]), sum: Trim(l[2]), what: l.Length > 2 ? SubStr(Trim(l[3]), 1, 140) : "", all: []}
    for s in l
        if (A_Index > 3 && new.all.Length < 40 && RegExMatch(s, "^\s*(\d+(?:\.\d+){1,3})\s*\|\s*(\S.*?)\s*$", &m) && VerCompare(m[1], ChessVer) > 0 && VerCompare(m[1], new.v) <= 0)
            new.all.Push([m[1], SubStr(m[2], 1, 220)])
    UpdateAsk(new)
}

; The popup. It never takes the keyboard and it stays off the board. With more than one version to tell about, each gets
; its number and its own words. If they don't all fit on the screen or next to the board, the oldest are only counted.
UpdateAsk(new) {
    T := Ui.T, W := 340, z := Min(1.25, Ui.z), all := new.HasProp("all") ? new.all : [], tall := [], show := all.Length
    if (show = 1)
        new.what := all[1][2]
    if (show > 1) {
        ruler := ZGui("-DPIScale", "", z), ruler.SetFont("s9 Norm", "Segoe UI")
        for a in all
            ruler.AddText(Format("x0 y0 w{}", W - 36), a[2]).GetPos(, , , &h), tall.Push(Ceil(h / z) + 2)
        ruler.Destroy()
        Loop {
            H := 46 + 88 + (show < all.Length ? 24 : 0)
            Loop show
                H += tall[A_Index] + 26
            at := UpdateSpot(Round(W * z), Round(H * z))
            if (show = 1 || UpdateFits(at[1], at[2], Round(W * z), Round(H * z)))
                break
            show -= 1
        }
    } else
        H := new.what = "" ? 128 : 170, at := UpdateSpot(Round(W * z), Round(H * z))
    g := Upd.win := ZGui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Update", z)
    g.BackColor := T.card
    g.Paint(DecoPop.Bind(W, H, 0x265B, T.acc))
    g.SetFont("s12 Bold c" T.txt, "Segoe UI"), g.AddText(Format("x18 y16 w{} h24", W - 36), "New update " new.v " has released")
    if (all.Length > 1) {
        y := 48
        Loop show {
            g.SetFont("s10 Bold c" T.acc), g.AddText(Format("x18 y{} w{} h18", y, W - 36), all[A_Index][1])
            g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y{} w{} h{}", y + 18, W - 36, tall[A_Index]), all[A_Index][2]), y += tall[A_Index] + 26
        }
        if (show < all.Length)
            g.SetFont("s9 Bold c" T.dim), g.AddText(Format("x18 y{} w{} h18", y, W - 36), "And " all.Length - show " older update" (all.Length - show = 1 ? "" : "s") ".")
    } else if (new.what != "")
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y42 w{} h46", W - 36), new.what)
    g.SetFont("s10 Norm c" T.txt), g.AddText(Format("x18 y{} w{} h20", H - 80, W - 36), "Swap to that?")
    g.SetFont("s10 Bold cFFFFFF")
    yes := g.AddText(Format("x18 y{} w148 h34 Center +0x200 Background1E7A52", H - 50), "Yes")
    g.SetFont("c" T.txt), no := g.AddText(Format("x174 y{} w148 h34 Center +0x200 Background{}", H - 50, T.btn), "No")
    yes.OnEvent("Click", (*) => UpdateAnswer(new, true)), no.OnEvent("Click", (*) => UpdateAnswer(new, false))
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], Round(W * z), Round(H * z))), PopupSeen(g)
}
; All of it on one screen, and not on the board or a queue button?
UpdateFits(x, y, w, h) {
    if Covers(x, y, w, h)
        return false
    Loop MonitorGetCount()
        if (MonitorGetWorkArea(A_Index, &l, &t, &r, &b), x >= l && x + w <= r && y >= t && y + h <= b)
            return true
    return false
}
; On top of the panel, or in a corner if the panel is hidden or on the board. Never where a click of mine could hit it.
UpdateSpot(W, H, low := false) {
    Free(x, y) => !Brd.w || x >= Brd.x + Brd.w + 8 || x + W <= Brd.x - 8 || y >= Brd.y + Brd.h + 8 || y + H <= Brd.y - 8
    if PanelUp() {
        try {
            WinGetPos &px, &py, &pw, &ph, PanelHwnd()
            if !Ui.small
                px += pw - W - 24, py += 0, ph -= 24
            for y in low ? [py + ph - H - 8, py + 260] : [py + 56, py, py + ph - H]
                if Free(px, y)
                    return [px, y]
        }
    }
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        for at in [[r - W - 20, b - H - 20], [r - W - 20, t + 20], [l + 20, b - H - 20], [l + 20, t + 20]]
            if Free(at[1], at[2])
                return at
    }
    return [A_ScreenWidth - W - 20, 0]
}

UpdateAnswer(new, yes) {
    if !Upd.win
        return
    Upd.win.Destroy(), Upd.win := ""
    if !yes {
        Upd.no := new.v                                         ; asks again the next time it's opened
        return
    }
    Upd.new := new, Say("Getting " new.v "...")
    UpdateFetch((Upd.from != "" ? Upd.from : UpdateFrom) "Chess%20Player.ahk", UpdateGot)
}

UpdateGot(req) {
    tmp := A_ScriptDir "\Chess Player (new).ahk"
    try {
        if !req
            throw Error("the download didn't work")
        s := ComObject("ADODB.Stream"), s.Type := 1, s.Open(), s.Write(req.ResponseBody), s.SaveToFile(tmp, 2), s.Close()
        if (Sha256(tmp) != StrLower(Upd.new.sum))
            throw Error("the download was damaged")
        if RunWait('"' A_AhkPath '" /ErrorStdOut /validate "' tmp '"', , "Hide")
            throw Error("the new version doesn't open")
    } catch as e
        return UpdateFailed(e.Message)
    UpdateSwap()
}

UpdateFailed(why) {
    try FileDelete A_ScriptDir "\Chess Player (new).ahk"
    Note("Update: " why), Say("Couldn't update: " why ". You still have " ChessVer ", and it works.")
    Upd.no := InStr(why, "damaged") ? "" : Upd.new.v, Upd.new := "", Upd.seen := ""        ; GitHub can still be sending the old file: it asks again in five minutes
}

; Waits for a good moment: not halfway a move of mine, and not between two games.
UpdateSwap() {
    if (Gm.busy || Gm.loop && !Gm.play) {
        SetTimer UpdateSwap, -100
        return
    }
    try {
        FileCopy A_ScriptFullPath, A_ScriptDir "\Chess Player (last version).ahk", 1
        FileMove A_ScriptDir "\Chess Player (new).ahk", A_ScriptFullPath, 1
    } catch as e
        return UpdateFailed(e.Message)
    try ResumeSave()
    catch as e
        Note("Couldn't write the game down: " e.Message)
    Note("Updated from " ChessVer " to " Upd.new.v)
    Reload
}

; ---- carrying on after the swap
ResumeSave() {
    try IniDelete Ini, "Resume"
    for k in ["X", "Y", "W", "H"]
        IniWrite Brd.%k%, Ini, "Board", k
    going := Gm.running && Gm.HasProp("start") && Gm.board.Length = 64, log := ""
    if going {
        key := BoardFen(Gm.board) " " Gm.my
        for x in Gm.log
            if !(A_Index = Gm.log.Length && x[1] = key)         ; the move it was still thinking about
                log .= (log = "" ? "" : ";") x[1] "|" x[2] "|" x[3]
        for k, v in Map("Start", Together(Gm.start, ""), "First", Gm.first, "My", Gm.my, "Flip", Gm.flip, "Fen", Gm.fen, "Moves", Together(Gm.moves), "Log", log, "Shape", Gm.shape, "Played", Gm.played, "Games", Gm.games, "Roll", Gm.roll, "Clock", Ck.on ? Round(ClockNow()) : "")
            IniWrite v, Ini, "Resume", k
    }
    IniWrite !Ui.shown, Ini, "Resume", "Hidden"
    IniWrite going ? 2 : Gm.running, Ini, "Resume", "Running"   ; 1 = it was still reading the board
    IniWrite A_NowUTC, Ini, "Resume", "At"
}

; Straight after the swap: the same game, the same side, the same settings.
ResumeRun() {
    global Eng
    Get(k) => IniRead(Ini, "Resume", k, "")
    at := Get("At")
    if (at = "")
        return
    was := {start: Get("Start"), first: Get("First"), my: Get("My"), flip: Get("Flip") = "1", fen: Get("Fen"), moves: Get("Moves"), log: Get("Log"), shape: Get("Shape") = "1", played: Get("Played") = "1", games: Get("Games"), roll: Get("Roll"), clock: Get("Clock")}
    running := Get("Running"), hidden := Get("Hidden") = "1"
    try IniDelete Ini, "Resume"
    if (DateDiff(A_NowUTC, at, "Seconds") > 90)                 ; an old one: that game is long over
        return
    if (hidden && Ui.shown)
        UiToggle()
    Say("You're on " ChessVer " now.")
    if (!running || !Brd.w || Gm.running)
        return
    if (running = 2 && StrLen(was.start) = 64)
        Gm.resume := was
    ToggleRun()
}

; Puts the written down game back. The board comes from the moves, so the two always agree.
ResumeGame() {
    was := Gm.resume, Gm.resume := ""
    Gm.start := StrSplit(was.start), Gm.first := was.first, Gm.my := was.my, Gm.flip := was.flip, Gm.fen := was.fen
    Gm.marks := Map(), Gm.bgSet := "", Gm.moves := [], Gm.log := [], Gm.board := Gm.start, Gm.shape := was.shape, Gm.roll := was.roll, Gm.clock := was.clock
    for m in StrSplit(was.moves, " ")
        if (m != "")
            Gm.board := ApplyMove(Gm.board, m), Gm.moves.Push(m)
    for x in StrSplit(was.log, ";")
        if ((p := StrSplit(x, "|")).Length = 3)
            Gm.log.Push([p[1], p[2], Number(p[3])])
    if (!Gm.shape && !LoadLook()) {
        SetupGame()
        return false
    }
    Gm.games := was.games = "" ? 1 : Number(was.games)
    Note("Carrying on after " Gm.moves.Length " moves: " BoardFen(Gm.board))
    return was.played
}

Sha256(file) {
    b := FileRead(file, "RAW"), out := Buffer(32, 0), s := ""
    if DllCall("bcrypt\BCryptHash", "ptr", 0x41, "ptr", 0, "uint", 0, "ptr", b, "uint", b.Size, "ptr", out, "uint", 32, "uint")
        throw Error("I couldn't check the download")
    Loop 32
        s .= Format("{:02x}", NumGet(out, A_Index - 1, "uchar"))
    return s
}

; ---------------------------------------------------------------- settings window

UiSet(key, val) {
    global PlayStyle, ThinkTime, ThinkMin, ThinkMax, SkillLevel, DragMoves, UiTheme, MouseSpeed, LearnOn, HintMode, Extras, StreamOn, Fun, BigWin, BoardLook, PieceLook, UiSize, UiFull, StuckMins, ClockMins, PreOn, OpenW, OpenB
    switch key {
        case "OpenW": OpenW := val
        case "OpenB": OpenB := val
        case "BoardLook", "PieceLook":
            key = "BoardLook" ? (BoardLook := val) : (PieceLook := val), UiBoard()
            if GameOpen()
                IsObject(LastG) ? ReplayTo(GameWin.at) : ReplayFill()
        case "ThinkTime": ThinkTime := val
        case "ThinkMin": ThinkMin := val
        case "ThinkMax": ThinkMax := val
        case "Skill": SkillLevel := val
        case "Drag": DragMoves := val
        case "Theme": UiTheme := val, IniWrite(1, Ini, "Settings", "Look56")
        case "Size": UiSize := val, UiFull := 0, IniWrite(0, Ini, "Settings", "Full")
        case "MouseSpeed": MouseSpeed := val
        case "Learn": LearnOn := val
        case "Hints": HintMode := val
        case "Extras": Extras := val
        case "Fun": Fun := val
        case "BigWin": BigWin := val
        case "StuckMins": StuckMins := val
        case "Premove": PreOn := val
        case "Clock":
            ClockMins := val, Ui.mini.h := Round((val ? 196 : 168) * Ui.mini.z)
            if !Gm.loop
                ClockNew()
            else if !val                                        ; on, or another time: from the next game
                ClockStop(), Ck.on := false, ClockShow()
        case "Stream":
            StreamOn := val, PanelSeen()
            if (Gm.tip != "")
                step := Gm.step, StartHint(Gm.tip), Gm.step := step, DrawHint()
        case "Style": PlayStyle := val, UiInfo()
        case "Kind":
            if !StyleKinds.Has(PlayStyle)
                return
            key := "Kind " PlayStyle, val := KindNow[PlayStyle] := StyleKinds[PlayStyle][val], UiInfo()
    }
    IniWrite val, Ini, "Settings", key
    if (key = "Theme" || key = "Size")
        SetTimer((*) => (UiRebuild(), NavGo("theme")), -10)
}

UiRebuild() {
    global Ui
    if IsObject(Ui) {
        try UiPlaceSave()
        small := Ui.small, auto := Ui.auto_
        try Ui.mini.Destroy()
        Ui.Destroy()
    }
    UiInit()
    if (IsSet(small) && small)
        UiSmall(true, auto)
    UiMoves(), UiInfo()
    if Gm.HasProp("show")
        UiShow(Gm.show*)
}
KingInCheck(board, side) {
    k := 0
    for i, p in board
        if (p == (side = "w" ? "K" : "k"))
            k := i - 1
    f := Mod(k, 8), r := k // 8, w := side = "b"
    At(ff, rr) => (ff >= 0 && ff < 8 && rr >= 0 && rr < 8) ? board[rr * 8 + ff + 1] : ""
    Hit(pc, ff, rr) => At(ff, rr) == (w ? StrUpper(pc) : pc)
    dr := w ? -1 : 1
    if Hit("p", f - 1, r + dr) || Hit("p", f + 1, r + dr)
        return true
    for d in [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]
        if Hit("n", f + d[1], r + d[2])
            return true
    for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]] {
        if Hit("k", f + d[1], r + d[2])
            return true
        ff := f + d[1], rr := r + d[2]
        while (At(ff, rr) = ".")
            ff += d[1], rr += d[2]
        q := At(ff, rr)
        if (q != "" && q == (w ? StrUpper(q) : StrLower(q)) && (InStr("q", q) || InStr(d[1] && d[2] ? "b" : "r", q)))
            return true
    }
    return false
}
UiMoveText(m) => SubStr(m, 1, 2) " " Chr(0x2192) " " SubStr(m, 3, 2) (StrLen(m) > 4 ? "=" StrUpper(SubStr(m, 5)) : "")

UiShow(s, mate, depth, mine, theirs) {
    Gm.mine := mine, Gm.theirs := theirs, Gm.show := [s, mate, depth, mine, theirs]
    if !IsObject(Ui)
        return
    if mate
        txt := s > 0 ? "MATE " Abs(s) : "0%", pct := s > 0 ? 1000 : 0
    else
        pct := Round(Chance(s) * 10), txt := Max(1, Min(99, Round(pct / 10))) "%"
    for x in [Ui.eval, Ui.mini.eval]
        x.SetFont("c" ((mate ? s < 0 : s < -30) ? "FF6B6B" : Ui.col.txt))
    Ui.eval.Value := txt, Ui.mini.eval.Value := txt
    Ui.evalLbl.Value := "WIN CHANCE" (depth ? "  " Chr(0xB7) "  D" depth : "")
    Ui.best.Value := Ui.mini.best.Value := mine = "" ? "-" : UiMoveText(mine)
    Ui.theirs.Value := Ui.mini.theirs.Value := theirs = "" ? "-" : UiMoveText(theirs)
    Ui.bar.Value := pct, Ui.mini.bar.Value := pct
    UiBoard()
}
UiBoard() {
    if !IsObject(Ui)
        return
    opt := {hi: Map(), arrows: []}
    if (StrLen(Gm.last) >= 4)
        opt.hi[Sq(SubStr(Gm.last, 1, 2))] := 0x90F5F682, opt.hi[Sq(SubStr(Gm.last, 3, 2))] := 0x90F5F682
    if (StrLen(Gm.theirs) >= 4)
        opt.arrows.Push([Gm.theirs, 0xB0FA412D])
    if (StrLen(Gm.mine) >= 4)
        opt.arrows.Push([Gm.mine, 0xC081B64C])
    board := Gm.board
    if (board.Length != 64) {
        board := []
        Loop 64
            board.Push(".")
    }
    on := IsObject(Ui.side) && Ui.side.on, ctl := on ? Ui.side.board : Ui.boardPic, S := on ? Ui.side.S : Ui.boardS
    if !SlideStart(ctl, board, S, opt)
        BoardPic(ctl, board, Gm.flip, S, Ui.T, opt)
    TakenShow(on ? Ui.side.taken : Ui.taken), CountShow()
}

; ---- the pieces slide to where they go. Only on the board you can see, and never in the way of the game: it runs on a timer.
SlideStart(ctl, board, S, opt) {
    global Slide
    static was := {hwnd: 0, key: "", board: [], n: 0, flip: false}
    key := Together(board, ""), n := Gm.moves.Length, old := was, was := {hwnd: ctl.Hwnd, key: key, board: board, n: n, flip: Gm.flip}, k := n - old.n
    if IsObject(Slide) {
        if (Slide.ctl = ctl && key == old.key && n = old.n && Gm.flip = old.flip) {
            Slide.opt := opt                                    ; the same board with other arrows: they come when it has landed
            return true
        }
        SlideStop()
    }
    if (old.hwnd != ctl.Hwnd || old.flip != Gm.flip || k < 1 || k > 2 || !Ui.shown || Ui.small || WinGetMinMax("ahk_id " Ui.Hwnd) = -1)
        return false
    steps := [], b := old.board
    Loop k
        m := Gm.moves[n - k + A_Index], next := ApplyMove(b, m), steps.Push([b, next, m]), b := next
    if !(Together(b, "") == key)
        return false
    Slide := {ctl: ctl, S: S, flip: Gm.flip, steps: steps, i: 1, at: A_TickCount, opt: opt, still: 0, go: []}
    SetTimer(SlideTick, 15)                                     ; never called from here: the game would wait for it
    return true
}
SlideStop() {
    global Slide
    s := Slide, Slide := "", SetTimer(SlideTick, 0)
    if (IsObject(s) && s.still)
        DllCall("gdiplus\GdipDisposeImage", "ptr", s.still), s.still := 0
}
SlideTick() {
    static fam := 0
    Critical
    s := Slide
    if !IsObject(s)
        return SetTimer(SlideTick, 0)
    if !fam
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI Symbol", "ptr", 0, "ptr*", &fam)
    try {
        now := (A_TickCount - s.at) / 190
        if (now >= 1) {
            if (s.i = s.steps.Length) {
                SlideStop(), BoardPic(s.ctl, s.steps[s.i][2], s.flip, s.S, Ui.T, s.opt)
                return
            }
            DllCall("gdiplus\GdipDisposeImage", "ptr", s.still), s.still := 0, s.i++, s.at := A_TickCount, now := 0
        }
        if !s.still {                                            ; everything that stands still is drawn once
            b := s.steps[s.i][1].Clone(), m := s.steps[s.i][3], a := Sq(SubStr(m, 1, 2)), z := Sq(SubStr(m, 3, 2)), s.go := [[b[a + 1], a, z]]
            if (b[a + 1] = "k" && Abs(Mod(z, 8) - Mod(a, 8)) = 2)
                r := a // 8 * 8, right := Mod(z, 8) = 6, s.go.Push([b[r + (right ? 7 : 0) + 1], r + (right ? 7 : 0), r + (right ? 5 : 3)])
            for x in s.go
                b[x[2] + 1] := "."
            bg := GBegin(8 * s.S, 8 * s.S, s.ctl.Gui.z), BoardDraw(bg[2], b, s.flip, s.S, Ui.T, {hi: Map(a, 0x90F5F682, z, 0x90F5F682)}), DllCall("gdiplus\GdipCloneImage", "ptr", bg[1], "ptr*", &keep := 0), s.still := keep, GEnd(s.ctl, bg), s.old := ""
        }
        k := 1 - (1 - now) ** 3, z := s.ctl.Gui.z, at := [], l := 9999, u := 9999, r := 0, d := 0
        X_(q) => (s.flip ? 7 - Mod(q, 8) : Mod(q, 8)) * s.S
        Y_(q) => (s.flip ? q // 8 : 7 - q // 8) * s.S
        for x in s.go
            at.Push([x[1], X_(x[2]) + (X_(x[3]) - X_(x[2])) * k, Y_(x[2]) + (Y_(x[3]) - Y_(x[2])) * k]), p := at[A_Index], l := Min(l, p[2]), u := Min(u, p[3]), r := Max(r, p[2] + s.S), d := Max(d, p[3] + s.S)
        was := s.old, s.old := [l, u, r, d]
        if was
            l := Min(l, was[1]), u := Min(u, was[2]), r := Max(r, was[3]), d := Max(d, was[4])
        l := Max(0, Floor(l * z)), u := Max(0, Floor(u * z)), wide := Min(Round(8 * s.S * z), Ceil(r * z)) - l, high := Min(Round(8 * s.S * z), Ceil(d * z)) - u
        bg := GBegin(wide, high), DllCall("gdiplus\GdipDrawImageRectRectI", "ptr", bg[2], "ptr", s.still, "int", 0, "int", 0, "int", wide, "int", high, "int", l, "int", u, "int", wide, "int", high, "int", 2, "ptr", 0, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", bg[2], "float", -l, "float", -u, "int", 0), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", bg[2], "float", z, "float", z, "int", 0)
        for p in at
            GPiece(bg[2], fam, p[1], p[2], p[3], s.S)
        dc := DllCall("GetDC", "ptr", s.ctl.Hwnd, "ptr"), DllCall("gdiplus\GdipCreateFromHDC", "ptr", dc, "ptr*", &gr := 0)      ; only the bit where it is goes on the screen
        DllCall("gdiplus\GdipDrawImageRectI", "ptr", gr, "ptr", bg[1], "int", l, "int", u, "int", wide, "int", high), DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("ReleaseDC", "ptr", s.ctl.Hwnd, "ptr", dc)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2]), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    } catch                                                     ; the window was closed under it
        SlideStop()
}
; Draws on a copy of a finished picture.
GAgain(bmp, z) {
    DllCall("gdiplus\GdipCloneImage", "ptr", bmp, "ptr*", &new := 0), DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", new, "ptr*", &gr := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4), DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", z, "float", z, "int", 0)
    return [new, gr]
}

; ---- what each side has lost, and who is ahead
; {w: what white lost, b: what black lost}, the big ones first. Pieces that were gone already when I started count too.
TakenList() {
    out := {w: "", b: ""}
    if (Gm.board.Length != 64 || !Gm.HasProp("start"))
        return out
    n := Map(), n.CaseSense := "On"
    for side in ["QRBNP", "qrbnp"]
        for i, p in StrSplit(side)
            n[p] := [1, 2, 2, 2, 8][i]
    for p in Gm.start
        if n.Has(p)
            n[p]--
    for side in ["QRBN", "qrbn"]
        for p in StrSplit(side)
            if (n[p] < 0)                                       ; one more than you start with: that was a pawn
                n[side == "QRBN" ? "P" : "p"] += n[p], n[p] := 0
    b := Gm.start
    for m in Gm.moves {
        got := b[Sq(SubStr(m, 3, 2)) + 1], p := b[Sq(SubStr(m, 1, 2)) + 1]
        if (got = "." && p = "p" && SubStr(m, 1, 1) != SubStr(m, 3, 1))
            got := p == "P" ? "p" : "P"                         ; en passant
        if n.Has(got)
            n[got]++
        b := ApplyMove(b, m)
    }
    for side in ["QRBNP", "qrbnp"]
        for p in StrSplit(side)
            Loop Max(0, n[p])
                side == "QRBNP" ? out.w .= p : out.b .= p
    return out
}
Ahead() {                                                       ; in pawns, seen from my side
    static worth := Map("p", 1, "n", 3, "b", 3, "r", 5, "q", 9)
    sum := 0
    for p in Gm.board
        if worth.Has(k := StrLower(p))
            sum += !!IsUpper(p) = (Gm.my = "w") ? worth[k] : -worth[k]
    return sum
}
TakenShow(ctl) {
    static last := ""
    key := ctl.Hwnd " " Gm.my " " Gm.moves.Length " " Together(Gm.board, "")
    if (key == last)
        return
    last := key, T := Ui.T, x := TakenList(), wide := ctl.wide, h := ctl.high, on := Gm.board.Length = 64, up := on ? Ahead() : 0, bg := GBegin(wide, h, ctl.Gui.z), gr := bg[2], GFill(gr, Argb(T.card), 0, 0, wide, h)
    two := wide < 420, part := two ? wide - 56 : (wide - 60) / 2, row := two ? h / 2 : h
    for i, k in [Gm.my = "w" ? "b" : "w", Gm.my] {
        at := two ? 0 : (i - 1) * part, y := two ? 2 + (i - 1) * (row - 2) : 0, txt := x.%k%, was := "", px := at + 82
        GText(gr, i = 1 ? "THEY LOST" : "YOU LOST", at + 12, y, 70, row, Argb(T.dim), 10, , 0, 1)
        for p in StrSplit(txt) {
            px += was = "" ? 0 : was == p ? (p = "p" ? 7 : 9) : 15, was := p      ; the same ones overlap a bit
            GText(gr, Chr(0x265A + InStr("QRBNP", p)), px - 4, y - 1, 24, row, k = "w" ? 0xFFF4F4F4 : 0xFF9A9AA4, 17, "Segoe UI Symbol", 1, 1)
        }
    }
    GText(gr, !on ? "" : up ? (up > 0 ? "+" : Chr(0x2212)) Abs(up) : "even", wide - 60, 0, 50, h, up > 0 ? Argb(T.acc) : up < 0 ? 0xFFFF6B6B : Argb(T.dim), up ? 19 : 13, , 2, 1), GEnd(ctl, bg)
}

; ---------------------------------------------------------------- drawing (GDI+): boards with solid pieces, arrows, move icons
GBegin(w, h, z := 1) {
    static tok := 0
    if !tok {
        DllCall("LoadLibrary", "str", "gdiplus")
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
    }
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", Round(w * z), "int", Round(h * z), "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bmp := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &gr := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
    if (z != 1)
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", z, "float", z, "int", 0)
    return [bmp, gr]
}

GEnd(ctl, bg) {
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", bg[1], "ptr*", &hbm := 0, "uint", 0xFF000000)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", bg[2])
    DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
    ctl.Value := "HBITMAP:" hbm
}

Argb(hex, a := 255) => (a << 24) | Integer("0x" hex)

GFill(gr, argb, x, y, w, h, round := false) {
    DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br := 0)
    DllCall("gdiplus\GdipFill" (round ? "Ellipse" : "Rectangle"), "ptr", gr, "ptr", br, "float", x, "float", y, "float", w, "float", h)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
}

GLine(gr, argb, w, x1, y1, x2, y2, arrow := false) {
    DllCall("gdiplus\GdipCreatePen1", "uint", argb, "float", w, "int", 2, "ptr*", &pn := 0)
    cap := 0
    if arrow {
        DllCall("gdiplus\GdipCreateAdjustableArrowCap", "float", 2.1, "float", 2.3, "int", 1, "ptr*", &cap)
        DllCall("gdiplus\GdipSetPenCustomEndCap", "ptr", pn, "ptr", cap)
    }
    DllCall("gdiplus\GdipDrawLine", "ptr", gr, "ptr", pn, "float", x1, "float", y1, "float", x2, "float", y2)
    if cap
        DllCall("gdiplus\GdipDeleteCustomLineCap", "ptr", cap)
    DllCall("gdiplus\GdipDeletePen", "ptr", pn)
}

GText(gr, txt, x, y, w, h, argb, size, font := "Segoe UI", align := 1, line := -1) {
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", font, "ptr", 0, "ptr*", &fam := 0)
    DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", 1, "int", 2, "ptr*", &fnt := 0)
    DllCall("gdiplus\GdipCreateStringFormat", "int", 0, "int", 0, "ptr*", &fmt := 0)
    DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fmt, "int", align)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fmt, "int", line < 0 ? align : line)
    DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br := 0)
    rc := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, rc)
    DllCall("gdiplus\GdipDrawString", "ptr", gr, "wstr", txt, "int", -1, "ptr", fnt, "ptr", rc, "ptr", fmt, "ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "ptr", br), DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fmt)
    DllCall("gdiplus\GdipDeleteFont", "ptr", fnt), DllCall("gdiplus\GdipDeleteFontFamily", "ptr", fam)
}

GPath(gr, pa, argb, pen := 0) {
    if pen {
        DllCall("gdiplus\GdipCreatePen1", "uint", argb, "float", pen, "int", 2, "ptr*", &pn := 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", pn, "int", 2)
        DllCall("gdiplus\GdipDrawPath", "ptr", gr, "ptr", pn, "ptr", pa)
        DllCall("gdiplus\GdipDeletePen", "ptr", pn)
    } else {
        DllCall("gdiplus\GdipCreateSolidFill", "uint", argb, "ptr*", &br := 0)
        DllCall("gdiplus\GdipFillPath", "ptr", gr, "ptr", br, "ptr", pa)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
    }
}

GPiece(gr, fam, pc, x, y, s) {
    white := IsUpper(pc), i := InStr("KQRBNP", pc) - 1
    DllCall("gdiplus\GdipCreateStringFormat", "int", 0, "int", 0, "ptr*", &fmt := 0)
    DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fmt, "int", 1)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fmt, "int", 1)
    rc := Buffer(16), NumPut("float", x, "float", y + s * 0.03, "float", s, "float", s, rc)
    pa := []
    for ch in [Chr(0x265A + i), Chr(0x2654 + i)] {
        DllCall("gdiplus\GdipCreatePath", "int", 1, "ptr*", &onePath := 0)
        DllCall("gdiplus\GdipAddPathString", "ptr", onePath, "wstr", ch, "int", -1, "ptr", fam, "int", 0, "float", s * 0.88, "ptr", rc, "ptr", fmt)
        pa.Push(onePath)
    }
    DllCall("gdiplus\GdipDeleteStringFormat", "ptr", fmt)
    c := PieceSkin(), edge := c[white ? 2 : 4], body := c[white ? 1 : 3]
    GPath(gr, pa[1], edge, s * 0.09), GPath(gr, pa[1], body, s * 0.04), GPath(gr, pa[1], body)
    GPath(gr, pa[2], white ? edge : c[5])
    if !white
        GPath(gr, pa[1], edge, s * 0.03)
    for onePath in pa
        DllCall("gdiplus\GdipDeletePath", "ptr", onePath)
}

BoardPic(ctl, board, flip, S, T, opt := "") {
    bg := GBegin(8 * S, 8 * S, ctl.Gui.z), BoardDraw(bg[2], board, flip, S, T, opt), GEnd(ctl, bg)
}

BoardDraw(gr, board, flip, S, T, opt := "") {
    static fam := 0
    if !fam
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI Symbol", "ptr", 0, "ptr*", &fam)
    hi := IsObject(opt) && opt.HasProp("hi") ? opt.hi : Map(), T := BoardSkin(T)
    Loop 64 {
        i := A_Index - 1, f := Mod(i, 8), r := i // 8, light := Mod(f + r, 2) = 1
        x := (flip ? 7 - f : f) * S, y := (flip ? r : 7 - r) * S
        GFill(gr, Argb(light ? T.light : T.dark), x, y, S, S)
        if hi.Has(i)
            GFill(gr, hi[i], x, y, S, S)
        other := Argb(light ? T.dark : T.light)
        if (x = 0)
            GText(gr, String(r + 1), x + 2, y + 1, S, S, other, S * 0.2, , 0)
        if (y = 7 * S)
            GText(gr, Chr(97 + f), x, y, S - 2, S - 1, other, S * 0.2, , 2)
    }
    Loop 64
        if (board[A_Index] != ".")
            i := A_Index - 1, GPiece(gr, fam, board[A_Index], (flip ? 7 - Mod(i, 8) : Mod(i, 8)) * S, (flip ? i // 8 : 7 - i // 8) * S, S)
    if IsObject(opt) && opt.HasProp("arrows")
        for a in opt.arrows {
            f1 := Sq(SubStr(a[1], 1, 2)), t1 := Sq(SubStr(a[1], 3, 2))
            x1 := ((flip ? 7 - Mod(f1, 8) : Mod(f1, 8)) + 0.5) * S, y1 := ((flip ? f1 // 8 : 7 - f1 // 8) + 0.5) * S
            x2 := ((flip ? 7 - Mod(t1, 8) : Mod(t1, 8)) + 0.5) * S, y2 := ((flip ? t1 // 8 : 7 - t1 // 8) + 0.5) * S
            GLine(gr, a[2], S * 0.17, x1, y1, x2, y2, true)
        }
}

UiMoves() {
    if !IsObject(Ui)
        return
    s := "", n := 1, i := 1
    Mark(k) => Gm.marks.Has(k) ? Gm.marks[k] : ""
    if (Gm.first = "b" && Gm.moves.Length)
        s .= "1.  ...      " Gm.moves[1] Mark(1), i := 2, n := 2
    while (i <= Gm.moves.Length) {
        s .= (s = "" ? "" : "`r`n") Format("{:-4}", n ".") " " Format("{:-8}", Gm.moves[i] Mark(i))
        if (i + 1 <= Gm.moves.Length)
            s .= " " Gm.moves[i + 1] Mark(i + 1)
        i += 2, n++
    }
    Ui.moves.Value := s
    SendMessage 0x115, 7, 0, Ui.moves
}

UiInfo() {
    if !IsObject(Ui)
        return
    you := Gm.board.Length ? "You: " (Gm.my = "w" ? "White" : "Black") "   " Chr(0xB7) "   Move " (Gm.moves.Length // 2 + 1) "   " Chr(0xB7) "   " : ""
    Ui.info.Value := you (KindOf(PlayStyle) = "Random" ? "Random" (Gm.roll != "" ? ": " Gm.roll : " style") : PlayStyle != "Normal" ? StyleName(GameStyle()) (OldStyles.Has(GameStyle()) ? "" : " style") : Gm.engName != "" ? Gm.engName : "Normal")
}
; ---------------------------------------------------------------- the engine (Stockfish)
MakeEngine() {
    sf := FindStockfish()
    if (sf = "") {
        Say("Stockfish not found - put stockfish.exe in the Stockfish folder next to this script")
        return ""
    }
    try {
        e := PipeEngine('"' sf '"', A_ScriptDir), e.sf := true
        e.Start()
        e.threads := Max(1, EnvGet("NUMBER_OF_PROCESSORS") - 2)
        e.Send("setoption name Threads value " e.threads), e.Send("setoption name Hash value 256")
        e.Send("isready"), e.Until("^readyok", 20000)
        Gm.engName := "Stockfish  " Chr(0xB7) "  " e.threads " threads"
        return e
    } catch as err {
        Say("Couldn't start Stockfish: " err.Message)
        return ""
    }
}

FindStockfish() {
    Loop Files A_ScriptDir "\Stockfish\stockfish*.exe", "R"
        return A_LoopFileFullPath
    Loop Files A_ScriptDir "\stockfish*.exe"
        return A_LoopFileFullPath
    return ""
}

class PipeEngine {
    ; A full strength score for the best move, or for one move only.
    Rate(ms, only := "") {
        this.Send("setoption name Skill Level value 20")
        this.Send("go movetime " ms (only != "" ? " searchmoves " only : ""))
        out := {m: only, val: 0}
        for line in lines := this.Until("^bestmove", ms + 15000)
            if RegExMatch(line, "^info depth \d+ .*?score (cp|mate) (-?\d+) (?!\w+bound)", &mi)
                out.val := mi[1] = "cp" ? mi[2] + 0 : mi[2] > 0 ? 100000 - mi[2] : -100000 - mi[2]
        if RegExMatch(lines[lines.Length], "^bestmove (\S+)", &mm)
            out.m := mm[1]
        return out
    }
    __New(cmd, dir) {
        this.buf := "", this.sf := false
        sa := Buffer(A_PtrSize * 3, 0)
        NumPut("uint", A_PtrSize * 3, sa, 0), NumPut("int", 1, sa, A_PtrSize * 2)
        DllCall("CreatePipe", "ptr*", &outR := 0, "ptr*", &outW := 0, "ptr", sa, "uint", 0)
        DllCall("CreatePipe", "ptr*", &inR := 0, "ptr*", &inW := 0, "ptr", sa, "uint", 0)
        DllCall("SetHandleInformation", "ptr", outR, "uint", 1, "uint", 0)
        DllCall("SetHandleInformation", "ptr", inW, "uint", 1, "uint", 0)
        x64 := A_PtrSize = 8
        si := Buffer(x64 ? 104 : 68, 0)
        NumPut("uint", si.Size, si, 0)
        NumPut("uint", 0x100, si, x64 ? 60 : 44)
        NumPut("ptr", inR, "ptr", outW, "ptr", outW, si, x64 ? 80 : 56)
        pi := Buffer(A_PtrSize * 2 + 8, 0)
        ok := DllCall("CreateProcess", "ptr", 0, "str", cmd, "ptr", 0, "ptr", 0, "int", 1
            , "uint", 0x08000000, "ptr", 0, "str", dir, "ptr", si, "ptr", pi)
        DllCall("CloseHandle", "ptr", inR), DllCall("CloseHandle", "ptr", outW)
        if !ok {
            DllCall("CloseHandle", "ptr", outR), DllCall("CloseHandle", "ptr", inW)
            throw Error("can't run " cmd)
        }
        this.proc := NumGet(pi, 0, "ptr")
        DllCall("CloseHandle", "ptr", NumGet(pi, A_PtrSize, "ptr"))
        this.outR := outR, this.inW := inW
    }
    Send(s) {
        buf := Buffer(StrPut(s "`n", "UTF-8"))
        n := StrPut(s "`n", buf, "UTF-8") - 1
        DllCall("WriteFile", "ptr", this.inW, "ptr", buf, "uint", n, "uint*", &w := 0, "ptr", 0)
    }
    Until(re, ms := 10000) {
        lines := [], deadline := A_TickCount + ms
        Loop {
            while !(pos := InStr(this.buf, "`n")) {
                if !DllCall("PeekNamedPipe", "ptr", this.outR, "ptr", 0, "uint", 0, "ptr", 0, "uint*", &avail := 0, "ptr", 0)
                    throw Error("the chess engine closed")
                if avail {
                    b := Buffer(avail)
                    DllCall("ReadFile", "ptr", this.outR, "ptr", b, "uint", avail, "uint*", &got := 0, "ptr", 0)
                    this.buf .= StrGet(b, got, "UTF-8")
                } else if (A_TickCount > deadline)
                    throw Error("the chess engine didn't answer")
                else
                    Sleep 10
            }
            line := RTrim(SubStr(this.buf, 1, pos - 1), "`r")
            this.buf := SubStr(this.buf, pos + 1)
            lines.Push(line)
            if (line ~= re)
                return lines
        }
    }
    Start() {
        this.threads := 1, this.depth := 0, this.score := 0, this.mate := false, this.pv := [], this.pondering := false
        for line in (this.Send("uci"), this.Until("^uciok"))
            if RegExMatch(line, "option name Threads .*default (\d+)", &mm)
                this.threads := mm[1]
        this.Send("isready"), this.Until("^readyok")
    }
    Position(moves, fen := "") {
        s := "position " (fen = "" ? "startpos" : "fen " fen)
        if moves.Length {
            s .= " moves"
            for m in moves
                s .= " " m
        }
        this.Send(s)
    }
    Legal() {
        this.Send("go perft 1")
        out := []
        for line in this.Until("^Nodes searched")
            if RegExMatch(line, "^([a-h][1-8][a-h][1-8][qrbn]?):", &mm)
                out.Push(mm[1])
        return out
    }
    Best(ms, skill := "", only := "") {
        this.Send("setoption name Skill Level value " (skill = "" ? SkillLevel : skill))
        this.Send("go movetime " ms (only != "" ? " searchmoves " only : ""))
        lines := this.Until("^bestmove", ms + 15000)
        for line in lines
            this.Info(line)
        RegExMatch(lines[lines.Length], "^bestmove (\S+)", &mm)
        return (!mm || mm[1] = "(none)") ? "" : mm[1]
    }
    ; Every move with its score, best first.
    Lines(ms, only := "", many := 80) {
        this.Send("setoption name Skill Level value 20"), this.Send("setoption name MultiPV value " many)
        this.Send("go movetime " ms (only != "" ? " searchmoves " only : ""))
        got := Map()
        try {
            for line in this.Until("^bestmove", ms + 15000)
                if RegExMatch(line, "^info depth (\d+) .*?multipv (\d+) score (cp|mate) (-?\d+) (?!\w+bound).*?\bpv (.*)$", &mi) {
                    pv := StrSplit(Trim(mi[5]), " "), sc := mi[4] + 0, mt := mi[3] = "mate"
                    got[pv[1]] := {m: pv[1], score: sc, mate: mt, depth: mi[1] + 0, pv: pv
                        , val: mt ? (sc > 0 ? 100000 - sc : -100000 - sc) : sc}
                }
        } finally
            this.Send("setoption name MultiPV value 1")
        out := []
        for m, x in got {
            at := out.Length + 1
            while (at > 1 && out[at - 1].val < x.val)
                at--
            out.InsertAt(at, x)
        }
        return out
    }
    Info(line) {
        if !RegExMatch(line, "^info depth (\d+) (?:.*? )?score (cp|mate) (-?\d+).*? pv (.*)$", &mi)
            return false
        this.depth := mi[1] + 0, this.mate := mi[2] = "mate", this.score := mi[3] + 0
        this.pv := StrSplit(Trim(mi[4]), " ")
        return true
    }
    Ponder() {
        this.pv := [], this.depth := 0
        this.Send("setoption name Skill Level value " SkillLevel)
        this.Send("go infinite" (this.sf ? "" : " threads " Max(1, this.threads // 2)))
        this.pondering := true
    }
    Drain() {
        news := false
        if !this.pondering
            return false
        DllCall("PeekNamedPipe", "ptr", this.outR, "ptr", 0, "uint", 0, "ptr", 0, "uint*", &avail := 0, "ptr", 0)
        if avail {
            b := Buffer(avail)
            DllCall("ReadFile", "ptr", this.outR, "ptr", b, "uint", avail, "uint*", &got := 0, "ptr", 0)
            this.buf .= StrGet(b, got, "UTF-8")
        }
        while (pos := InStr(this.buf, "`n")) {
            line := RTrim(SubStr(this.buf, 1, pos - 1), "`r")
            if (line ~= "^bestmove")
                break
            this.buf := SubStr(this.buf, pos + 1)
            news := this.Info(line) || news
        }
        return news
    }
    StopPonder() {
        if !this.pondering
            return
        this.pondering := false
        this.Send("stop")
        try this.Until("^bestmove", 5000)
    }
    Quit() {
        try this.Send("quit")
        DllCall("WaitForSingleObject", "ptr", this.proc, "uint", 500)
        DllCall("TerminateProcess", "ptr", this.proc, "uint", 0)
        for h in [this.outR, this.inW, this.proc]
            DllCall("CloseHandle", "ptr", h)
    }
}
