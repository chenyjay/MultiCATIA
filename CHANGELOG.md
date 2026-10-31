# Changelog / 更新日志

## 2026-11-01

### Added / 新增

- New exported functions `CforCATIA_StartAutoInitWatch` / `CforCATIA_StopAutoInitWatch`: a background watchdog polls `CNEXT.exe` every second, waits for the new instance's responsive `CATIA V5` main window (up to 3 minutes), then asks whether to initialize the macro library before running the existing macro flow.
  新增导出函数 `CforCATIA_StartAutoInitWatch` / `CforCATIA_StopAutoInitWatch`：后台每秒枚举 `CNEXT.exe`，等待新实例的 `CATIA V5` 主窗口就绪（最长 3 分钟），再询问是否初始化宏库并复用原有宏流程。
- Prompt memory persisted in `<Documents>\MultiCATIA\config.ini` (`[AutoInit] Mode=0/1`), with a 3-second topmost `MessageBoxTimeoutW` prompt.
  弹窗记忆持久化到 `<文档>\MultiCATIA\config.ini`（`[AutoInit] Mode=0/1`），提示框 3 秒超时并强制置顶。
- First-instance fast path: if the new CATIA is the active ROT COM object, it is detected by temporarily appending the PID to `Caption`, so no macro/`.dat` deserialization is needed.
  首个实例快速路径：若新 CATIA 正是 ROT 中的活动 COM 对象，通过临时在 `Caption` 追加 PID 识别，无需加载宏或反序列化 `.dat`。
- Cross-process watch mutex: only the first host listens, avoiding duplicated watchdog threads when several hosts are running.
  跨进程监听互斥：仅第一个宿主监听，避免多宿主时出现重复心跳线程。
- Per-PID tokens, so several `<PID>.dat` files stay valid at the same time.
  按 PID 保存 token，使多个 `<PID>.dat` 可同时有效。

### Fixed / 修复

- `RunMacro` compared `steady_clock` with `FILETIME`, so the write-time filter always passed and a stale `.dat` could be mistaken for the current run. Now uses `GetSystemTimeAsFileTime` with a 1-second tolerance.
  `RunMacro` 曾把 `steady_clock` 与 `FILETIME` 比较，时间过滤恒为真，旧的 `.dat` 会被误判为本次产物；改为 `GetSystemTimeAsFileTime` 并保留 1 秒容差。
- AutoHotkey: `#SingleInstance Force`, `try` around `WinActivate` / `WinWaitActive`, and macro/macro-library windows are now matched together with `ahk_pid` so batch launch no longer picks another instance's dialog.
  AHK：改用 `#SingleInstance Force`，`WinActivate` / `WinWaitActive` 加 `try`，宏窗口与宏库窗口同时按 `ahk_pid` 过滤，批量启动不再误抓其它实例的对话框。

### Changed / 变更

- All sample hosts (C#, VB.NET, Python, AutoHotkey, VB6) now call `CforCATIA_StartAutoInitWatch` after a successful init; `CforCATIA_Shutdown` stops the watch automatically.
  全部示例宿主（C#、VB.NET、Python、AutoHotkey、VB6）在初始化成功后调用 `CforCATIA_StartAutoInitWatch`；`CforCATIA_Shutdown` 会自动停止监听。
- C# and VB.NET samples retargeted to .NET Framework 4.8.1.
  C# 与 VB.NET 示例升级到 .NET Framework 4.8.1。
