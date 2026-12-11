#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

; 直接模式：由 C# 通过 AutoHotkey 解释器调用，无需与 C# 进程通讯。
; 用法：AutoHotkey.exe RunMacroDirect.ahk <CATIA句柄> <宏库路径>

if (A_Args.Length < 2) {
    ExitApp 1
}

catiaHwnd := Integer(A_Args[1])
macroDir := A_Args[2]

; 目标 CATIA 进程：关闭弹窗只针对这个进程，不误伤其它 CATIA 实例
catiaPid := 0
try catiaPid := WinGetPID(catiaHwnd)

; 关闭可能弹出的“未知命令”等干扰窗口
windowTitles := ["超级输入消息", "Power input message", "未知命令：", "Unknown Command:", "Unknown command:", "不可用命令:", "Unavailable command:", "* Syntax Error", "* 语法错误"]
for unKnownWin in windowTitles {
    GroupAdd "Unknown", unKnownWin
}
shapeTitles := ["Pad Definition", "ThickSurface Definition"]
for shapeTitle in shapeTitles {
    GroupAdd "shapeWin", shapeTitle
}
GroupAdd "弹窗", "警告"
GroupAdd "弹窗", "Warning"

; 宏相关窗口组，用于启动前清理和运行后监控
GroupAdd "宏标题", "宏"
GroupAdd "宏标题", "Macros"
GroupAdd "宏库标题", "宏库"
GroupAdd "宏库标题", "Macro libraries"
GroupAdd "创建目录标题", "创建新的宏目录"
GroupAdd "创建目录标题", "Create a new macro directory"

; VBA 编辑器（IDE）：只用于“藏起来”，绝不可关闭 —— 它与 CATIA 主框架同进程
GroupAdd "VBA编辑器", "ahk_class wndclass_desked_gsk"

; !F11 冷启动时可能弹的「Launch VBA」提示框：只能点「否」，不能关
GroupAdd "VBA启动框", "Launch VBA"
GroupAdd "VBA启动框", "启动 VBA"

; 定时器只关闭“警告”类弹窗；加载宏库前再对同 PID 窗口做一轮完整清理
SetTimer 关闭弹框, 1500

; 主流程：带全局重试。若某次卡死或失败，关闭所有宏窗口后从头再来
maxAttempts := 3
success := false
lastError := ""
Loop maxAttempts {
    CloseExistingMacroWindows()
    隐藏VBA编辑器()
    result := RunMacroFlow(catiaHwnd, macroDir)
    if (result.success) {
        success := true
        break
    }
    lastError := result.error
    if (A_Index < maxAttempts) {
        Sleep 1000
    }
}

if (!success) {
    ExitApp 1
}

; 等待宏运行并生成 .dat，同时检测 CATIA 进程是否存活，最多等 60 秒
catiaPid := WinGetPID(catiaHwnd)
datFile := macroDir "\CATIA\" catiaPid ".dat"
prevTime := 0
if FileExist(datFile) {
    try prevTime := FileGetTime(datFile, "M")
}
startTime := A_TickCount
datUpdated := false
while (A_TickCount - startTime < 60000) {
    if (!ProcessExist(catiaPid)) {
        ExitApp 1
    }
    curTime := 0
    if FileExist(datFile) {
        try curTime := FileGetTime(datFile, "M")
    }
    if (curTime > prevTime) {
        datUpdated := true
        break
    }
    Sleep 500
}

Sleep 1000
ExitApp datUpdated ? 0 : 1

关闭弹框() {
    弹窗 := WinExist("ahk_group 弹窗")
    if 弹窗 = 0
        return
    try
        if ControlGetVisible(弹窗) = 1 {
            SendMessage(0x10, 0, 0, , 弹窗, , , , 60000)
        }
}

; 加载宏库前：把 VBA 编辑器窗口**藏起来**（它弹出来会挡在宏窗口前面）
; 🔴 只 WinHide，绝不 WinClose：VBA IDE 与 CATIA 主框架同进程，关闭它会连带整个 CATIA 退出
;   （实测：WM_CLOSE 后 IDE 先隐藏，约 1.2s 后同进程的 CATIA 主框架消失）。
; 🔴 不按 PID 区分：藏的是显示状态，别的实例的 IDE 被藏也无害，不必筛“是不是同一个进程”。
隐藏VBA编辑器() {
    for hwnd in WinGetList("ahk_group VBA编辑器")
        try WinHide hwnd
}

; ---------- 流程控制函数 ----------

RunMacroFlow(CATIA句柄, 宏库路径) {
    if (!EnsureCatiaWindow(CATIA句柄)) {
        return {success: false, error: "CATIA window not available"}
    }

    ; 冷 VBA 环境直接按 !F8 会崩退或卡死，所以每次尝试都先预热一遍（不判断是否已热）
    预热VBA编辑器()
    if (!WinExist(CATIA句柄)) {
        return {success: false, error: "CATIA window lost during VBA warm-up"}
    }
    ; 预热把前台切给了 IDE，!F8 必须发回 CATIA
    if (!EnsureCatiaWindow(CATIA句柄)) {
        return {success: false, error: "CATIA window not active after VBA warm-up"}
    }

    宏标题句柄 := OpenMacrosDialog(CATIA句柄, 3)
    if (!宏标题句柄) {
        return {success: false, error: "Failed to open macros dialog"}
    }

    ; 检查 MultiCATIA 库是否已加载
    listStrs := ""
    try {
        listStrs := ListViewGetContent("Col1", "SysListView321", 宏标题句柄)
    }
    if (InStr(listStrs, "MultiCATIA") = 0) {
        宏标题句柄 := LoadMacroLibrary(CATIA句柄, 宏标题句柄, 宏库路径)
        if (!宏标题句柄) {
            return {success: false, error: "Failed to load macro library"}
        }
        ; 重新读取列表，确认已加载
        try {
            listStrs := ListViewGetContent("Col1", "SysListView321", 宏标题句柄)
        }
        if (InStr(listStrs, "MultiCATIA") = 0) {
            return {success: false, error: "MultiCATIA not found after load"}
        }
    }

    ; 选择并运行脚本
    if (!RunMacroScript(宏标题句柄)) {
        return {success: false, error: "Failed to run macro script"}
    }

    return {success: true, error: ""}
}

EnsureCatiaWindow(hwnd) {
    if (!WinExist(hwnd)) {
        return false
    }
    try WinActivate hwnd
    ; WinWaitActive 超时会抛异常，必须兜住，否则脚本弹出错误框并卡住
    active := 0
    try active := WinWaitActive(hwnd, , 5)
    return active != 0
}

CloseExistingMacroWindows() {
    CloseWindowGroup("宏标题")
    CloseWindowGroup("宏库标题")
    CloseWindowGroup("创建目录标题")
    CloseWindowGroup("Unknown")
    CloseWindowGroup("shapeWin")
}

; 组条件再叠加目标 PID：多个 CATIA 实例同时运行时会话出各自的
; “宏/宏库/创建目录”窗口，只按标题匹配会先撞上别的实例，导致
; WinWait 白白等满 15 秒。ahk_pid 与 ahk_group 是 AND 关系。
宏窗口条件(组名) {
    global catiaPid
    if (catiaPid)
        return "ahk_group " 组名 " ahk_pid " catiaPid
    return "ahk_group " 组名
}

CloseWindowGroup(groupName) {
    loop 20 {
        hwnd := WinExist(宏窗口条件(groupName))
        if (!hwnd) {
            break
        }
        try WinClose(hwnd)
        Sleep 200
        if (WinExist(hwnd)) {
            try WinKill(hwnd)
        }
    }
}

OpenMacrosDialog(CATIA句柄, retries) {
    Loop retries {
        ; 先确保目标实例真正激活，否则 Alt+F8 会落到前台其它 CATIA
        if (!EnsureCatiaWindow(CATIA句柄)) {
            Sleep 1000
            continue
        }
        Send "!{F8}"
        hwnd := 0
        try hwnd := WinWait(宏窗口条件("宏标题"), , 15)
        if (hwnd) {
            ; 校验宏窗口是否属于目标 PID，避免误用其它实例的宏窗口
            winPid := 0
            try winPid := WinGetPID(hwnd)
            if (winPid = catiaPid) {
                return hwnd
            }
        }
        Sleep 1000
    }
    return 0
}

LoadMacroLibrary(CATIA句柄, 宏标题句柄, 宏库路径) {
    WinActivate(宏标题句柄)
    try WinWaitActive(宏标题句柄,, 15)

    ; 打开“宏库”对话框
    SendMessage(0xF5, 0, 0, "Button2", 宏标题句柄, , , , 60000)
    宏库标题句柄 := 0
    try 宏库标题句柄 := WinWait(宏窗口条件("宏库标题"), , 15)
    if (宏库标题句柄) {
        ; 同样校验 PID，避免误用其它实例的宏库窗口
        winPid := 0
        try winPid := WinGetPID(宏库标题句柄)
        if (winPid != catiaPid)
            宏库标题句柄 := 0
    }
    if (!宏库标题句柄) {
        return 0
    }
    WinActivate(宏库标题句柄)
    try WinWaitActive(宏库标题句柄,, 15)

    ControlChooseIndex(2, "ComboBox1", 宏库标题句柄)
    Sleep 500

    macroDirs := ""
    try {
        macroDirs := ControlGetItems("ListBox1", 宏库标题句柄)
    }
    loadMacro := true
    for macroDir in macroDirs {
        if (macroDir = 宏库路径) {
            loadMacro := false
            PostMessage(0x0185, 0, -1, "ListBox1", 宏库标题句柄)
            PostMessage(0x0185, 1, A_Index - 1, "ListBox1", 宏库标题句柄)
            Sleep 3000
            ControlChooseIndex A_Index, "ListBox1", 宏库标题句柄
            break
        }
    }

    if (loadMacro) {
        SendMessage 0xF5, 0, 0, "Button3", 宏库标题句柄, , , , 60000
        创建目录句柄 := 0
        try {
            创建目录句柄 := WinWait(宏窗口条件("创建目录标题"),, 15)
        }
        if (创建目录句柄) {
            WinActivate(创建目录句柄)
            try WinWaitActive(创建目录句柄,, 15)
            ControlSetText 宏库路径, "Edit1", 创建目录句柄
            Sleep 100
            WinClose 创建目录句柄
            try {
                SendMessage 0xF5, 0, 0, "Button1", 创建目录句柄
            }
        }
    }

    try WinClose 宏库标题句柄
    try SendMessage 0xF5, 0, 0, "Button1", 宏库标题句柄
    Sleep 100

    ; 确认列表已刷新；若为空，由外层重试
    ScriptCount := 0
    try {
        ScriptCount := ListViewGetContent("Count", "SysListView321", 宏标题句柄)
    }
    if (ScriptCount = 0) {
        return 0
    }

    return 宏标题句柄
}

RunMacroScript(宏标题句柄) {
    ; 选中 MultiCATIA.catvbs
    选择列表视图指定项("MultiCATIA.catvbs", "SysListView321", 宏标题句柄)
    ControlFocus "Button3", 宏标题句柄
    Sleep 100

    ; 点击运行（先 Post WM_KEYDOWN 回车，再 SendMessage BM_CLICK 备用）
    PostMessage(0x0100, 0xD, 0, "Button3", 宏标题句柄)
    try SendMessage(0xF5, 0, 0, "Button3", 宏标题句柄)

    ; 监控宏对话框是否在 10 秒内关闭；若未关闭，强制关闭并视为失败
    start := A_TickCount
    while (A_TickCount - start < 10000) {
        if (!WinExist(宏标题句柄)) {
            return true
        }
        Sleep 200
    }

    ; 超时未关闭，尝试强制关闭，外层会重试
    try WinKill(宏标题句柄)
    return false
}

选择列表视图指定项(goalStr, listView, WinID) {
    selItem := ""
    goalIndex := 0
    selIndex := 0
    count := 0
    try {
        count := ListViewGetContent("Count", listView, WinID)
    }
    num := 0
    while (selItem != goalStr) {
        try selItem := ListViewGetContent("Focused Col1", listView, WinID)
        col1Items := ""
        try col1Items := ListViewGetContent("Col1", listView, WinID)
        itemIndex := Map()
        Loop Parse, col1Items, "`n" {
            itemIndex[A_LoopField] := A_Index
            if (A_LoopField = selItem) {
                selIndex := A_Index
            }
            if (A_LoopField = goalStr) {
                goalIndex := A_Index
            }
        }
        step := goalIndex - selIndex
        WinActivate WinID
        ControlFocus listView, WinID
        if (step > 0) {
            loop step {
                Send "{Down}"
            }
        }
        if (step < 0) {
            loop -step {
                Send "{Up}"
            }
        }
        try selItem := ListViewGetContent("Focused Col1", listView, WinID)
        Sleep 100
        num := num + 1
        if (num > count) {
            break
        }
    }
}

; ---------- VBA 编辑器预热 ----------
; 目的：CATIA 的 VBA 环境从未初始化过时，直接 !F8 会崩退或卡住。
; 做法：先 !F11 把 IDE 拉起来，一出现就 WinHide 收走，用户全程看不到。
; 三条底线（踩过的坑，别改）：
;   · 只 WinHide，绝不 WinClose —— IDE 与 CATIA 同进程，关它会连带 CATIA 退出；
;   · !F11 只负责打开，不是开关，收起只能靠 WinHide；
;   · 不判断有没有已开的 IDE，每次尝试都当冷环境走一遍。
; 返回值：true = 见到并藏好；false = 超时没出现（无害，继续走 !F8）。
预热VBA编辑器() {
    Send "!{F11}"

    编辑器 := 0
    已点否 := 0
    轮 := 0
    起点 := A_TickCount
    while (A_TickCount - 起点 < 30000) {
        ; 轮询拿句柄：WinWait 的内部检测周期为 110~140ms，做不到“出现即藏”
        列表 := WinGetList("ahk_group VBA编辑器")
        if (列表.Length) {
            编辑器 := 列表[1]
            break
        }
        ; 「Launch VBA」框只能点「否」：点「是」会再弹选工程框，关掉则 IDE 根本不出现
        if (Mod(轮, 10) = 0) {
            启动框 := 取VBA启动框()
            if (启动框 and 启动框 != 已点否) {
                已点否 := 启动框 ; 同一个框只点一次，连点会变成双击让框重弹
                点VBA启动框否(启动框)
            }
        }
        轮 += 1
        Sleep 25
    }

    if (!编辑器)
        return false

    ; 出现即藏：先用轮询里已拿到的句柄直藏（零间隙），再兜底扫一遍同时刻冒出的其它 IDE
    try WinHide("ahk_id " 编辑器)
    隐藏VBA编辑器()
    return true
}

; 只取显示中的「Launch VBA」提示框
取VBA启动框() {
    return WinExist("ahk_group VBA启动框")
}

; 点「否」：直接按标准按钮位点 Button2，不做控件名兜底
点VBA启动框否(框) {
    try SendMessage 0xF5, 0, 0, "Button2", 框, , , , 3000
}
