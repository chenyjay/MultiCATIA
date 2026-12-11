# CforCATIA_64.dll VB.NET 测试程序 / VB.NET Test Program

## 仓库说明 / Repository Notice

本项目仅包含 VB.NET 测试代码，不包含 CforCATIA.dll 的 C/C++ 源码。

This repository only contains the VB.NET test code. The C/C++ source of CforCATIA.dll is not included.

## 中文说明

### 核心特点

理论上，即使 CATIA 的 COM 接口未注册，该方法仍能连接上 CATIA。

### 使用步骤

1. 确保 `CforCATIA_64.dll` 与本 exe 在同一目录。
2. 启动 CATIA，并打开一个文档。
3. 双击运行 `VB.NetTest.exe`。
4. 按提示输入：
   - `1` → 输出 CATIA 安装路径
   - `2` → 输出当前文档全路径
   - `q` → 退出

### 检测新 CATIA 实例并初始化宏库

初始化成功后调用一次 `CforCATIA_StartAutoInitWatch()`，DLL 会在后台每 1 秒检测新启动的 `CNEXT.exe`：

1. 新进程的主窗口（标题以 `CATIA` 开头且包含 `V5`，兼容 `CATIA P3 V5` 等）出现后开始计时，最多等待 3 分钟。
2. 用 `SendMessageTimeout(WM_NULL, 5 秒)` 判断该窗口是否就绪。
3. 就绪后弹出 3 秒的置顶提示，询问是否初始化宏库：
   - **是**：立即加载宏库并生成 `<PID>.dat`，之后获取该实例时自动复用；
   - **是（始终）**：记住选择，后续新实例不再询问；
   - **否 / 超时**：跳过本次，“否”同时把记忆重置为“每次询问”。
4. 若新实例本身就是当前活动的 COM 对象（通常是最先启动的那个 CATIA），直接静默跳过，不加载宏。
5. 多个宿主程序同时运行时，只有第一个宿主执行检测。

```vb
<DllImport("CforCATIA_64.dll", CallingConvention:=CallingConvention.Cdecl)>
Private Shared Function CforCATIA_StartAutoInitWatch() As Integer
End Function

<DllImport("CforCATIA_64.dll", CallingConvention:=CallingConvention.Cdecl)>
Private Shared Sub CforCATIA_StopAutoInitWatch()
End Sub

' 初始化成功后启动检测；返回 0 表示成功（-1 为创建线程失败）
Dim rc As Integer = CforCATIA_StartAutoInitWatch()
```

- 选择记忆保存在 `<文档>\MultiCATIA\config.ini` 的 `[AutoInit] Mode`（`0`=每次询问并默认跳过，`1`=始终初始化）。
- 运行日志写入 `<文档>\MultiCATIA\autoinit.log`，便于排查问题。
- `CforCATIA_Shutdown()` 会自动停止检测，也可随时调用 `CforCATIA_StopAutoInitWatch()`。
- 需要 `RunMacroDirect.ahk`、`MultiCATIA.catvba`、`MultiCATIA.catvbs` 与本程序在同一目录。

### 免费使用

- 本 DLL 已免费开放无限期使用，无需授权码、注册或试用限制。
- 直接调用 `CforCATIA_Init()` 即可完成初始化。

## English Instructions

### Key Feature

Theoretically, this method can connect to CATIA even when its COM interface is not registered.

### Usage Steps

1. Make sure `CforCATIA_64.dll` is in the same folder as this exe.
2. Start CATIA and open a document.
3. Double-click `VB.NetTest.exe` to run.
4. Enter the following when prompted:
   - `1` → Output the CATIA installation path
   - `2` → Output the full path of the current document
   - `q` → Quit

### Auto-Init for New CATIA Instances

Call `CforCATIA_StartAutoInitWatch()` once after a successful init. The DLL then polls for newly started `CNEXT.exe` processes every second:

1. Timing starts when the new process's main window (title starts with `CATIA` and contains `V5`, e.g. `CATIA P3 V5`) appears; it waits up to 3 minutes.
2. The window is considered ready when `SendMessageTimeout(WM_NULL, 5 s)` succeeds.
3. A 3-second topmost prompt then asks whether to initialize the macro library:
   - **Yes**: load the macro library immediately and create `<PID>.dat`, reused later for that instance;
   - **Yes (always)**: remember the choice and stop asking for later instances;
   - **No / timeout**: skip this instance; choosing "No" also resets the memory to "ask every time".
4. If the new instance already is the active COM object (usually the first CATIA launched), it is skipped silently without loading macros.
5. When several hosts run at the same time, only the first host performs the detection.

```vb
<DllImport("CforCATIA_64.dll", CallingConvention:=CallingConvention.Cdecl)>
Private Shared Function CforCATIA_StartAutoInitWatch() As Integer
End Function

<DllImport("CforCATIA_64.dll", CallingConvention:=CallingConvention.Cdecl)>
Private Shared Sub CforCATIA_StopAutoInitWatch()
End Sub

' Call after init; 0 = success (-1 = failed to create the thread)
Dim rc As Integer = CforCATIA_StartAutoInitWatch()
```

- The choice is stored in `<Documents>\MultiCATIA\config.ini` under `[AutoInit] Mode` (`0` = ask each time and skip by default, `1` = always initialize).
- The watch writes its log to `<Documents>\MultiCATIA\autoinit.log` for troubleshooting.
- `CforCATIA_Shutdown()` stops the watch automatically; `CforCATIA_StopAutoInitWatch()` can be called at any time.
- `RunMacroDirect.ahk`, `MultiCATIA.catvba` and `MultiCATIA.catvbs` must be in the same folder as the program.

### Free to Use

- The DLL is now free for unlimited use without license keys, registration, or trial limits.
- Simply call `CforCATIA_Init()` to initialize it.
