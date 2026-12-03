; ============================================================
;  Pyramid Helper  -  key rhythm / click macro with UI
;  For "How They Build the Pyramids"
;  Requires AutoHotkey v2  (https://www.autohotkey.com)
; ============================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Input"
SetKeyDelay -1, -1
SetMouseDelay -1
ProcessSetPriority "High"
DllCall("Winmm\timeBeginPeriod", "UInt", 1)   ; 1 ms timer resolution for accurate timing

global IniFile      := A_ScriptDir "\PyramidHelper.ini"
global Running      := false
global LoopActive   := false
global CountingDown := false
global RunId        := 0      ; bumps on every start, so an old loop knows to quit
global CurId        := 0
global TargetWin    := 0
global CurrentHotkey := ""
global ActiveKeys   := []
global MouseHeld    := false

; ---- Mode presets (values can be changed in the UI and are saved per mode) ----
;  Key modes:   d1 = Key 1 -> Key 2 press (ms), d2 = Key 2 -> Key 1 press (ms), hold = key hold (ms)
;  Click mode:  chold = hold left click (ms), cpause = pause after release (ms), reps = how many times
;  Bar mode:    watches the timing bar on screen and left-clicks when the needle hits the gold zone
;  Click mode also: trig = trigger key, tdelay = delay after trigger (ms), rhold = right click at end (ms)
global Presets := [
    {name: "W / S  -  fast alternate",   type: "keys",  k1: "w", k2: "s", d1: 10,  d2: 10,  hold: 10, chold: 1000, cpause: 500, reps: 10, trig: "e", tdelay: 0,  rhold: 0},
    {name: "A / D  -  timed",            type: "keys",  k1: "a", k2: "d", d1: 400, d2: 400, hold: 40, chold: 1000, cpause: 500, reps: 10, trig: "e", tdelay: 0,  rhold: 0},
    {name: "Hold Left Click  (x times)", type: "click", k1: "",  k2: "",  d1: 100, d2: 100, hold: 20, chold: 650,  cpause: 250, reps: 4,  trig: "e", tdelay: 50, rhold: 600},
    {name: "Custom keys",                type: "keys",  k1: "q", k2: "e", d1: 100, d2: 100, hold: 20, chold: 1000, cpause: 500, reps: 10, trig: "e", tdelay: 0,  rhold: 0},
    {name: "Timing Bar  (auto click on gold)", type: "bar", k1: "", k2: "", d1: 100, d2: 100, hold: 20, chold: 1000, cpause: 500, reps: 10, trig: "e", tdelay: 0, rhold: 0},
]
global DEFAULT_MODE := 5

; Timing bar position as a fraction of the screen (measured from a 16:9 screenshot)
global BAR_Y := 0.8533, BAR_X1 := 0.357, BAR_X2 := 0.643
modeNames := []
for p in Presets
    modeNames.Push(p.name)

; ============================ GUI ============================
g := Gui("+AlwaysOnTop", "Pyramid Helper")
g.SetFont("s10", "Segoe UI")
g.OnEvent("Close", (*) => ExitApp())

g.AddText("xm", "Mode")
ddlMode := g.AddDropDownList("xm w300", modeNames)
ddlMode.OnEvent("Change", ModeChanged)

; ---- key-mode controls ----
lblK1 := g.AddText("xm y+14 w60 Section", "Key 1")
edK1  := g.AddEdit("x70 yp-3 w60")
lblK2 := g.AddText("x150 yp+3 w60", "Key 2")
edK2  := g.AddEdit("x210 yp-3 w60")

lblD1 := g.AddText("xm y+14 w190", "Key 1 → Key 2  (ms)")
edD1  := g.AddEdit("x210 yp-3 w90 Number")
udD1  := g.AddUpDown("Range1-30000 0x80")

lblD2 := g.AddText("xm y+10 w190", "Key 2 → Key 1  (ms)")
edD2  := g.AddEdit("x210 yp-3 w90 Number")
udD2  := g.AddUpDown("Range1-30000 0x80")

chkLink := g.AddCheckbox("xm y+8", "Same timing both ways")

lblHold := g.AddText("xm y+12 w190", "Hold each key  (ms)")
edHold  := g.AddEdit("x210 yp-3 w90 Number")
udHold  := g.AddUpDown("Range0-30000 0x80")

txtRate := g.AddText("xm y+10 w300 cGray", "")
keyCtls := [lblK1, edK1, lblK2, edK2, lblD1, edD1, udD1, lblD2, edD2, udD2, chkLink, lblHold, edHold, udHold, txtRate]

; ---- timing-bar controls ----
lblBY    := g.AddText("xs ys w190", "Scan line Y  (px)")
edBY     := g.AddEdit("x210 yp-3 w90 Number")
lblBX    := g.AddText("xm y+10 w110", "Bar X  from / to")
edBX1    := g.AddEdit("x120 yp-3 w80 Number")
edBX2    := g.AddEdit("x210 yp w90 Number")
btnBAuto := g.AddButton("xm y+10 w145", "Auto (screen size)")
btnBShow := g.AddButton("x+10 yp w145", "Show scan line")
lblEarly := g.AddText("xm y+12 w190", "Click early by  (ms)")
edEarly  := g.AddEdit("x210 yp-3 w90 Number")
udEarly  := g.AddUpDown("Range0-500 0x80")
lblCool  := g.AddText("xm y+10 w190", "Wait after a hit  (ms)")
edCool   := g.AddEdit("x210 yp-3 w90 Number")
udCool   := g.AddUpDown("Range0-5000 0x80")
txtBar   := g.AddText("xm y+10 w300 cGray",
    "Hotkey arms it. Clicks when the white needle reaches the middle of the gold zone. Game must be windowed / borderless.")
barCtls := [lblBY, edBY, lblBX, edBX1, edBX2, btnBAuto, btnBShow, lblEarly, edEarly, udEarly, lblCool, edCool, udCool, txtBar]

; ---- click-mode controls (same spot as the key controls, only one set is visible).
;      Built last because it's the taller block, so the controls below never overlap it.
lblCH    := g.AddText("xs ys w190", "Hold left click  (ms)")
edCHold  := g.AddEdit("x210 yp-3 w90 Number")
udCH     := g.AddUpDown("Range1-3600000 0x80")
lblCP    := g.AddText("xm y+10 w190", "Pause after release  (ms)")
edCPause := g.AddEdit("x210 yp-3 w90 Number")
udCP     := g.AddUpDown("Range0-3600000 0x80")
lblReps  := g.AddText("xm y+10 w190", "Repeat  (times)")
edReps   := g.AddEdit("x210 yp-3 w90 Number")
udReps   := g.AddUpDown("Range1-100000 0x80")
lblRHold := g.AddText("xm y+10 w190", "Right click at end  (ms, 0=off)")
edRHold  := g.AddEdit("x210 yp-3 w90 Number")
udRHold  := g.AddUpDown("Range0-3600000 0x80")
lblTrig  := g.AddText("xm y+10 w190", "Start when I press")
edTrig   := g.AddEdit("x210 yp-3 w90")
lblTDel  := g.AddText("xm y+10 w190", "Delay after trigger  (ms)")
edTDel   := g.AddEdit("x210 yp-3 w90 Number")
udTDel   := g.AddUpDown("Range0-3600000 0x80")
txtClick := g.AddText("xm y+10 w300 cGray", "")
lblAuto  := g.AddText("xm y+4 w300 cGray",
    "Hotkey arms it. Each press of the trigger key in game does one run. Stays armed until you press the hotkey again.")
clickCtls := [lblCH, edCHold, udCH, lblCP, edCPause, udCP, lblReps, edReps, udReps, lblRHold, edRHold, udRHold, lblTrig, edTrig, lblTDel, edTDel, udTDel, txtClick, lblAuto]

; ---- common controls ----
chkFocus := g.AddCheckbox("xm y+10 Checked", "Pause when game window isn't focused")

g.AddText("xm y+14 w190", "Start / Stop hotkey")
hkCtl := g.AddHotkey("x210 yp-3 w90")

btnStart  := g.AddButton("xm y+16 w300 h34 Default", "Start")
txtStatus := g.AddText("xm y+10 w300 h40", "")

g.SetFont("s8")
g.AddText("xm y+4 w300 cGray",
    "Timing = press-to-press interval. Start with the hotkey while in the game, "
  . "or click Start and switch to the game within 3 seconds.")

; events
for ctl in [edK1, edK2, edD1, edD2, edHold, edCHold, edCPause, edReps, edTDel, edRHold]
    ctl.OnEvent("Change", FieldChanged)
chkLink.OnEvent("Click", FieldChanged)
hkCtl.OnEvent("Change", (*) => BindHotkey(hkCtl.Value))
btnStart.OnEvent("Click", StartButton)
btnBAuto.OnEvent("Click", BarAuto)
btnBShow.OnEvent("Click", ShowScanLine)

; ---- load saved settings ----
m := Integer(IniRead(IniFile, "General", "mode", DEFAULT_MODE))
ddlMode.Value  := (m >= 1 && m <= Presets.Length) ? m : 1
chkFocus.Value := Integer(IniRead(IniFile, "General", "focus", 1))
hkCtl.Value    := IniRead(IniFile, "General", "hotkey", "F6")
LoadMode(ddlMode.Value)
BindHotkey(hkCtl.Value)
SetStatus("Stopped", "cRed")

g.Show()
OnExit(Cleanup)
return

; ========================= UI logic ==========================
ModeType()    => Presets[ddlMode.Value].type
IsClickMode() => ModeType() = "click"

BarAuto(*) {
    edBY.Value  := Round(A_ScreenHeight * BAR_Y)
    edBX1.Value := Round(A_ScreenWidth  * BAR_X1)
    edBX2.Value := Round(A_ScreenWidth  * BAR_X2)
}

; Draws a red line for 3 s where the script reads the screen, so you can check it sits on the bar
ShowScanLine(*) {
    y := Num(edBY, 0), x1 := Num(edBX1, 0), x2 := Num(edBX2, 0)
    if (x2 <= x1)
        return
    ov := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")
    ov.BackColor := "Red"
    ov.Show("NA x" x1 " y" (y - 1) " w" (x2 - x1) " h3")
    SetTimer(() => ov.Destroy(), -3000)
}

ModeChanged(*) {
    if Running
        StopRun()
    LoadMode(ddlMode.Value)
}

LoadMode(i) {
    p := Presets[i]
    sec := "Mode" i
    edK1.Value     := IniRead(IniFile, sec, "k1",     p.k1)
    edK2.Value     := IniRead(IniFile, sec, "k2",     p.k2)
    edD1.Value     := IniRead(IniFile, sec, "d1",     p.d1)
    edD2.Value     := IniRead(IniFile, sec, "d2",     p.d2)
    edHold.Value   := IniRead(IniFile, sec, "hold",   p.hold)
    edCHold.Value  := IniRead(IniFile, sec, "chold",  p.chold)
    edCPause.Value := IniRead(IniFile, sec, "cpause", p.cpause)
    edReps.Value   := IniRead(IniFile, sec, "reps",   p.reps)
    edTrig.Value   := IniRead(IniFile, sec, "trig",   p.trig)
    edTDel.Value   := IniRead(IniFile, sec, "tdelay", p.tdelay)
    edRHold.Value  := IniRead(IniFile, sec, "rhold",  p.rhold)
    chkLink.Value  := Integer(IniRead(IniFile, sec, "link", p.d1 = p.d2))
    edBY.Value     := IniRead(IniFile, sec, "by",    Round(A_ScreenHeight * BAR_Y))
    edBX1.Value    := IniRead(IniFile, sec, "bx1",   Round(A_ScreenWidth  * BAR_X1))
    edBX2.Value    := IniRead(IniFile, sec, "bx2",   Round(A_ScreenWidth  * BAR_X2))
    edEarly.Value  := IniRead(IniFile, sec, "early", 10)
    edCool.Value   := IniRead(IniFile, sec, "cool",  150)
    for c in keyCtls
        c.Visible := p.type = "keys"
    for c in clickCtls
        c.Visible := p.type = "click"
    for c in barCtls
        c.Visible := p.type = "bar"
    FieldChanged()
}

FieldChanged(ctl := "", *) {
    if chkLink.Value {
        if (ctl = edD2)                ; keep both in sync
            edD1.Value := edD2.Value
        else if (edD2.Value != edD1.Value)
            edD2.Value := edD1.Value
    }
    d1 := Num(edD1, 1), d2 := Num(edD2, 1)
    cycle := d1 + d2
    txtRate.Text := "Cycle " cycle " ms  ≈  " Round(2000 / Max(cycle, 1), 1) " key presses / sec"

    reps  := Max(1, Num(edReps, 1))
    total := Num(edTDel, 0) + reps * Num(edCHold, 0) + (reps - 1) * Num(edCPause, 0) + Num(edRHold, 0)
    txtClick.Text := "Total run time ≈ " FormatTime_(total)
}

FormatTime_(ms) {
    s := ms / 1000
    return s < 60 ? Round(s, 1) " s" : Floor(s / 60) " min " Round(Mod(s, 60)) " s"
}

SaveSettings() {
    sec := "Mode" ddlMode.Value
    IniWrite(edK1.Value,     IniFile, sec, "k1")
    IniWrite(edK2.Value,     IniFile, sec, "k2")
    IniWrite(edD1.Value,     IniFile, sec, "d1")
    IniWrite(edD2.Value,     IniFile, sec, "d2")
    IniWrite(edHold.Value,   IniFile, sec, "hold")
    IniWrite(edCHold.Value,  IniFile, sec, "chold")
    IniWrite(edCPause.Value, IniFile, sec, "cpause")
    IniWrite(edReps.Value,   IniFile, sec, "reps")
    IniWrite(edTrig.Value,   IniFile, sec, "trig")
    IniWrite(edTDel.Value,   IniFile, sec, "tdelay")
    IniWrite(edRHold.Value,  IniFile, sec, "rhold")
    IniWrite(chkLink.Value,  IniFile, sec, "link")
    IniWrite(edBY.Value,     IniFile, sec, "by")
    IniWrite(edBX1.Value,    IniFile, sec, "bx1")
    IniWrite(edBX2.Value,    IniFile, sec, "bx2")
    IniWrite(edEarly.Value,  IniFile, sec, "early")
    IniWrite(edCool.Value,   IniFile, sec, "cool")
    IniWrite(ddlMode.Value,  IniFile, "General", "mode")
    IniWrite(chkFocus.Value, IniFile, "General", "focus")
    IniWrite(hkCtl.Value,    IniFile, "General", "hotkey")
}

BindHotkey(key) {
    global CurrentHotkey
    if (key = "" || key = CurrentHotkey)
        return
    try {
        Hotkey(key, ToggleHotkey, "On")
    } catch {
        return                          ; incomplete combo while typing, ignore
    }
    if (CurrentHotkey != "")
        try Hotkey(CurrentHotkey, "Off")
    CurrentHotkey := key
    btnStart.Text := Running ? "Stop  (" key ")" : "Start  (" key ")"
}

SetStatus(text, color := "cBlack") {
    txtStatus.SetFont(color)
    txtStatus.Text := text
}

; ========================= start/stop ========================
ToggleHotkey(*) {
    if Running
        StopRun()
    else
        StartRun(WinExist("A"))
}

StartButton(*) {
    global CountingDown
    if Running {
        StopRun()
        return
    }
    if CountingDown
        return
    CountingDown := true
    Loop 3 {
        SetStatus("Starting in " (4 - A_Index) " ...  click into the game!", "cBlue")
        Sleep 1000
    }
    CountingDown := false
    StartRun(WinExist("A"))
}

StartRun(win) {
    global Running, TargetWin, RunId
    if Running
        return
    if (win = g.Hwnd) {
        SetStatus("Focus the game window first, then start.", "cRed")
        return
    }
    t := ModeType()
    keysToCheck := t = "click" ? [Trim(edTrig.Value)]
                 : t = "keys"  ? [Trim(edK1.Value), Trim(edK2.Value)]
                 : []
    for k in keysToCheck {
        if (k != "" && !GetKeyVK(k) && !GetKeySC(k)) {
            SetStatus("Unknown key: '" k "'", "cRed")
            return
        }
    }
    SaveSettings()
    TargetWin := win
    RunId += 1
    Running := true
    btnStart.Text := "Stop  (" CurrentHotkey ")"
    SetStatus("Running: " ddlMode.Text, "cGreen")
    if !LoopActive
        SetTimer(RunLoop, -1)
}

StopRun(msg := "Stopped", color := "cRed") {
    global Running
    Running := false
    ReleaseAll()
    btnStart.Text := "Start  (" CurrentHotkey ")"
    SetStatus(msg, color)
}

Alive() => Running && RunId = CurId

; ========================= main loops ========================
RunLoop() {
    global LoopActive, CurId
    LoopActive := true
    CurId := RunId
    switch ModeType() {
        case "click": ClickLoop()
        case "bar":   BarLoop()
        default:      KeyLoop()
    }
    ReleaseAll()
    LoopActive := false
    if (Running && RunId != CurId)      ; restarted while the old loop was finishing
        SetTimer(RunLoop, -1)
}

; Returns 0 = stopped, 1 = ok, 2 = ok but we were paused (caller should resync)
FocusGate() {
    if !(chkFocus.Value && TargetWin && !WinActive(TargetWin))
        return 1
    ReleaseAll()
    SetStatus("Paused - game not focused", "cOlive")
    while (Alive() && !WinActive(TargetWin))
        Sleep 50
    if !Alive()
        return 0
    SetStatus("Running: " ddlMode.Text, "cGreen")
    return 2
}

KeyLoop() {
    global ActiveKeys
    idx  := 1
    next := NowMs()
    while Alive() {
        gate := FocusGate()
        if (gate = 0)
            break
        if (gate = 2) {
            next := NowMs()
            idx := 1
        }

        ; values are read live, so you can tweak timing while it runs
        key      := Trim(idx = 1 ? edK1.Value : edK2.Value)
        interval := Max(1, Num(idx = 1 ? edD1 : edD2, 50))
        hold     := Min(Num(edHold, 20), interval - 1)

        if (key != "") {
            ActiveKeys := [Trim(edK1.Value), Trim(edK2.Value)]
            Send "{Blind}{" key " down}"
            if (hold > 0)
                WaitUntil(next + hold)
            Send "{Blind}{" key " up}"
        }

        next += interval
        if (NowMs() > next + 100)       ; fell far behind (e.g. lag) -> resync
            next := NowMs()
        WaitUntil(next)
        idx := 3 - idx                  ; swap 1 <-> 2
    }
}

; Stays armed: after each run it waits for the trigger key again, until the hotkey disarms it.
ClickLoop() {
  runs := 0
  while Alive() {
    ; armed: wait until the player presses the trigger key (it still reaches the game)
    trig := Trim(edTrig.Value)
    if (trig != "") {
        while (Alive() && GetKeyState(trig, "P"))   ; key still held from last time -> wait for release
            Sleep 5
        SetStatus((runs ? "Run " runs " done.  " : "")
            . "Armed  -  press " StrUpper(trig) " in game to start", "cBlue")
        while (Alive() && !GetKeyState(trig, "P"))
            Sleep 5
        if !Alive()
            return
        ; optional wait between the trigger press and the first hold
        tdel := Num(edTDel, 0)
        if (tdel > 0) {
            SetStatus("Trigger pressed  -  starting in " tdel " ms", "cBlue")
            WaitUntil(NowMs() + tdel)
            if !Alive()
                return
        }
    }
    reps := Max(1, Num(edReps, 1))
    i := 1
    while (i <= reps && Alive()) {
        if (FocusGate() = 0)
            break
        SetStatus("Click " i " / " reps "  -  holding", "cGreen")
        r := HoldClick(Max(1, Num(edCHold, 1000)))
        if (r = 0)
            break
        if (r = -1)                     ; lost focus mid-hold -> redo this one
            continue
        if (i < reps) {
            SetStatus("Click " i " / " reps "  -  pause", "cGreen")
            WaitUntil(NowMs() + Num(edCPause, 500))
        }
        i++
    }
    ; optional: hold right click once after the last repeat
    rms := Num(edRHold, 0)
    if (Alive() && rms > 0) {
        loop {
            if (FocusGate() = 0)
                break
            SetStatus("Holding right click  (" rms " ms)", "cGreen")
            if (HoldClick(rms, "Right") != -1)   ; -1 = lost focus -> redo it
                break
        }
    }
    if !Alive()
        return
    runs++
    if (trig = "") {                    ; no trigger key -> just one run
        StopRun("Done: " reps " / " reps " clicks", "cBlue")
        return
    }
  }
}

; ---------------- Timing bar ----------------
; Reads one pixel row across the bar many times per second. On that row the bar
; background is dark, the gold zone is a wide bright strip with orange in it, and
; the needle is a narrow bright strip without orange. From the needle's speed we
; predict when it reaches the middle of the gold zone and click right then.
BarLoop() {
    x1 := Num(edBX1, 0), x2 := Num(edBX2, 0), y := Num(edBY, 0)
    w := x2 - x1 + 1
    if (w < 50) {
        StopRun("Bar X range is too small - press Auto", "cRed")
        return
    }
    hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    mdc := DllCall("CreateCompatibleDC", "Ptr", hdc, "Ptr")
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0), NumPut("Int", w, bi, 4), NumPut("Int", -1, bi, 8)
    NumPut("UShort", 1, bi, 12), NumPut("UShort", 32, bi, 14)
    pBits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", mdc, "Ptr", bi, "UInt", 0, "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", mdc, "Ptr", hbm, "Ptr")

    hits := 0, lastX := -1, lastT := 0, vel := 0, sawNeedle := false
    coolUntil := 0, lastUi := 0
    SetStatus("Armed  -  waiting for the timing bar", "cBlue")
    while Alive() {
        if (FocusGate() = 0)
            break
        if (NowMs() < coolUntil) {
            Sleep 1
            continue
        }
        DllCall("BitBlt", "Ptr", mdc, "Int", 0, "Int", 0, "Int", w, "Int", 1
            , "Ptr", hdc, "Int", x1, "Int", y, "UInt", 0x00CC0020)   ; SRCCOPY
        now := NowMs()
        r := AnalyzeBar(pBits, w)

        if (r.zl < 0) {                 ; no bar on screen right now
            lastX := -1, vel := 0, sawNeedle := false
            if (now - lastUi > 250) {
                SetStatus("Armed  -  waiting for the timing bar   (hits: " hits ")", "cBlue")
                lastUi := now
            }
            Sleep 5
            continue
        }

        center := (r.zl + r.zr) / 2
        fire := false
        if (r.nx >= 0) {
            if (r.nx != lastX) {
                if (lastX >= 0 && now > lastT)
                    vel := (r.nx - lastX) / (now - lastT)     ; px per ms, sign = direction
                lastX := r.nx, lastT := now
            }
            sawNeedle := true
            if (vel != 0 && (center - r.nx) * vel > 0) {     ; moving toward the gold zone
                tHit := (center - r.nx) / vel - Num(edEarly, 0)
                if (tHit <= 4) {                              ; due before the next look
                    if (tHit > 0)
                        WaitUntil(now + tHit)
                    fire := true
                }
            }
        } else if sawNeedle {
            fire := true                ; needle already inside the zone -> click now
        }

        if fire {
            if !Alive()
                break
            Click
            hits++
            coolUntil := NowMs() + Num(edCool, 150)
            lastX := -1, vel := 0, sawNeedle := false
            SetStatus("Running  -  hits: " hits, "cGreen")
            lastUi := NowMs()
            continue
        }
        if (now - lastUi > 250) {
            SetStatus("Running  -  gold " Round(x1 + r.zl) "-" Round(x1 + r.zr)
                . (r.nx >= 0 ? "   needle " Round(x1 + r.nx) : "") "   hits: " hits, "cGreen")
            lastUi := now
        }
        Sleep 1
    }
    DllCall("SelectObject", "Ptr", mdc, "Ptr", obm)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", mdc)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
}

; Finds the gold zone (zl..zr) and the needle (nx) on the captured row; -1 = not found
AnalyzeBar(p, w) {
    runs := []
    start := -1, warm := 0
    loop w {
        i := A_Index - 1
        v := NumGet(p, i * 4, "UInt")
        b := v & 0xFF, gr := (v >> 8) & 0xFF, r := (v >> 16) & 0xFF
        if (r > 140 || gr > 140 || b > 140) {          ; bright pixel
            if (start < 0)
                start := i, warm := 0
            if (r - b > 70)                            ; orange / gold
                warm++
        } else if (start >= 0) {
            runs.Push([start, i - 1, warm])
            start := -1
        }
    }
    if (start >= 0)
        runs.Push([start, w - 1, warm])

    zl := -1, zr := -1, best := 2, nx := -1
    maxNeedle := Max(10, w // 25)
    for run in runs {
        if (run[1] = 0 || run[2] = w - 1)               ; touches the scan ends -> bar frame
            continue
        if (run[3] > best)
            best := run[3], zl := run[1], zr := run[2]
        else if (run[3] <= 1 && run[2] - run[1] + 1 <= maxNeedle)
            nx := (run[1] + run[2]) / 2
    }
    return {zl: zl, zr: zr, nx: nx}
}

; Holds a mouse button ("Left" / "Right"). Returns 1 = done, 0 = stopped, -1 = game lost focus
HoldClick(ms, btn := "Left") {
    global MouseHeld
    Click btn " Down"
    MouseHeld := btn
    endT := NowMs() + ms
    result := 1
    while (NowMs() < endT) {
        if !Alive() {
            result := 0
            break
        }
        if (chkFocus.Value && TargetWin && !WinActive(TargetWin)) {
            result := -1
            break
        }
        if (endT - NowMs() > 25)
            Sleep 20
        else
            WaitUntil(endT)
    }
    if MouseHeld {
        Click MouseHeld " Up"
        MouseHeld := false
    }
    return result
}

; ========================= helpers ===========================
Num(ctl, default) {
    v := Trim(ctl.Value)
    return IsInteger(v) ? Integer(v) : default
}

NowMs() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    DllCall("QueryPerformanceCounter", "Int64*", &c := 0)
    return c * 1000 / freq
}

; Sleeps until the given timestamp: coarse Sleep first, then a short
; spin for the last few ms so the timing is accurate to ~1 ms.
; Returns early if the run gets stopped.
WaitUntil(t) {
    loop {
        if !Alive()
            return
        r := t - NowMs()
        if (r <= 0)
            break
        if (r > 3)
            Sleep Min(Floor(r - 2), 50)
        else
            DllCall("Sleep", "UInt", 0)
    }
}

ReleaseAll() {
    global MouseHeld
    if MouseHeld {
        Click MouseHeld " Up"
        MouseHeld := false
    }
    for k in ActiveKeys
        if (k != "" && GetKeyState(k))
            Send "{Blind}{" k " up}"
    for k in [Trim(edK1.Value), Trim(edK2.Value)]
        if (k != "" && GetKeyState(k))
            Send "{Blind}{" k " up}"
}

Cleanup(*) {
    global Running
    Running := false
    try ReleaseAll()
    try SaveSettings()
    DllCall("Winmm\timeEndPeriod", "UInt", 1)
}
