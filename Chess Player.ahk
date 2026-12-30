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
SkillLevel := 20      ; 0 (weak) .. 20 (full strength)
DragMoves  := false   ; true = drag pieces instead of click-click
ClickGap   := 80      ; ms between the two clicks of a move

DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"
UpdateNews := "https://api.github.com/repos/killbricked/chess-player/commits/main"      ; says which upload is the newest  (empty = goes straight to UpdateFrom)
ChessVer := "3.7"
UpdateFrom := "https://raw.githubusercontent.com/killbricked/chess-player/main/"      ; where new versions are put, ending in /  (empty = never looks)
Ini := A_ScriptDir "\Chess Player.ini"
Brd := {x: Number(IniRead(Ini, "Board", "X", 0)), y: Number(IniRead(Ini, "Board", "Y", 0))
    , w: Number(IniRead(Ini, "Board", "W", 0)), h: Number(IniRead(Ini, "Board", "H", 0))}
ThinkTime := Number(IniRead(Ini, "Settings", "ThinkTime", ThinkTime))
ThinkMin := Number(IniRead(Ini, "Settings", "ThinkMin", ThinkTime))
ThinkMax := Number(IniRead(Ini, "Settings", "ThinkMax", ThinkTime))
SkillLevel := Number(IniRead(Ini, "Settings", "Skill", SkillLevel))
DragMoves := Number(IniRead(Ini, "Settings", "Drag", DragMoves))
UiTheme := IniRead(Ini, "Settings", "Theme", "Dark")
LearnOn := Number(IniRead(Ini, "Settings", "Learn", 1))
Learned := ""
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
UiSet_Win := ""
Fun := Number(IniRead(Ini, "Settings", "Fun", 3))            ; 1 = trash talk, 2 = sounds, 3 = both, 0 = none
LastG := "", GameWin := "", ProWin := "", GamesIni := A_ScriptDir "\Chess Games.ini"
BigWin := Number(IniRead(Ini, "Settings", "BigWin", 1))     ; the big CHECKMATE on the screen
BoardLook := IniRead(Ini, "Settings", "BoardLook", "Theme"), PieceLook := IniRead(Ini, "Settings", "PieceLook", "Classic")      ; how I draw the boards and pieces
QueueOn := Number(IniRead(Ini, "Settings", "Queue", 0))      ; 1 = start the next bot game by itself
QBtns := QueueLoad()
Themes := Map(
    "Dark", {bg: "0E1014", card: "171A21", line: "232733", txt: "E8EAF0", dim: "7D8496", acc: "4DF0A0", btn: "2A2F3B", btnH: "3A4152"
        , light: "F0D9B5", dark: "B58863", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265B), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Purple", {bg: "140E1F", card: "1E1530", line: "2E2147", txt: "F0E9FF", dim: "9A8BB8", acc: "C08CFF", btn: "33264D", btnH: "45336A"
        , light: "E8DDF7", dark: "8A6BBE", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265B), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Chess.com", {bg: "262421", card: "312E2B", line: "403D39", txt: "FFFFFF", dim: "A09D9A", acc: "81B64C", btn: "3C3936", btnH: "4B4844"
        , light: "EBECD0", dark: "779556", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265F), iconFont: "Segoe UI Symbol", go: "START", say: ""},
    "Lichess", {bg: "161512", card: "262421", line: "3A3835", txt: "DDDDDD", dim: "999999", acc: "3692E7", btn: "34322E", btnH: "44423D"
        , light: "F0D9B5", dark: "B58863", title: "CHESS PLAYER", tsize: 12, icon: Chr(0x265E), iconFont: "Segoe UI Symbol", go: "START", say: ""})
ThemeOrder := ["Dark", "Purple", "Chess.com", "Lichess"]
Gm := {running: false, board: [], moves: [], fen: "", first: "w", tpl: [], my: "w", flip: false, engName: "", last: "", mine: "", theirs: "", thD: 0, thK: 0, bgSet: "", loc: "", locM: "", locOk: "", stampN: 0, shape: false, why: "", found: 0, guess: Map(), hunch: Map(), played: false, tip: "", step: 0, rated: "", rateCol: "", marks: Map(), loop: false, quit: false, play: false, over: false, qFree: false, qHits: 0, games: 0, fxN: 0, talk: "", talkTill: 0, result: "", busy: false, resume: "", roll: ""}
Upd := {req: "", new: "", win: "", no: "", seen: "", from: ""}
Eng := ""
Ui := ""
OnExit(ChessExit)
try ProfileStart()
BoardAt := "https://script.google.com/macros/s/AKfycbwNJqc6yJz0B8BWfV-rHVwY4YUB3cmKEHdVaeNDZfYXv3AO7hE5GsNcF_hggCMleNaU/exec"      ; the live leaderboard
Net := {key: IniRead(Ini, "Online", "Key", ""), state: IniRead(Ini, "Online", "State", ""), list: [], wait: [], queue: [], asked: Map(), open: true, owner: IniRead(Ini, "Online", "Owner", "0") = "1", req: "", win: "", bad: "", codes: false, heard: 0, looked: 0, pushed: 0, playing: false}
UiInit()
SetTimer QueueWatch, 1000
SetTimer ResumeRun, -200
SetTimer UpdateCheck, -2500
SetTimer () => Net.key != "" && Net.state != "" ? NetPush() : 0, -6000
SetTimer NetTick, 5000
SetTimer () => SetTimer(UpdateCheck, 90000), -5000

F11:: MarkCorner()
F12:: ToggleRun()
F10:: SetMode(PlayMode = "Auto" ? "Manual" : "Auto")
F8:: NextHint()
F9:: QueueMark()
^F12:: ExitApp()
^F11:: UiToggle()
#HotIf GameOpen() && WinActive("ahk_id " GameWin.Hwnd)
Left:: ReplayTo(GameWin.at - 1)
Right:: ReplayTo(GameWin.at + 1)
Home:: ReplayTo(0)
End:: ReplayTo(999)
#HotIf

ChessExit(*) {
    if IsObject(Eng)
        try Eng.Quit()
    if IsObject(Ui) {
        try {
            WinGetPos &ux, &uy, , , Ui.Hwnd
            IniWrite ux, Ini, "Panel", "X"
            IniWrite uy, Ini, "Panel", "Y"
        }
    }
}

; ---------------------------------------------------------------- controls
Say(msg) {
    if IsObject(Ui) && Ui.shown
        return UiStatus(msg)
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
        Say("Now hover the BOTTOM-RIGHT corner of the board and press F11")
        return
    }
    Brd.x := Min(first[1], mx), Brd.y := Min(first[2], my)
    Brd.w := Abs(mx - first[1]), Brd.h := Abs(my - first[2])
    first := ""
    if (Brd.w < 80 || Brd.h < 80) {
        Brd.w := 0, Brd.h := 0
        Say("That board is too small - press F11 on the top-left corner again")
        return
    }
    Say("Finding the squares...")
    snapped := SnapBoard(), FixMark()
    for k in ["X", "Y", "W", "H"]
        IniWrite Brd.%k%, Ini, "Board", k
    Gm.bgSet := ""
    ShowGrid()
    Say(snapped ? "Board found. Press F12 to start." : "Couldn't find the square edges - using your mark as it is. F12 to start.")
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
    if (Gm.running || Gm.loop) {
        Gm.running := false, Gm.quit := true
        Say("Stopped. F12 to start again.")
        return
    }
    if !Brd.w {
        Say("Mark the board first: hover its TOP-LEFT corner and press F11")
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
    UiRun()
    SetTimer GameLoop, -1
}

GameLoop() {
    Gm.loop := true, Gm.games := 1, empty := 0
    Loop {
        Gm.play := true, Gm.over := false, Gm.qFree := false, Gm.qHits := 0, Gm.played := false, msg := ""
        try PlayGame()
        catch as e
            msg := "Stopped: " e.Message, Note("Stopped: " e.Message " (line " e.Line ") " Gm.why), Say(msg)
        Gm.play := false, Gm.busy := false
        try LearnFromGame()
        try KeepGame()
        catch as e
            Note("Looking back failed: " e.Message)
        empty := Gm.played ? 0 : empty + 1
        if (Gm.quit || !QueueOn || !QBtns.Length || empty > 2)
            break
        Gm.running := true
        if !QueueNext(msg = "" ? 120000 : 20000, msg)
            break
        Gm.games++
    }
    Gm.running := false, Gm.loop := false
    UiRun()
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

QueueHelp() => Say("When a game ends, hover its Rematch button and press F9. More clicks needed? F9 on each one, in order.")

QueueClear() {
    global QBtns := []
    try IniDelete Ini, "Queue"
    UiQueue(), QueueHelp()
}

QueueMark() {
    if (QBtns.Length >= 5)
        return Say("That is 5 buttons already. Press SET BUTTONS to start over.")
    MouseGetPos &mx, &my, &win
    if (IsObject(Ui) && win = Ui.Hwnd)
        return QueueHelp()
    MouseMove mx, my > 200 ? my - 150 : my + 150, 0             ; a button looks different with the mouse on it
    Sleep 400
    px := QueuePatch(mx, my)
    MouseMove mx, my, 0
    b := QueueMake(mx, my, px)
    if (b.norm < 80)
        return Say("I can't see anything to remember there. Hover the words on the button and press F9.")
    hex := ""
    for v in px
        hex .= Format("{:06X}", v)
    QBtns.Push(b)
    IniWrite mx "|" my "|" hex, Ini, "Queue", "B" QBtns.Length
    global QueueOn := 1
    IniWrite 1, Ini, "Settings", "Queue"
    UiQueue(), Note("Auto queue: button " QBtns.Length " at " mx "," my)
    Say("Button " QBtns.Length " saved, auto queue is on. If another click comes after it, press F9 on that one too.")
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
    if (!QueueOn || !Gm.play || !Gm.running || !QBtns.Length)
        return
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
    if lg.Length && (res = (Gm.my = "w" ? "0-1" : "1-0") || res = "*" && lg[lg.Length][3] <= -600) {
        k := 0, kMax := 1, drop := -99999
        Loop lg.Length {
            nxt := A_Index < lg.Length ? lg[A_Index + 1][3] : res != "*" ? -10000 : lg[A_Index][3]
            if (!k && lg[A_Index][3] > -300 && lg[A_Index][3] - nxt >= 100)
                k := A_Index
            if (lg[A_Index][3] - nxt > drop)
                drop := lg[A_Index][3] - nxt, kMax := A_Index
        }
        k := k ? k : kMax
        LearnedMoves(lg[k][1])
        if !HasValue(Learned[lg[k][1]], lg[k][2])
            Learned[lg[k][1]].Push(lg[k][2])
    }
}

PlayGame() {
    played := false
    if IsObject(Gm.resume)
        played := ResumeGame()
    else
        Gm.roll := "", SetupGame()
    GameStyle()
    Gm.last := "", Gm.mine := "", Gm.theirs := "", Gm.played := played, Gm.rated := "", Gm.fxN := Gm.moves.Length, Gm.talk := "", Gm.result := "", Gm.gain := 0
    UiBoard(), UiMoves(), UiInfo()
    Say((PlayMode = "Manual" ? "You are " : "Playing ") (Gm.my = "w" ? "white" : "black") ". F12 = stop")
    while Gm.running {
        Gm.busy := false
        Eng.Position(Gm.moves, Gm.fen)
        legal := Eng.Legal()
        if !legal.Length {
            res := !KingInCheck(Gm.board, Turn()) ? "Draws" : Turn() = Gm.my ? "Losses" : "Wins"
            if Gm.played                                        ; not when I was started on a finished board
                AddResult(res), GameEnded(res), Note("Game over: " res)
            Say((res = "Wins" ? "Checkmate, you won!" : res = "Losses" ? "Checkmate, you lost." : "Stalemate, it's a draw.") " F12 for a new game.")
            return
        }
        if (Turn() = Gm.my) {
            Say("Thinking...")
            logged := false, key := BoardFen(Gm.board) " " Gm.my, avoid := [], allowed := ""
            if LearnOn {
                for m in LearnedMoves(key)
                    avoid.Push(m)
                if avoid.Length {
                    for m in legal
                        if !HasValue(avoid, m)
                            allowed .= " " m
                    if (allowed != "")
                        Say("Thinking... (not playing " UiMoveText(avoid[1]) (avoid.Length > 1 ? " and " avoid.Length - 1 " more" : "") " - it lost here before)")
                }
            }
            if (legal.Length = 1) {
                best := legal[1]
                Say("Only one legal move")
                Sleep 150
            } else {
                best := StyleMove(Random(Min(ThinkMin, ThinkMax), Max(ThinkMin, ThinkMax)), Trim(allowed), legal)
                if (best != "")
                    logged := true, Gm.log.Push([key, best, Eng.mate ? (Eng.score > 0 ? 10000 : -10000) : Eng.score])
                quiet := PlayMode = "Manual" && HintMode != 2   ; don't give the move away
                UiShow(Eng.score, Eng.mate, Eng.depth, quiet ? "" : best, !quiet && Eng.pv.Length >= 2 ? Eng.pv[2] : "")
            }
            if (best = "") {
                Say("Game over. F12 for a new game.")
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
            if (!IsObject(m) && m = "")
                return
            if (!IsObject(m) && m = "resync") {
                Resync()
                continue
            }
            did := IsObject(m) ? m : [m]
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
        throw Error("I " (InStr(Gm.why, "can't") ? "" : "think ") (Gm.why = "" ? "the board keeps moving" : Gm.why) ". Move the mouse off the board and press F12 again.")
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
            . "what your board and pieces look like - after that F12 works in the middle of a game too.")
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
        throw Error("the board didn't read right (" why "). Check the board mark (F11).")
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
    Note("Lost track. I had " BoardFen(Gm.board) " and saw " ReadPieces() " " Gm.why)
    SavePicture("lost track"), Say("Lost track - reading the board again...")
    was := 0, now := 0
    for p in Gm.board
        was += p != "."
    raw := WaitForClear(20000, 1200, true)
    if !Gm.running
        return
    if (raw = "")
        throw Error("I can't see the board clearly - close any popup over it, or check the board mark (F11)")
    board := StrSplit(TurnRound(raw, Gm.flip))
    for i, p in board
        if (p = "?") {                                          ; covered: most likely still the same piece, if the colour fits
            guess := Gm.hunch.Has(GuessAt(i)) ? Gm.hunch[GuessAt(i)] : "", old := Gm.board[i]
            board[i] := guess = "" || guess = "k" || old != "." && IsUpper(old) = IsUpper(guess) ? old : guess
            Note("Covered square " Chr(97 + Mod(i - 1, 8)) ((i - 1) // 8 + 1) ": I take it to be " board[i])
        }
    for p in board
        now += p != "."
    if (now > was || now < was - 3)
        throw Error("this looks like a different game. F12 to start again.")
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
ReadPieces(loose := false, all := false) {
    static side := 24, kind := Buffer(577, 0)
    cap := Grab(Brd.x, Brd.y, Brd.w, Brd.h), shapes := PieceShapes()
    sw := Brd.w / 8, sh := Brd.h / 8, bits := cap.bits, k := kind.Ptr, out := "", kings := 0
    static seen := Buffer(577 * 4, 0)
    hard := 0, Gm.why := "", ps := seen.Ptr, odd := 0, Gm.found := 0, Gm.guess := Map(), Gm.hunch := Map()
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

PieceShapes() {
    static out := ""
    if !IsObject(out) {
        out := Map()
        out["R"] := ShapeDots("000000000000000000000000011880031880033C8003FF8001FF0000000000F00000FC0000FC0000FE0001FE0001FE0001FE0001FE0001FF8007FFE007FFE007FFE0000000000000")
        out["N"] := ShapeDots("00000000000000400000600000F80001FE0001BF00033F8003FF8007F7800FE7800FC7801E0F800E0F80003F00007E0000FE0000FC0000FFC003FFE003FFF003FFF0000000000000")
        out["B"] := ShapeDots("00000000000000300000300000100000200000620000C20001C30001C70003C70003C70003C70003FF0003FF0001FE0001FC0000F00001FF8007FFC007FFE007FFE0000000000000")
        out["Q"] := ShapeDots("00000000000000C30001C70001C60000820000420038463838E63818E6300CFF2006FF6007FFC007FF8003FF0003FF0001FE0001F80001FF8007FFE007FFE007FFE0000000000000")
        out["K"] := ShapeDots("000000000000001800007E00007E0000180000180007FBE01FFFF01FFFF81C3C781C3C381C3C381E3C700F3CE007FFC003FF8003FF0001FF8007FFE007FFE007FFE0000000000000")
        out["P"] := ShapeDots("000000000000000000000000000000001800003C00007C00007C00007C00003800003C0000FC00000000002000003000007800007C0001FF0003FFC003FFC003FFC0000000000000")
        out["r"] := ShapeDots("0000000000000000000000000118000118C001FFC001FFC001FF8000000000FF0000FF0000FF0000FF0001FF8001FF8001FF8001C38000000007FFE007FFE007FFE0000000000000")
        out["n"] := ShapeDots("00000000000000400000A00000780000FE0001BF8001FF8003FFC003FFC007EFE01FCFE01E0FE0061FE0003FE0007FE000FFC000C1C000000003FFE003FFF003FFF0000000000000")
        out["b"] := ShapeDots("00000000000000180000780000100000300000630000630000E70001E78001C78001C78001C78003FF8003FF8001FF8003FF0000820000000007FFE007FFE007FFE0000000000000")
        out["q"] := ShapeDots("00000000000000410000E38001E78000C30008C6081CE6183CE73C1CE7780CFF7006FFE007FFE007FFC003FFC003FFC001FF8001FF8000000007FFC007FFE007FFE00FFFF0000000")
        out["k"] := ShapeDots("000000000000001800003E00003E0000180000180007FFF00FFFF81FFFF81DBD3C3C3C3C1C3C381E3CF80F3CF007FFE003FFC001C38000000007FFE007FFE007FFE0000000000000")
        out["p"] := ShapeDots("000000000000000000000000000000000800007C00007E00007E00007E00003C0000FD0000FF00001800003C00003C00003E00007F00007F8001FFC003FFC003FFC0000000000000")
    }
    return out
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
        throw Error("I can't make out both kings - close any popup over the board, and check the board mark (F11)")
    }
    why := BadPosition(board, flip ? "b" : "w")
    if (why != "") {
        throw Error("the board didn't read right (" why ").`nStart the bot at the beginning of a game, or re-mark the board (F11).")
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
    t := A_TickCount, give := Max(Round(ms * 0.6), ms - extra), m := StyleThink(give, only, legal), extra := Max(0, A_TickCount - t - give, Round(extra * 0.9))
    while (Gm.running && A_TickCount - t < ms - 30)             ; done early: a mate is found in no time
        Sleep 20
    return m
}

StyleThink(ms, only, legal) {
    static ahead := 0
    how := GameStyle()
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
        return Eng.Best(ms, "", only)
    mine := Gm.my, foe := mine = "w" ? "b" : "w", twice := how = "Speedrun" && ahead && Gm.moves.Length = ahead + 2      ; Speedrun, winning since last move: part of the time is for finding the mate
    lines := Eng.Lines(Max(Round(ms * (twice ? 0.4 : 1)), 250), only, how = "Speedrun" ? 8 : 80)       ; fewer moves, but further ahead
    if (twice && lines.Length && lines[1].val < 350)            ; not winning any more: the rest of the time goes here
        twice := false, lines := Eng.Lines(Round(ms * 0.6), only, 8)
    if !lines.Length
        return Eng.Best(ms, "", only)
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

WaitForOpponent(legal) {
    cur := Look(Gm.board), since := 0, blocked := 0, hidden := 0, was := "", wasAt := 0, tried := "", noted := A_TickCount
    while Gm.running {
        if Eng.Drain()
            UiShow(-Eng.score, Eng.mate, Eng.depth
                , Eng.pv.Length >= 2 && !(PlayMode = "Manual" && HintMode != 2) ? Eng.pv[2] : "", Eng.pv.Length ? Eng.pv[1] : "")
        gr := Held() ? "" : ReadStable()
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
                Say("Can't match the board to a legal move - check the board mark (F11)")
        } else
            since := 0
        Sleep 120
    }
    return ""
}

; ---------------------------------------------------------------- manual mode
SetMode(v) {
    global PlayMode := v
    IniWrite v, Ini, "Settings", "Mode"
    HideHint(), UiMode()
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
                        Say("Can't match the board to a legal move - check the board mark (F11)")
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
    if (Gm.tip = "")
        return Say(PlayMode = "Manual" ? "Hints work when it's your turn." : "Hints are for manual mode (F10).")
    if (Gm.step < 2)
        Gm.step++, DrawHint()
}

DrawHint() {
    static names := Map("p", "pawn", "n", "knight", "b", "bishop", "r", "rook", "q", "queen", "k", "king")
    ClearWins(HintWins)
    m := Gm.tip, from := SubStr(m, 1, 2), to := SubStr(m, 3, 2), who := names[StrLower(Gm.board[Sq(from) + 1])]
    msg := Gm.step = 2 ? "Your turn: play " UiMoveText(m) : Gm.step = 1 ? "Your turn: move the " who " on " from ". F8 = where to" : "Your turn. F8 = hint"
    if (Gm.HasProp("risk") && Gm.risk.Length)
        msg .= "`nCareful, they can take your " names[StrLower(Gm.board[Gm.risk[1].at + 1])] " on " Chr(97 + Mod(Gm.risk[1].at, 8)) (Gm.risk[1].at // 8 + 1)
    Say(msg)
    if (Gm.step > 0)
        Frame(Sq(from), "FFD000", HintWins)
    if (Gm.step = 2) {
        Frame(Sq(to), "20F070", HintWins)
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
UiInit() {
    global Ui
    T := Themes.Has(UiTheme) ? Themes[UiTheme] : Themes["Dark"]
    W := 340, M := 16
    Ui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player")
    Ui.BackColor := T.bg, Ui.MarginX := 0, Ui.MarginY := 0
    Ui.btn := Map(), Ui.shown := false, Ui.T := T, Ui.col := T

    Ui.AddText(Format("x0 y0 w{} h48 Background{}", W, T.card))
    Ui.SetFont("s15 c" T.acc, T.iconFont)
    Ui.AddText(Format("x{} y8 w32 h32 +0x200 BackgroundTrans", M), T.icon)
    Ui.SetFont("s" T.tsize " Bold c" T.txt, "Segoe UI")
    Ui.AddText(Format("x{} y12 w146 h24 +0x200 BackgroundTrans", M + 34), T.title)
    Ui.SetFont("s13 Norm c" T.txt, "Segoe UI Symbol")
    UiButton(W - 110, 10, 28, 28, Chr(0x2699), (*) => UiSettings(), T.card, T.btnH)
    Ui.SetFont("s11")
    UiButton(W - 76, 10, 28, 28, Chr(0x2013), (*) => UiToggle(), T.card, T.btnH)
    Ui.SetFont("s10")
    UiButton(W - 42, 10, 28, 28, Chr(0x2715), (*) => ExitApp(), T.card, "8A2433")
    Ui.AddText(Format("x0 y48 w{} h2 Background{}", W, T.acc))

    Ui.SetFont("s10 Norm c" T.txt, "Segoe UI")
    Ui.status := Ui.AddText(Format("x{} y62 w{} h40", M, W - 2 * M), "")

    Ui.SetFont("s8 Bold c" T.dim, "Segoe UI")
    Ui.evalLbl := Ui.AddText(Format("x{} y108 w112 h16", M), "WIN CHANCE")
    Ui.SetFont("s8 Bold c4DF0A0")
    Ui.bestLbl := Ui.AddText(Format("x{} y108 w96 h16", M + 116), Chr(0x25CF) " YOUR BEST")
    Ui.SetFont("s8 Bold cFF6B6B")
    Ui.theirLbl := Ui.AddText(Format("x{} y108 w96 h16", M + 214), Chr(0x25CF) " THEIR BEST")
    Ui.SetFont("s20 Bold c" T.txt, "Consolas")
    Ui.eval := Ui.AddText(Format("x{} y124 w112 h36", M), "50%")
    Ui.SetFont("s13 Bold c4DF0A0", "Consolas")
    Ui.best := Ui.AddText(Format("x{} y131 w96 h28", M + 116), "-")
    Ui.SetFont("s13 Bold cFF6B6B", "Consolas")
    Ui.theirs := Ui.AddText(Format("x{} y131 w96 h28", M + 214), "-")
    Ui.bar := Ui.AddProgress(Format("x{} y166 w{} h8 Range0-1000 cF2F2F2 Background2A2E38", M, W - 2 * M), 500)

    S := 36, bx := (W - 8 * S) // 2, by := 186
    Ui.AddText(Format("x{} y{} w{} h{} Background{}", bx - 3, by - 3, 8 * S + 6, 8 * S + 6, T.line))
    Ui.boardPic := Ui.AddPicture(Format("x{} y{} w{} h{}", bx, by, 8 * S, 8 * S))

    y := by + 8 * S + 12
    Ui.SetFont("s9 Norm c" T.dim, "Segoe UI")
    Ui.info := Ui.AddText(Format("x{} y{} w{} h18", M, y, W - 2 * M), "Engine starts with the first game")
    Ui.SetFont("s9 Bold c" T.txt, "Segoe UI")
    Ui.count := Ui.AddText(Format("x{} y{} w{} h18", M, y + 19, W - 2 * M), ""), y += 20
    Ui.SetFont("s10 Norm c" T.txt, "Consolas")
    Ui.moves := Ui.AddEdit(Format("x{} y{} w{} h86 ReadOnly -E0x200 -VScroll Background{}", M, y + 22, W - 2 * M, T.card), "")

    y += 114
    Ui.SetFont("s10 Bold c4DF0A0", "Segoe UI")
    Ui.wins := UiButton(M, y, 54, 24, "", (*) => AddResult("Wins"), T.card, T.btnH)
    Ui.SetFont("cFF6B6B")
    Ui.losses := UiButton(M + 58, y, 54, 24, "", (*) => AddResult("Losses"), T.card, T.btnH)
    Ui.SetFont("c" T.txt)
    Ui.draws := UiButton(M + 116, y, 54, 24, "", (*) => AddResult("Draws"), T.card, T.btnH)
    for c, which in Map(Ui.wins, "Wins", Ui.losses, "Losses", Ui.draws, "Draws")
        c.OnEvent("ContextMenu", TakeOne.Bind(which))
    TakeOne(which, *) => AddResult(which, -1)
    Ui.SetFont("s9 Norm c" T.dim)
    Ui.streak := Ui.AddText(Format("x{} y{} w{} h24 Right +0x200", M + 174, y, W - 2 * M - 174), "")

    y += 30
    Ui.SetFont("s9 Bold c" T.txt, "Segoe UI")
    Ui.lvl := UiButton(M, y, W - 2 * M, 22, "", ProfileOpen, T.card, T.btnH), Ui.lvl.Opt("-Center"), Ui.lvlBar := Ui.AddProgress(Format("x{} y{} w{} h4 Range0-1000 c{} Background{}", M, y + 22, W - 2 * M, T.acc, T.line), 0)

    y += 34
    Ui.SetFont("s10 Bold c" T.txt, "Segoe UI")
    UiButton(M, y, 92, 38, "MARK", (*) => UiMarkHelp(), T.btn, T.btnH)
    UiButton(M + 98, y, 100, 38, "HINT", (*) => NextHint(), T.btn, T.btnH)
    Ui.run := UiButton(W - M - 104, y, 104, 38, "", (*) => ToggleRun(), "1E7A52", "26996A")

    y += 46
    Ui.SetFont("s9 Bold c" T.txt, "Segoe UI")
    Ui.auto := UiButton(M, y, 151, 32, "AUTOMATIC", (*) => SetMode("Auto"), T.btn, T.btnH)
    Ui.manual := UiButton(M + 157, y, 151, 32, "MANUAL", (*) => SetMode("Manual"), T.btn, T.btnH)

    y += 38
    Ui.queue := UiButton(M, y, 194, 32, "", (*) => QueueToggle(), T.btn, T.btnH)
    UiButton(M + 200, y, 108, 32, "SET BUTTONS", (*) => QueueClear(), T.btn, T.btnH)

    y += 38
    UiButton(M, y, 151, 32, "GAMES", LastOpen, T.btn, T.btnH)
    UiButton(M + 157, y, 151, 32, "STATS AND FRIENDS", ProfileOpen, T.btn, T.btnH)

    y += 44
    Ui.AddText(Format("x0 y{} w{} h1 Background{}", y, W, T.line))
    Ui.SetFont("s8 Norm c" T.dim, "Segoe UI")
    Ui.AddText(Format("x{} y{} w{} h32 Center", M, y + 8, W - 2 * M), "F11 mark  " Chr(0xB7) "  F12 start/stop  " Chr(0xB7) "  F10 auto/manual`nF8 hint  " Chr(0xB7) "  F9 queue button  " Chr(0xB7) "  Ctrl+F11 hide  " Chr(0xB7) "  Ctrl+F12 quit")
    H := y + 48

    UiStats(), UiMode(), UiQueue(), UiRun(), UiBoard(), LevelShow()
    UiStatus("Ready. Mark the board with F11, then press " T.go ".")
    OnMessage(0x201, UiDrag)
    OnMessage(0x200, UiHover)
    px := IniRead(Ini, "Panel", "X", ""), py := IniRead(Ini, "Panel", "Y", "")
    if (px = "")
        px := A_ScreenWidth - W - 40, py := 80
    Ui.Show(Format("x{} y{} w{} h{} NoActivate", px, py, W, H))
    Ui.shown := true
    PanelSeen(), OnMessage(0x3, (*) => (PanelSeen(), "")), SetTimer(PanelSeen, 500)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", Ui.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    c := Integer("0x" T.line)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", Ui.Hwnd, "uint", 34, "uint*", (c & 0xFF) << 16 | (c & 0xFF00) | (c >> 16), "uint", 4)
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

; Lets others see the panel on a screen share, but only while it is well clear of the board: my own pictures of the
; board would have it in them too. Says whether that just changed.
PanelSeen(*) {
    static was := ""
    PopupSeen(Upd.win)
    if (!IsObject(Ui) || !Ui.HasProp("shown") || !Ui.shown)
        return false
    try WinGetPos &x, &y, &w, &h, Ui.Hwnd
    catch
        return false
    m := Round(0.21 * Max(Brd.w, Brd.h))
    clear := x >= Brd.x + Brd.w + m || x + w <= Brd.x - m || y >= Brd.y + Brd.h + m || y + h <= Brd.y - m
    how := StreamOn && clear ? 0 : 0x11
    if (was = Ui.Hwnd " " how)
        return false
    was := Ui.Hwnd " " how
    DllCall("SetWindowDisplayAffinity", "ptr", Ui.Hwnd, "uint", how)
    return true
}

UiButton(x, y, w, h, label, fn, col, hover, font := "") {
    if (font != "")
        Ui.SetFont(font)
    b := Ui.AddText(Format("x{} y{} w{} h{} Center +0x200 Background{}", x, y, w, h, col), label)
    b.OnEvent("Click", fn)
    Ui.btn[b.Hwnd] := {ctl: b, col: col, hover: hover}
    return b
}

UiHover(wp, lp, msg, hwnd) {
    static last := 0
    if !IsObject(Ui) || hwnd = last
        return
    if Ui.btn.Has(last)
        Ui.btn[last].ctl.Opt("Background" Ui.btn[last].col), Ui.btn[last].ctl.Redraw()
    last := hwnd
    if Ui.btn.Has(hwnd)
        Ui.btn[hwnd].ctl.Opt("Background" Ui.btn[hwnd].hover), Ui.btn[hwnd].ctl.Redraw()
}

UiDrag(wp, lp, msg, hwnd) {
    if IsObject(Ui) && !Ui.btn.Has(hwnd) && (hwnd = Ui.Hwnd || DllCall("GetParent", "ptr", hwnd, "ptr") = Ui.Hwnd)
        && hwnd != Ui.moves.Hwnd
        PostMessage 0xA1, 2, , , "ahk_id " Ui.Hwnd
}

UiToggle() {
    if !IsObject(Ui)
        return
    if Ui.shown := !Ui.shown
        Ui.Show("NoActivate")
    else
        Ui.Hide()
}

UiMarkHelp() => UiStatus("Hover the board's TOP-LEFT corner and press F11, then its BOTTOM-RIGHT corner and F11 again.", "FFD166")

UiStatus(msg, col := "") {
    if !IsObject(Ui)
        return
    c := col != "" ? col : InStr(msg, "Stopped") || InStr(msg, "can't") || InStr(msg, "Can't") ? "FF6B6B"
        : InStr(msg, "Thinking") ? "FFD166" : InStr(msg, "Your turn") = 1 ? "4DF0A0" : Ui.T.txt
    if (Ui.T.say != "")
        msg := Ui.T.say msg
    if (Gm.talk != "" && A_TickCount < Gm.talkTill && StrLen(msg) <= 46)
        msg .= "`n" Gm.talk
    Ui.status.SetFont("c" c)
    Ui.status.Value := msg
}

UiRun() {
    if !IsObject(Ui)
        return
    b := Ui.btn[Ui.run.Hwnd]
    if Gm.running
        Ui.run.Value := Chr(0x25A0) "  STOP", b.col := "8A2433", b.hover := "A82E40"
    else
        Ui.run.Value := Chr(0x25B6) "  " Ui.T.go, b.col := "1E7A52", b.hover := "26996A"
    Ui.run.Opt("Background" b.col), Ui.run.Redraw()
}

UiMode() {
    if !IsObject(Ui)
        return
    for c, on in Map(Ui.auto, PlayMode != "Manual", Ui.manual, PlayMode = "Manual") {
        b := Ui.btn[c.Hwnd]
        b.col := on ? "1E7A52" : Ui.T.btn, b.hover := on ? "26996A" : Ui.T.btnH
        c.SetFont("c" (on ? "FFFFFF" : Ui.T.dim)), c.Opt("Background" b.col), c.Redraw()
    }
}

UiQueue() {
    if !IsObject(Ui)
        return
    b := Ui.btn[Ui.queue.Hwnd], on := QueueOn && QBtns.Length
    Ui.queue.Value := "AUTO QUEUE: " (!QueueOn ? "OFF" : !QBtns.Length ? "SET F9" : "ON (" QBtns.Length ")")
    b.col := on ? "1E7A52" : Ui.T.btn, b.hover := on ? "26996A" : Ui.T.btnH
    Ui.queue.SetFont("c" (on ? "FFFFFF" : Ui.T.dim)), Ui.queue.Opt("Background" b.col), Ui.queue.Redraw()
}

; ---------------------------------------------------------------- trash talk and sounds
; Looks at the moves since last time. The biggest thing that happened gets the sound, and maybe a line in the panel.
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
    PlayFx(what = "promoed" ? "lose" : what = "checked" ? "check" : what)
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
    last := txt, Gm.talk := StrReplace(txt, "{}", names.Has(piece) ? names[piece] : "piece"), Gm.talkTill := A_TickCount + 9000
}

; Made here instead of kept in sound files, so the script is all anyone needs. Each note is [pitch, milliseconds].
PlayFx(name) {
    static made := Map(), notes := Map("take", [[540, 40], [270, 100]], "lose", [[310, 70], [185, 150]], "check", [[880, 80], [1175, 150]]
        , "promo", [[523, 70], [659, 70], [784, 70], [1047, 220]], "Wins", [[523, 110], [659, 110], [784, 110], [1047, 230], [784, 110], [1047, 520]]
        , "Losses", [[392, 230], [370, 230], [349, 230], [330, 620]], "Draws", [[440, 150], [440, 260]])
    if !(Fun & 2)
        return
    if !made.Has(name)
        made[name] := MakeWav(notes[name])
    DllCall("winmm\PlaySoundW", "ptr", made[name], "ptr", 0, "uint", 7)          ; carries on while the game does
}

MakeWav(notes) {
    rate := 22050, n := 0
    for x in notes
        n += rate * x[2] // 1000
    w := Buffer(44 + n * 2, 0), at := 44
    StrPut("RIFF", w, 4, "CP0"), NumPut("uint", 36 + n * 2, w, 4), StrPut("WAVEfmt ", w.Ptr + 8, 8, "CP0")
    NumPut("uint", 16, "ushort", 1, "ushort", 1, "uint", rate, "uint", rate * 2, "ushort", 2, "ushort", 16, w, 16)
    StrPut("data", w.Ptr + 36, 4, "CP0"), NumPut("uint", n * 2, w, 40)
    for x in notes {
        c := rate * x[2] // 1000, k := 6.2831853 * x[1] / rate
        Loop c {
            i := A_Index, v := (Sin(k * i) + 0.35 * Sin(2 * k * i)) * Exp(-3 * i / c) * Min(1, i / 60, (c - i) / 60)
            NumPut("short", Round(v * 8500), w, at), at += 2
        }
    }
    return w
}

; ---------------------------------------------------------------- the last game: how it went, and playing it back
GameEnded(res) {
    how := GameStyle(), Gm.result := res, PlayFx(res), Talk(res)
    IniWrite Number(IniRead(Ini, "Styles", how " " res, 0)) + 1, Ini, "Styles", how " " res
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
    LastG := {start: Gm.start, first: Gm.first, my: Gm.my, flip: Gm.flip, fen: Gm.fen, moves: Gm.moves.Clone(), res: Gm.result, style: StyleName(GameStyle()), vals: [], best: [], busy: false, slot: 0, at: A_Now}
    SaveGame(LastG)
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

LastOpen(*) {
    global GameWin
    LoadLast()
    at := ""
    if GameOpen() {
        GameWin.GetPos(&gx, &gy), at := " x" gx " y" gy
        GameWin.Destroy()
    }
    T := IsObject(Ui) ? Ui.T : Themes["Dark"], g := LastG
    W := Gui("+AlwaysOnTop +ToolWindow -DPIScale", "Chess Player - Games")
    GameWin := W, W.T := T, W.at := 0
    W.BackColor := T.bg
    W.SetFont("s15 Bold c" T.txt, "Segoe UI"), games := GameList(), names := [], now := 0
    W.SetFont("s9 Norm c" T.dim, "Segoe UI")
    for i, x in games
        names.Push(x[2]), now := IsObject(g) && x[1] = g.slot ? i : now
    if names.Length {
        W.SetFont("s10 Norm c000000"), d := W.AddDropDownList("x22 y16 w384 Choose" now, names), d.OnEvent("Change", (c, *) => GamePick(games[c.Value][1]))
        W.SetFont("s9 Norm c" T.dim)
    } else
        W.SetFont("s15 Bold c" T.txt), W.AddText("x22 y14 w384", "Your games"), W.SetFont("s9 Norm c" T.dim)
    W.AddText("x22 y48 w384", !IsObject(g) ? "Play one, then come back here." : (g.res = "Wins" ? "You won" : g.res = "Losses" ? "You lost" : g.res = "Draws" ? "Draw" : "Stopped early") "  " Chr(0xB7) "  you were " (g.my = "w" ? "white" : "black") "  " Chr(0xB7) "  " g.style (g.fen != "" ? "  " Chr(0xB7) "  from the middle on" : ""))
    W.pic := W.AddPicture("x22 y72 w384 h384")
    W.SetFont("s10 Norm c" T.txt), W.say := W.AddText("x22 y466 w384 h40", "")
    W.SetFont("s10 Bold c" T.txt)
    for i, b in [["START", 52, (*) => ReplayTo(0)], [Chr(0x25C0), 52, (*) => ReplayTo(W.at - 1)], [Chr(0x25B6), 52, (*) => ReplayTo(W.at + 1)], ["END", 52, (*) => ReplayTo(999)], ["NEXT MISTAKE", 144, (*) => ReplayMistake()]] {
        c := W.AddText(Format("x{} y512 w{} h34 Center +0x200 Background{}", 22 + (i - 1) * 60, b[2], T.btn), b[1])
        c.OnEvent("Click", b[3]), c.OnEvent("DoubleClick", b[3])
    }
    W.SetFont("s10 Norm c" T.txt, "Consolas"), W.sum := W.AddText("x424 y22 w270 h84", "")
    W.SetFont("s10 Norm c" T.txt, "Consolas"), W.list := W.AddListBox("x424 y112 w270 h162 AltSubmit Background" T.card, [])
    W.list.OnEvent("Change", (c, *) => ReplayTo(c.Value - 1))
    W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText("x424 y282 w270", "WINS BY PLAY STYLE")
    W.SetFont("s9 Norm c" T.txt, "Segoe UI"), rows := 0
    for name in WinStyles {
        won := StyleCount(name, "Wins"), lost := StyleCount(name, "Losses"), drew := StyleCount(name, "Draws")
        if (won + lost + drew = 0)
            continue
        W.AddText(Format("x424 y{} w130", 300 + rows * 18), name), W.AddText(Format("x554 y{} w140", 300 + rows * 18), won " won, " lost " lost" (drew ? ", " drew " drew" : "")), rows++
    }
    if !rows
        W.AddText("x424 y300 w270", "Counts from the next game you finish.")
    W.SetFont("s10 Bold cFFFFFF"), c := W.AddText("x424 y512 w270 h34 Center +0x200 Background1E7A52", "SAVE AS GIF"), c.OnEvent("Click", GifSave)
    W.OnEvent("Escape", (*) => W.Destroy())
    W.Show("w716 h564" (at != "" ? at : "")), ReplayFill()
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
        BoardPic(W.pic, StartBoard(), false, 48, W.T)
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
    opt := {hi: Map(), arrows: []}, txt := "The start. Use the arrow keys or click a move."
    if k {
        m := g.moves[k], opt.hi[Sq(SubStr(m, 1, 2))] := 0x90F5F682, opt.hi[Sq(SubStr(m, 3, 2))] := 0x90F5F682
        txt := (Mod(k, 2) = (g.first = g.my) ? "You" : "Bot") ": " UiMoveText(m)
        if W.judge.mark.Length {
            mark := W.judge.mark[k], txt .= "   " says[mark]
            if (InStr(mark, "?") && StrLen(g.best[k]) >= 4)
                txt .= ". Better was " UiMoveText(g.best[k]), opt.arrows.Push([g.best[k], 0xC081B64C])
        }
    }
    BoardPic(W.pic, b, g.flip, 48, W.T, opt)
    W.say.Value := txt, W.list.Choose(k + 1)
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
; What this game is played in: a kind, or the style itself for a mix. Random picks another one for every game.
GameStyle() {
    static last := "", all := ["Aggressive", "Attack", "Checks", "Sacrifice", "Pawn storm", "Troll", "King walk", "Rook army", "Knight army", "Queen army", "Bishop army", "Speedrun", "Pacifist", "Humiliation", "Copycat"]
    kind := KindOf(PlayStyle)
    if (kind != "Random")
        return kind = "" || kind = "Mix" ? PlayStyle : kind
    while (Gm.roll = "") {
        x := all[Random(1, all.Length)]
        if (x != last)
            Gm.roll := last := x
    }
    return Gm.roll
}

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
    box := g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000020 -DPIScale", "Chess Player - Achievement")
    WinSetTransparent 250, g.Hwnd
    g.BackColor := T.card, g.AddText(Format("x0 y0 w{} h3 BackgroundFFC83D", W))
    g.SetFont("s9 Bold cFFC83D", "Segoe UI"), g.AddText(Format("x18 y14 w{}", W - 36), head != "" ? head : got.Length > 1 ? got.Length " ACHIEVEMENTS UNLOCKED" : "ACHIEVEMENT UNLOCKED")
    Loop rows {
        a := got[A_Index], y := A_Index * 40 - 2
        g.SetFont("s11 Bold c" T.txt), g.AddText(Format("x18 y{} w{} h20", y, W - 36), Chr(0x2605) " " a[2])
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x36 y{} w{} h18", y + 20, W - 54), a[3])
    }
    if (got.Length > rows)
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y{} w{} h18", H - 26, W - 36), "and " got.Length - rows " more")
    at := UpdateSpot(W, H, true)
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g)
    SetTimer () => Shut(g), -7000
    Shut(x) {
        try x.Destroy()
    }
}

AwardsOpen(*) {
    static win := ""
    try win.Destroy()
    T := Ui.T, list := AwardList(), have := 0
    win := g := Gui("+AlwaysOnTop +ToolWindow -DPIScale", "Chess Player - Achievements"), g.BackColor := T.bg
    for a in list
        have += IniRead(Ini, "Awards", a[1], "") != ""
    g.SetFont("s15 Bold c" T.txt, "Segoe UI"), g.AddText("x22 y16 w300", "Achievements")
    g.SetFont("s9 Norm c" T.dim), g.AddText("x22 y46 w300", have " of " list.Length)
    g.AddProgress(Format("x22 y68 w656 h6 Range0-{} cFFC83D Background{}", list.Length, T.line), have)
    for i, a in list {
        day := IniRead(Ini, "Awards", a[1], ""), half := Ceil(list.Length / 2), x := i > half ? 358 : 22, y := 88 + Mod(i - 1, half) * 42
        g.SetFont("s15 Norm c" (day != "" ? "FFC83D" : T.line), "Segoe UI Symbol"), g.AddText(Format("x{} y{} w28 h32 +0x200", x, y), Chr(day != "" ? 0x2605 : 0x2606))
        g.SetFont("s10 Bold c" (day != "" ? T.txt : T.dim), "Segoe UI"), g.AddText(Format("x{} y{} w290 h18", x + 32, y), a[2])
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x{} y{} w290 h17", x + 32, y + 18), a[3])
    }
    g.OnEvent("Escape", (*) => g.Destroy()), g.Show("w700 h" 100 + Ceil(list.Length / 2) * 42)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 20, "int*", 1, "uint", 4)
}

; ---------------------------------------------------------------- the win screen
; Confetti and CHECKMATE over the board for four seconds. Clicks go straight through it.
WinScreen(line) {
    static on := ""
    if IsObject(on)
        return
    W := 900, H := 560, cols := [0xFFFFC83D, 0xFF4DF0A0, 0xFFFF6B6B, 0xFF5AB0FF, 0xFFC08CFF, 0xFFFFFFFF], bits := []
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020 -DPIScale", "Chess Player - Checkmate")
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", StreamOn && !QueueOn ? 0 : 0x11)
    Loop 110
        bits.Push({x: W / 2 + Random(-60, 60), y: H * 0.55, vx: Random(-560, 560), vy: Random(-900, -250), s: Random(7, 14), c: cols[Mod(A_Index, 6) + 1], t: Random(0, 628) / 100, r: Random(4, 11)})
    g.Show(Format("x{} y{} w{} h{} NoActivate", Round(Brd.x + Brd.w / 2 - W / 2), Round(Brd.y + Brd.h / 2 - H / 2), W, H))
    on := g, t0 := A_TickCount
    SetTimer Frame_, 33
    Frame_() {
        s := (A_TickCount - t0) / 1000
        if (s > 4) {
            SetTimer Frame_, 0
            on := "", g.Destroy()
            return
        }
        bg := GBegin(W, H), gr := bg[2]
        for b in bits {
            wide := b.s * Abs(Cos(b.t + b.r * s)), x := b.x + b.vx * s * (1 - s * 0.08), y := b.y + b.vy * s + 330 * s * s
            if (y < H && x > 0 && x < W)
                GFill(gr, b.c, x - wide / 2, y, Max(1.5, wide), b.s * 1.4)
        }
        grow := s < 0.35 ? 1.25 * s / 0.35 : s < 0.5 ? 1.25 - 0.25 * (s - 0.35) / 0.15 : 1
        for d in [[-3, 0], [3, 0], [0, -3], [0, 3], [4, 5]]
            GText(gr, "CHECKMATE", d[1], H * 0.32 + d[2], W, 120, 0xE0101014, Max(1, 100 * grow))
        GText(gr, "CHECKMATE", 0, H * 0.32, W, 120, 0xFFFFC83D, Max(1, 100 * grow))
        if (s > 0.5) {
            for d in [[-2, 0], [2, 0], [0, -2], [0, 2]]
                GText(gr, line, d[1], H * 0.53 + d[2], W, 44, 0xE0101014, 28)
            GText(gr, line, 0, H * 0.53, W, 44, 0xFFFFFFFF, 28)
        }
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", bg[1], "ptr*", &hbm := 0, "uint", 0)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("gdiplus\GdipDisposeImage", "ptr", bg[1])
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr"), old := DllCall("SelectObject", "ptr", dc, "ptr", hbm, "ptr")
        DllCall("UpdateLayeredWindow", "ptr", g.Hwnd, "ptr", 0, "ptr", 0, "int64*", W | H << 32, "ptr", dc, "int64*", 0, "uint", 0, "uint*", 0x01000000 | Round(255 * Max(0, Min(1, (4 - s) / 0.6))) << 16, "uint", 2)
        DllCall("SelectObject", "ptr", dc, "ptr", old), DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", hbm)
    }
}

; ---------------------------------------------------------------- the last 20 games
; Each has a place of its own in "Chess Games.ini"; the newest takes the place of the oldest.
SaveGame(g) {
    if !g.slot
        g.slot := Mod(Number(IniRead(GamesIni, "Games", "Last", 0)), 20) + 1, IniWrite(g.slot, GamesIni, "Games", "Last")
    s := "Game" g.slot
    for k, v in Map("Start", Together(g.start, ""), "First", g.first, "My", g.my, "Flip", g.flip, "Fen", g.fen, "Moves", Together(g.moves), "Result", g.res, "Style", g.style, "Vals", Together(g.vals), "Best", Together(g.best), "At", g.at)
        IniWrite v, GamesIni, s, k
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
    was := LevelOf(XpNow()), IniWrite(XpNow() + n, Ini, "Profile", "XP"), now := LevelOf(XpNow()), Gm.gain := n
    if (now > was)
        got.InsertAt(1, ["lvl", "Level " now "!", TitleOf(now) != TitleOf(was) ? "New title: " TitleOf(now) : TitleOf(now)])
    LevelShow()
}

LevelShow() {
    if (!IsObject(Ui) || !Ui.HasProp("lvl"))
        return
    xp := XpNow(), l := LevelOf(xp), a := XpFor(l), b := XpFor(l + 1)
    Ui.lvl.Value := "  Level " l "  " Chr(0xB7) "  " TitleOf(l) "  " Chr(0xB7) "  " (Gm.HasProp("gain") && Gm.gain ? "+" Gm.gain " XP" : (b - xp) " XP to go")
    Ui.lvlBar.Value := Round(1000 * (xp - a) / (b - a))
}

; How many of the army's pieces I have right now, and the most I ever had at once.
CountShow() {
    static armies := Map("Rook army", "r", "Knight army", "n", "Queen army", "q", "Bishop army", "b")
    if (!IsObject(Ui) || !Ui.HasProp("count"))
        return
    how := GameStyle(), p := armies.Has(how) ? armies[how] : "r", n := 0, c := Gm.my = "w" ? StrUpper(p) : p, best := Best_(p)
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
    return {id: IniRead(Ini, "Profile", "Id", "00000000"), xp: XpNow(), w: Num("Stats", "Wins"), l: Num("Stats", "Losses"), d: Num("Stats", "Draws"), run: Max(0, Num("Stats", "Best"), Num("Stats", "Streak")), fast: Best_("Fast"), rooks: Best_("r"), got: got, name: name = "" ? "Player" : name}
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

; ---------------------------------------------------------------- the profile window: stats, challenges, friends, share card
ProfileOpen(say := "", *) {
    global ProWin
    at := "", say := IsObject(say) ? "" : say
    try ProWin.GetPos(&wx, &wy), at := " x" wx " y" wy, ProWin.Destroy()
    T := Ui.T, me := MyStats(), l := LevelOf(me.xp), W := Gui("+AlwaysOnTop +ToolWindow -DPIScale", "Chess Player - Profile"), ProWin := W, W.BackColor := T.bg
    Btn(x, y, wide, label, fn, col := "", fg := "") {
        W.SetFont("s10 Bold c" (fg = "" ? T.txt : fg), "Segoe UI"), c := W.AddText(Format("x{} y{} w{} h34 Center +0x200 Background{}", x, y, wide, col = "" ? T.btn : col), label), c.OnEvent("Click", fn)
        return c
    }
    Head(x, y, txt) => (W.SetFont("s8 Bold c" T.dim, "Segoe UI"), W.AddText(Format("x{} y{} w330", x, y), txt))
    W.SetFont("s14 Bold c" T.txt, "Segoe UI")
    e := W.AddEdit("x22 y18 w230 h32 -E0x200 Limit16 Background" T.card, me.name = "Player" ? "" : me.name), SendMessage(0x1501, 1, StrPtr("Your name"), e)
    e.OnEvent("Change", (c, *) => IniWrite(CleanName(c.Value), Ini, "Profile", "Name"))
    W.SetFont("s10 Bold c" T.acc), W.AddText("x264 y25 w100 Right", "Level " l)
    W.SetFont("s10 Norm c" T.txt), W.AddText("x22 y58 w342", TitleOf(l) "  " Chr(0xB7) "  " me.xp - XpFor(l) " of " XpFor(l + 1) - XpFor(l) " XP to level " l + 1)
    W.AddProgress(Format("x22 y80 w342 h8 Range0-1000 c{} Background{}", T.acc, T.line), Round(1000 * (me.xp - XpFor(l)) / (XpFor(l + 1) - XpFor(l))))
    for i, b in [["WIN RATE", WinRate(me) "%"], ["WINS", me.w], ["BEST STREAK", me.run], ["FASTEST WIN", me.fast ? me.fast " moves" : "-"], ["MOST ROOKS", me.rooks ? me.rooks : "-"], ["ACHIEVEMENTS", me.got "/" AwardList().Length]] {
        x := 22 + Mod(i - 1, 3) * 116, y := 102 + (i - 1) // 3 * 58
        W.AddText(Format("x{} y{} w110 h52 Background{}", x, y, T.card)), W.SetFont("s7 Bold c" T.dim), W.AddText(Format("x{} y{} w100 h14 BackgroundTrans", x + 8, y + 6), b[1])
        W.SetFont("s14 Bold c" T.txt), W.AddText(Format("x{} y{} w100 h26 BackgroundTrans", x + 8, y + 20), b[2])
    }
    Head(22, 226, "THE LAST 14 DAYS")
    pic := W.AddPicture("x22 y244 w342 h150"), bg := GBegin(342, 150), DayGraph(bg[2], 342, 150, T), GEnd(pic, bg)
    Btn(22, 408, 168, "SHARE CARD", (*) => (Done_(CardSave())), "1E7A52", "FFFFFF"), Btn(196, 408, 168, "ACHIEVEMENTS", AwardsOpen)
    Head(388, 20, "TODAY'S CHALLENGES")
    for i, c in ChallengeList() {
        y := 40 + (i - 1) * 40, ok := c.n >= c.need
        W.SetFont("s15 Norm c" (ok ? T.acc : T.line), "Segoe UI Symbol"), W.AddText(Format("x388 y{} w26 h30 +0x200", y), Chr(ok ? 0x2714 : 0x25CB))
        W.SetFont("s10 Bold c" (ok ? T.dim : T.txt), "Segoe UI"), W.AddText(Format("x418 y{} w230 h18", y), c.txt)
        W.SetFont("s9 Norm c" T.dim), W.AddText(Format("x418 y{} w230 h17", y + 17), ok ? "Done, +" c.xp " XP" : (c.need > 1 ? c.n " of " c.need "  " Chr(0xB7) "  " : "") c.xp " XP")
    }
    live := BoardAt != "" && Net.state = "member" && !Net.codes
    Head(388, 170, live ? "LIVE LEADERBOARD" : "YOU AND YOUR FRIENDS")
    W.SetFont("s8 Norm c" T.dim)
    for p in [[388, 120, "NAME"], [514, 40, "LEVEL"], [560, 38, "WINS"], [602, 44, "WIN %"], [650, 42, "ROOKS"], [696, 40, live ? "SEEN" : ""]]
        W.AddText(Format("x{} y190 w{}", p[1], p[2]), p[3])
    W.SetFont("s10 Norm c" T.txt)
    lv := W.AddListView("x386 y208 w350 h150 -Hdr -Multi -E0x200 +0x4 +LV0x10000 Background" T.card, ["n", "l", "w", "p", "r", "s", "id"])
    Fill_() {
        r := lv.GetNext(), keep := r ? lv.GetText(r, 7) : "", all := []
        if live {
            for s in Net.list {
                at_ := 1
                while (at_ <= all.Length && all[at_].xp >= s.xp)
                    at_++
                all.InsertAt(at_, s)
            }
        } else
            all := Ranking()
        lv.Opt("-Redraw"), lv.Delete()
        for i, s in all {
            mine := s.HasProp("me") && s.me
            lv.Add(keep != "" && s.id = keep && !mine ? "Select" : "", i ".  " (live && s.playing ? Chr(0x25CF) " " : "") s.name (mine ? " (you)" : ""), LevelOf(s.xp), s.w, WinRate(s), s.rooks ? s.rooks : "-", live ? Ago(s.ago) : "", mine ? "" : s.id)
        }
        for i, wide in live ? [124, 46, 42, 48, 44, 44, 0] : [124, 46, 42, 48, 44, 0, 0]
            lv.ModifyCol(i, wide)
        lv.Opt("+Redraw")
        if live
            line.Value := Net.bad = "offline" ? "Can't reach the leaderboard right now. It keeps trying." : !Net.heard ? "Getting the leaderboard..." : Chr(0x25CF) " = playing right now. It updates by itself." (Net.owner && !Net.open ? " New people can't ask to join." : "")
    }
    if live {
        Btn(388, 366, 110, "REFRESH", (*) => (Done_("Looking..."), NetSend("look")))
        if Net.owner
            Btn(506, 366, 110, "KICK", (*) => Kick_()), Btn(624, 366, 112, Net.open ? "JOINS: ON" : "JOINS: OFF", (c, *) => (Net.open := !Net.open, c.Value := Net.open ? "JOINS: ON" : "JOINS: OFF", NetSend("open", Net.open ? 1 : 0)))
        else
            Btn(506, 366, 230, "LEAVE", (*) => MsgBox("Leave the live leaderboard? Your row there gets deleted.", "Chess Player", "YesNo 0x40000 Owner" W.Hwnd) = "Yes" ? NetSend("leave") : 0)
        Btn(388, 408, 348, "FRIEND CODES", (*) => (Net.codes := true, ProfileOpen()))
    } else {
        Btn(388, 366, 110, "COPY MY CODE", (*) => (A_Clipboard := CodeMake(MyStats()), Done_("Copied. Send it to a friend: they copy it and press ADD FRIEND.")))
        Btn(506, 366, 110, "ADD FRIEND", (*) => ProfileOpen(FriendAdd(A_Clipboard)), "1E7A52", "FFFFFF")
        Btn(624, 366, 112, "REMOVE", (*) => Gone_())
        if (BoardAt != "" && Net.state = "member")
            Btn(388, 408, 348, "LIVE LEADERBOARD", (*) => (Net.codes := false, ProfileOpen()), "1E7A52", "FFFFFF")
        else if (BoardAt != "")
            Btn(388, 408, 348, Net.state = "waiting" ? "WAITING FOR A YES" : "JOIN THE LIVE LEADERBOARD", (*) => Done_(NetJoin(CleanName(e.Value))), Net.state = "waiting" ? "" : "1E7A52", Net.state = "waiting" ? "" : "FFFFFF")
    }
    W.SetFont("s9 Norm c" T.dim, "Segoe UI")
    line := W.AddText("x388 y448 w348 h34", BoardAt = "" || Net.state != "" ? "To update a friend, copy their newest code and press ADD FRIEND." : "JOIN sends the name you typed and your chess stats to the leaderboard. The owner has to say yes.")
    Done_(txt) => line.Value := txt
    W.fill := (*) => Fill_(), W.say := (this_, txt) => Done_(txt), Fill_()
    if (say != "")
        Done_(say)
    if (live && A_TickCount - Net.looked > 5000)
        NetSend("look")
    Pick_() {
        r := lv.GetNext(), id := r ? lv.GetText(r, 7) : ""
        if (id = "")
            Done_("Click a friend in the list first.")
        return id = "" ? "" : [id, RegExReplace(lv.GetText(r, 1), "^\d+\.\s+(\x{25CF} )?")]
    }
    Gone_() {
        if (x := Pick_())
            IniDelete(Ini, "Friends", x[1]), ProfileOpen(x[2] " is off your list.")
    }
    Kick_() {
        if ((x := Pick_()) && MsgBox("Kick " x[2] " off the leaderboard?", "Chess Player", "YesNo 0x40000 Owner" W.Hwnd) = "Yes")
            NetSend("kick", x[1], (said) => NetSay(said = "ok" ? x[2] " is off the leaderboard." : NetWhy(said)))
    }
    W.OnEvent("Escape", (*) => W.Destroy()), W.Show("w758 h494" at), e.Focus(), SendMessage(0xB1, -1, 0, e), DllCall("SetFocus", "ptr", lv.Hwnd)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", W.Hwnd, "uint", 20, "int*", 1, "uint", 4)
}

; Wins go up, losses go down, a day per bar.
DayGraph(gr, W, H, T) {
    days := [], top := 1, low := 1
    Loop 14 {
        d := FormatTime(DateAdd(A_Now, A_Index - 14, "Days"), "yyyyMMdd"), p := StrSplit(IniRead(Ini, "Days", d, "0|0|0"), "|"), won := p.Length = 3 ? Number(p[1]) : 0, lost := p.Length = 3 ? Number(p[2]) : 0
        days.Push([won, lost, d]), top := Max(top, won), low := Max(low, lost)
    }
    GFill(gr, Argb(T.card), 0, 0, W, H), room := H - 54, unit := room / (top + low), mid := 26 + top * unit, step := (W - 16) / 14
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
    LoadLast(), T := Ui.T, s := MyStats(), l := LevelOf(s.xp), W := 900, H := 480, bg := GBegin(W, H), gr := bg[2], g := LastG, b := StartBoard()
    GFill(gr, Argb(T.bg), 0, 0, W, H), GFill(gr, Argb(T.acc), 0, 0, W, 6)
    GText(gr, s.name, 36, 30, 480, 50, Argb(T.txt), 36, , 0)
    GText(gr, "Level " l "  " Chr(0xB7) "  " TitleOf(l), 38, 80, 480, 30, Argb(T.acc), 20, , 0)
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

; ---------------------------------------------------------------- the live leaderboard
; Only for people who pressed JOIN, and only once the owner said yes. What's sent: the name they typed and their stats.
; The key says who I am over there. It's made here, stays in the ini file, and is never shown to anybody.
NetStats() {
    s := MyStats()
    return s.xp "|" s.w "|" s.l "|" s.d "|" s.run "|" s.fast "|" s.rooks "|" s.got "|" (Gm.running ? 1 : 0) "|" s.name
}

NetPush() {
    if (Net.state = "member" || Net.state = "waiting")
        Net.pushed := A_TickCount, Net.playing := Gm.running, NetSend("push", NetStats())
}

; One at a time, without holding up the game. The newest of each kind is enough.
NetSend(op, arg := "", done := "") {
    if (BoardAt = "" || Net.key = "")
        return
    if Net.req {
        for i, x in Net.queue
            if (x[1] = op && (op = "push" || op = "look"))
                return x[2] := arg
        if (Net.queue.Length < 20)
            Net.queue.Push([op, arg, done])
        return
    }
    since := A_TickCount, Net.looked := A_TickCount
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
        Net.req := "", said := NetHeard(txt)
        if done
            try done(said)
        if Net.queue.Length
            x := Net.queue.RemoveAt(1), NetSend(x[1], x[2], x[3])
    }
}

; Takes in an answer. Gives back "ok", or what went wrong: "offline", "closed", "full", "bad".
NetHeard(txt) {
    l := StrSplit(Trim(txt, "`r`n "), "`n", "`r"), h := l.Length ? StrSplit(l[1], "|") : [""]
    if (h[1] != "ok" || h.Length != 4 || !(h[2] ~= "^(member|waiting|none|no)$")) {
        Net.bad := h[1] ~= "^(closed|full|bad)$" ? h[1] : "offline", NetShow()
        return Net.bad
    }
    was := Net.state, boss := Net.owner, Net.bad := "", Net.state := h[2] = "none" ? "" : h[2], Net.open := h[3] = "1", Net.owner := h[4] = "1", Net.list := [], Net.wait := [], Net.heard := A_TickCount
    for x in l {
        p := StrSplit(x, "|")
        if (p[1] = "W" && p.Length = 3 && p[2] ~= "^[0-9a-f]{12}$")
            Net.wait.Push({id: p[2], name: CleanName(p[3])})
        if (p[1] != "P" || p.Length != 14 || Net.list.Length >= 60 || !(p[2] ~= "^[0-9a-f]{12}$"))
            continue
        ok := true
        Loop 11
            ok := ok && p[A_Index + 2] ~= "^\d{1,10}$"
        if ok
            Net.list.Push({id: p[2], me: p[3] = "1", xp: Number(p[4]), w: Number(p[5]), l: Number(p[6]), d: Number(p[7]), run: Number(p[8]), fast: Number(p[9]), rooks: Number(p[10]), got: Number(p[11]), playing: p[12] = "1", ago: Number(p[13]), name: CleanName(p[14])})
    }
    if (Net.owner != boss) {
        IniWrite(Net.owner, Ini, "Online", "Owner")
        if ProOpen()                                           ; the owner has other buttons
            SetTimer(ProfileOpen.Bind(""), -10)
    }
    if (Net.state != was) {
        IniWrite(Net.state, Ini, "Online", "State")
        if (was = "waiting" && Net.state = "member")
            AwardShow([["net", "You're on the leaderboard!", "Press STATS AND FRIENDS to see it."]], "LIVE LEADERBOARD")
        Net.codes := false, ProOpen() && WinActive(ProWin.Hwnd) ? SetTimer(ProfileOpen.Bind(""), -10) : 0
    }
    NetShow()
    if Net.wait.Length
        SetTimer NetAsk, -200
    return "ok"
}

ProOpen() {
    try return IsObject(ProWin) && WinExist("ahk_id " ProWin.Hwnd)
    return false
}
NetShow() {
    if ProOpen()
        try ProWin.fill()
}

; Every few seconds. Asks for news only when somebody is looking, or when there's something to wait for.
NetTick() {
    if (BoardAt = "" || Net.key = "" || Net.state = "" || Net.state = "no" || Net.req)
        return
    if (Net.state = "member" && (Gm.running != Net.playing && A_TickCount - Net.pushed > 20000 || Gm.running && A_TickCount - Net.pushed > 300000))
        return NetPush()
    gap := A_TickCount - Net.looked
    if (gap > (ProOpen() && Net.state = "member" ? 60000 : 120000) && (ProOpen() || Net.owner || Net.state = "waiting"))
        NetSend("look")
}

NetJoin(name) {
    if (name = "")
        return "Type your name at the top first, then press JOIN."
    if (Net.key = "") {
        b := Buffer(16)
        if DllCall("bcrypt\BCryptGenRandom", "ptr", 0, "ptr", b, "uint", 16, "uint", 2)
            return "Couldn't make your key. Try again."
        Loop 16
            Net.key .= Format("{:02x}", NumGet(b, A_Index - 1, "uchar"))
        IniWrite(Net.key, Ini, "Online", "Key")
    }
    NetSend("join", NetStats(), (said) => NetSay(said != "ok" ? NetWhy(said) : Net.state = "waiting" ? "Asked! You're on it as soon as the owner says yes." : Net.state = "no" ? "The owner said no to this one." : "You're on the leaderboard."))
    return "Asking..."
}
NetWhy(said) => said = "closed" ? "The leaderboard isn't taking new people right now." : said = "full" ? "The leaderboard is full right now. Try again later." : said = "bad" ? "The leaderboard didn't accept that." : "Can't reach the leaderboard. Are you online?"
NetSay(txt) {
    if ProOpen()
        try ProWin.say(txt)
}

; The owner's popup: somebody wants to join. Never takes the keyboard, stays off the board.
NetAsk() {
    if (Net.win || Upd.win || !Net.owner)
        return
    for x in Net.wait
        if !Net.asked.Has(x.id) {
            who := x
            break
        }
    if !IsSet(who)
        return
    Net.asked[who.id] := 1, T := Ui.T, W := 340, H := 146
    g := Net.win := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Join"), g.BackColor := T.card
    g.AddText(Format("x0 y0 w{} h3 Background{}", W, T.acc))
    g.SetFont("s12 Bold c" T.txt, "Segoe UI"), g.AddText(Format("x18 y16 w{} h24 +0x80", W - 36), who.name " wants to join")
    g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y44 w{} h36", W - 36), "They'll see everyone on your live leaderboard. Only say yes if you know who it is.")
    g.SetFont("s10 Bold cFFFFFF"), yes := g.AddText(Format("x18 y{} w148 h34 Center +0x200 Background1E7A52", H - 50), "Yes")
    g.SetFont("c" T.txt), no := g.AddText(Format("x174 y{} w148 h34 Center +0x200 Background{}", H - 50, T.btn), "No")
    Answer(op, *) => (Net.win.Destroy(), Net.win := "", NetSend(op, who.id, (said) => said != "ok" ? Net.asked.Delete(who.id) : 0), SetTimer(NetAsk, -400))
    yes.OnEvent("Click", Answer.Bind("yes")), no.OnEvent("Click", Answer.Bind("no"))
    at := UpdateSpot(W, H), DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g), PlayFx("check")
}

; "now", "5m", "3h", "2d"
Ago(s) => s < 90 ? "now" : s < 3600 ? s // 60 "m" : s < 86400 ? s // 3600 "h" : s // 86400 "d"

; ---------------------------------------------------------------- updates
; Looks at the start and every minute and a half for "version.txt" at UpdateFrom: the newest version, the SHA-256 of its
; script, and what's new, each on a line. A small popup asks, and Yes swaps to it even in the middle of a game: the game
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
    UpdateAsk({v: Trim(l[1]), sum: Trim(l[2]), what: l.Length > 2 ? SubStr(Trim(l[3]), 1, 140) : ""})
}

; The popup. It never takes the keyboard and it stays off the board.
UpdateAsk(new) {
    T := Ui.T, W := 340, H := new.what = "" ? 128 : 170
    g := Upd.win := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 -DPIScale", "Chess Player - Update")
    g.BackColor := T.card
    g.AddText(Format("x0 y0 w{} h3 Background{}", W, T.acc))
    g.SetFont("s12 Bold c" T.txt, "Segoe UI"), g.AddText(Format("x18 y16 w{} h24", W - 36), "New update " new.v " has released")
    if (new.what != "")
        g.SetFont("s9 Norm c" T.dim), g.AddText(Format("x18 y42 w{} h46", W - 36), new.what)
    g.SetFont("s10 Norm c" T.txt), g.AddText(Format("x18 y{} w{} h20", H - 80, W - 36), "Swap to that?")
    g.SetFont("s10 Bold cFFFFFF")
    yes := g.AddText(Format("x18 y{} w148 h34 Center +0x200 Background1E7A52", H - 50), "Yes")
    g.SetFont("c" T.txt), no := g.AddText(Format("x174 y{} w148 h34 Center +0x200 Background{}", H - 50, T.btn), "No")
    yes.OnEvent("Click", (*) => UpdateAnswer(new, true)), no.OnEvent("Click", (*) => UpdateAnswer(new, false))
    at := UpdateSpot(W, H)
    DllCall("SetWindowDisplayAffinity", "ptr", g.Hwnd, "uint", 0x11)
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
    g.Show(Format("x{} y{} w{} h{} NoActivate", at[1], at[2], W, H)), PopupSeen(g)
    PlayFx("check")
}

; On top of the panel, or in a corner if the panel is hidden or on the board. Never where a click of mine could hit it.
UpdateSpot(W, H, low := false) {
    Free(x, y) => !Brd.w || x >= Brd.x + Brd.w + 8 || x + W <= Brd.x - 8 || y >= Brd.y + Brd.h + 8 || y + H <= Brd.y - 8
    if Ui.shown {
        try {
            WinGetPos &px, &py, , &ph, Ui.Hwnd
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
        for k, v in Map("Start", Together(Gm.start, ""), "First", Gm.first, "My", Gm.my, "Flip", Gm.flip, "Fen", Gm.fen, "Moves", Together(Gm.moves), "Log", log, "Shape", Gm.shape, "Played", Gm.played, "Games", Gm.games, "Roll", Gm.roll)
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
    was := {start: Get("Start"), first: Get("First"), my: Get("My"), flip: Get("Flip") = "1", fen: Get("Fen"), moves: Get("Moves"), log: Get("Log"), shape: Get("Shape") = "1", played: Get("Played") = "1", games: Get("Games"), roll: Get("Roll")}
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
    Gm.marks := Map(), Gm.bgSet := "", Gm.moves := [], Gm.log := [], Gm.board := Gm.start, Gm.shape := was.shape, Gm.roll := was.roll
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
UiSettings(*) {
    global UiSet_Win
    try UiSet_Win.Destroy()
    T := IsObject(Ui) ? Ui.T : Themes["Dark"]
    S := Gui("+AlwaysOnTop +ToolWindow -DPIScale", "Chess Player - Settings")
    UiSet_Win := S
    S.BackColor := T.bg, S.MarginX := 22, S.MarginY := 18
    S.SetFont("s15 Bold c" T.txt, "Segoe UI")
    S.AddText("w300", Chr(0x2699) "  Settings")
    S.SetFont("s8 Norm c" T.dim)
    S.AddText("xm y+2 w300", "version " ChessVer)

    UiSetLabel(S, T, "THINK TIME PER MOVE (SECONDS)")
    opts := ["0.5", "1", "2", "3", "5", "8", "12", "20"]
    dMin := S.AddComboBox("xm w90", opts)
    dMin.Text := Format("{:g}", ThinkMin / 1000)
    dMin.OnEvent("Change", (c, *) => UiThinkTyped("ThinkMin", c))
    dMin.GetPos(, &cy)
    S.SetFont("s10 Norm c" T.dim, "Segoe UI")
    S.AddText(Format("x+0 y{} w40 h24 Center +0x200", cy), "to")
    S.SetFont("s10 Norm c000000", "Segoe UI")
    dMax := S.AddComboBox(Format("x+0 y{} w90", cy), opts)
    dMax.Text := Format("{:g}", ThinkMax / 1000)
    dMax.OnEvent("Change", (c, *) => UiThinkTyped("ThinkMax", c))
    S.SetFont("s10 Norm c" T.dim, "Segoe UI")
    S.AddText(Format("x+8 y{} w50 h24 +0x200", cy), "sec")
    S.SetFont("s10 Norm c000000", "Segoe UI")

    levels := [0, 2, 5, 12, 20], lvN := ["800 Elo", "1000 Elo", "1500 Elo", "2000 Elo", "Max"], ls := 5
    for i, v in levels
        ls := Abs(SkillLevel - v) < Abs(SkillLevel - levels[ls]) ? i : ls
    UiSetLabel(S, T, "STRENGTH (Elo is approximate)")
    d := S.AddDropDownList("w300 Choose" ls, lvN), d.OnEvent("Change", (c, *) => UiSet("Skill", levels[c.Value]))

    UiSetLabel(S, T, "PLAY STYLE")
    says := ["Normal (just the best move)", "Aggressive (checks, attacks, sacrifices)", "Troll (silly opening, then the king walks)", "Armies (turns every pawn into one piece)", "Special (speedrun, pacifist, humiliation, random)"], st := 1
    for i, v in PlayStyles
        st := v = PlayStyle ? i : st
    d := S.AddDropDownList("w300 Choose" st, says), d.OnEvent("Change", (c, *) => (UiSet("Style", PlayStyles[c.Value]), Kinds_()))

    S.SetFont("s8 Bold c" T.dim, "Segoe UI"), kl := S.AddText("xm w300 y+16", "WHAT KIND"), S.SetFont("s10 Norm c000000")
    kd := S.AddDropDownList("w300", ["-"]), kd.OnEvent("Change", (c, *) => UiSet("Kind", c.Value)), d.GetPos(, &dy), kd.GetPos(, &ky), open := true
    Kinds_() {                                                  ; the kinds of the style that's picked. Without any it's gone, and the rest moves up
        static more := Map("Mix", "Mix (a bit of everything)", "Attack", "Attack (goes for the king)", "Checks", "Checks (checks whenever it can)", "Sacrifice", "Sacrifice (gives pieces away)", "Pawn storm", "Pawn storm (pushes pawns at the king)", "Silly opening", "Silly opening (then plays for real)", "King walk", "King walk (the king goes for a stroll)", "Copycat", "Copycat (copies the bot's moves)", "Humiliation", "Humiliation (takes everything, then mate)"
            , "Rook army", "Rook army (every pawn a rook, then mate)", "Knight army", "Knight army (every pawn a knight, then mate)", "Queen army", "Queen army (every pawn a queen, then mate)", "Bishop army", "Bishop army (every pawn a bishop, then mate)", "Speedrun", "Speedrun (mate as fast as it can)", "Pacifist", "Pacifist (takes as little as it can)", "Random", "Random (another one every game)")
        has := StyleKinds.Has(PlayStyle)
        if has {
            kd.Delete(), at := 1
            for i, k in StyleKinds[PlayStyle]
                kd.Add([more[k]]), at := k = KindNow[PlayStyle] ? i : at
            kd.Choose(at)
        }
        if (has = open)
            return
        open := has, by := (ky - dy) * (has ? 1 : -1), low := has ? dy : ky, kl.Visible := kd.Visible := has
        for , c in S {
            c.GetPos(, &y)
            if (c != kd && c != kl && y > low)
                c.Move(, y + by)
        }
        if DllCall("IsWindowVisible", "ptr", S.Hwnd)
            S.GetPos(, , , &h), S.Move(, , , h + by)
        WinRedraw(S.Hwnd)
    }
    UiSetLabel(S, T, "MANUAL MODE")
    d := S.AddDropDownList("w300 Choose" (HintMode = 2 && !(Extras & 3) ? 4 : Max(1, [2, 1, 3][Max(1, Min(3, HintMode))])), ["Full help (moves, warnings, ratings)", "Small hint (which piece, F8 for where)", "Nothing until I press F8", "Only the moves"])
    d.OnEvent("Change", (c, *) => (UiSet("Hints", [2, 1, 3, 2][c.Value]), UiSet("Extras", [3, 3, 3, 0][c.Value])))

    Two(a, b) => (S.SetFont("s8 Bold c" T.dim, "Segoe UI"), S.AddText("xm w145 y+16", a), S.AddText("x+10 yp w145", b), S.SetFont("s10 Norm c000000"))
    Two("TALK AND SOUNDS", "WIN SCREEN")
    d := S.AddDropDownList("xm w145 Choose" (4 - (Fun & 3)), ["Both", "Only sounds", "Only trash talk", "None"]), d.OnEvent("Change", (c, *) => UiSet("Fun", 4 - c.Value))
    d := S.AddDropDownList("x+10 yp w145 Choose" (BigWin ? 1 : 2), ["On", "Off"]), d.OnEvent("Change", (c, *) => UiSet("BigWin", c.Value = 1 ? 1 : 0))
    Two("MOUSE SPEED", "MOVE PIECES BY")
    d := S.AddDropDownList("xm w145 Choose" (MouseSpeed + 1), ["Instant", "Fast", "Normal", "Slow"]), d.OnEvent("Change", (c, *) => UiSet("MouseSpeed", c.Value - 1))
    d := S.AddDropDownList("x+10 yp w145 Choose" (DragMoves ? 2 : 1), ["Clicking", "Dragging"]), d.OnEvent("Change", (c, *) => UiSet("Drag", c.Value = 2))
    Two("LEARN FROM LOSSES", "ON SCREEN SHARE")
    d := S.AddDropDownList("xm w145 Choose" (LearnOn ? 1 : 2), ["On", "Off"]), d.OnEvent("Change", (c, *) => UiSet("Learn", c.Value = 1 ? 1 : 0))
    d := S.AddDropDownList("x+10 yp w145 Choose" (StreamOn ? 1 : 2), ["Show it", "Hide it"]), d.OnEvent("Change", (c, *) => UiSet("Stream", c.Value = 1 ? 1 : 0))

    names := [], cur := 1
    for name in ThemeOrder
        names.Push(name), cur := name = UiTheme ? A_Index : cur
    UiSetLabel(S, T, "LOOK")
    d := S.AddDropDownList("w300 Choose" cur, names), d.OnEvent("Change", (c, *) => UiSet("Theme", c.Text))
    Pick(list, now) {
        for i, v in list
            if (v = now)
                return i
        return 1
    }
    Two("BOARD SKIN", "PIECE SKIN")
    looks := ["Theme", "Wood", "Green", "Blue", "Purple", "Pink", "Ice", "Night", "Lava"], d := S.AddDropDownList("xm w145 Choose" Pick(looks, BoardLook), looks), d.OnEvent("Change", (c, *) => UiSet("BoardLook", c.Text))
    looks := ["Classic", "Gold and silver", "Fire and ice", "Neon", "Candy", "Wood", "Ghost"], d := S.AddDropDownList("x+10 yp w145 Choose" Pick(looks, PieceLook), looks), d.OnEvent("Change", (c, *) => UiSet("PieceLook", c.Text))

    S.SetFont("s10 Bold c" T.txt, "Segoe UI")
    b := S.AddText(Format("xm w300 h34 y+24 Center +0x200 Background{}", T.btn), "DONE")
    b.OnEvent("Click", (*) => S.Destroy())
    S.OnEvent("Escape", (*) => S.Destroy())
    x := "", y := ""
    if IsObject(Ui) && Ui.shown {
        WinGetPos &px, &py, , , Ui.Hwnd
        x := " x" Max(0, px - 360), y := " y" py
    }
    Kinds_()
    S.Show("Hide AutoSize" x y), S.GetPos(&sx, &sy, &sw, &sh)
    Loop MonitorGetCount() {                                    ; keep DONE on the screen
        MonitorGetWorkArea(A_Index, &ml, &mt, &mr, &mb)
        if (sx + sw // 2 >= ml && sx + sw // 2 < mr && sy >= mt - 50 && sy < mb)
            S.Move(, Max(mt, Min(sy, mb - sh)))
    }
    S.Show()
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", S.Hwnd, "uint", 20, "int*", 1, "uint", 4)
}

UiThinkTyped(key, c) {
    v := Trim(StrReplace(StrReplace(c.Text, "s"), ",", "."))
    if IsNumber(v) && v >= 0.1 && v <= 60
        UiSet(key, Round(v * 1000))
}

UiSetLabel(S, T, txt) {
    S.SetFont("s8 Bold c" T.dim, "Segoe UI")
    S.AddText("xm w300 y+16", txt)
    S.SetFont("s10 Norm c000000", "Segoe UI")
}

UiSet(key, val) {
    global PlayStyle, ThinkTime, ThinkMin, ThinkMax, SkillLevel, DragMoves, UiTheme, MouseSpeed, LearnOn, HintMode, Extras, StreamOn, Fun, BigWin, BoardLook, PieceLook
    switch key {
        case "BoardLook", "PieceLook":
            key = "BoardLook" ? (BoardLook := val) : (PieceLook := val), UiBoard()
            if GameOpen()
                IsObject(LastG) ? ReplayTo(GameWin.at) : ReplayFill()
        case "ThinkTime": ThinkTime := val
        case "ThinkMin": ThinkMin := val
        case "ThinkMax": ThinkMax := val
        case "Skill": SkillLevel := val
        case "Drag": DragMoves := val
        case "Theme": UiTheme := val
        case "MouseSpeed": MouseSpeed := val
        case "Learn": LearnOn := val
        case "Hints": HintMode := val
        case "Extras": Extras := val
        case "Fun": Fun := val
        case "BigWin": BigWin := val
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
    if (key = "Theme") {
        UiRebuild()
        SetTimer UiSettings, -30
    }
}

UiRebuild() {
    global Ui
    if IsObject(Ui) {
        try {
            WinGetPos &x, &y, , , Ui.Hwnd
            IniWrite x, Ini, "Panel", "X"
            IniWrite y, Ini, "Panel", "Y"
        }
        Ui.Destroy()
    }
    UiInit()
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
    Ui.eval.SetFont("c" ((mate ? s > 0 : s > 30) ? Ui.col.acc : (mate ? s < 0 : s < -30) ? "FF6B6B" : Ui.col.txt))
    Ui.eval.Value := txt
    Ui.evalLbl.Value := "WIN %" (depth ? "  " Chr(0xB7) "  D" depth : "")
    Ui.best.Value := mine = "" ? "-" : UiMoveText(mine)
    Ui.theirs.Value := theirs = "" ? "-" : UiMoveText(theirs)
    Ui.bar.Opt(Gm.my = "w" ? "cF2F2F2 Background2A2E38" : "c2A2E38 BackgroundF2F2F2")
    Ui.bar.Value := pct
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
    BoardPic(Ui.boardPic, board, Gm.flip, 36, Ui.T, opt), CountShow()
}

; ---------------------------------------------------------------- drawing (GDI+): boards with solid pieces, arrows, move icons
GBegin(w, h) {
    static tok := 0
    if !tok {
        DllCall("LoadLibrary", "str", "gdiplus")
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
    }
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bmp := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &gr := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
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

GText(gr, txt, x, y, w, h, argb, size, font := "Segoe UI", align := 1) {
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", font, "ptr", 0, "ptr*", &fam := 0)
    DllCall("gdiplus\GdipCreateFont", "ptr", fam, "float", size, "int", 1, "int", 2, "ptr*", &fnt := 0)
    DllCall("gdiplus\GdipCreateStringFormat", "int", 0, "int", 0, "ptr*", &fmt := 0)
    DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", fmt, "int", align)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", fmt, "int", align)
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
    bg := GBegin(8 * S, 8 * S), BoardDraw(bg[2], board, flip, S, T, opt), GEnd(ctl, bg)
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
    Ui.info.Value := you (KindOf(PlayStyle) = "Random" ? "Random" (Gm.roll != "" ? ": " Gm.roll : " style") : PlayStyle != "Normal" ? StyleName(GameStyle()) (OldStyles.Has(GameStyle()) ? "" : " style") : Gm.engName != "" ? Gm.engName : "engine starts with the first game")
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
