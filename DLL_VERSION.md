# CforCATIA DLL 版本标识 / Version Identification

DLL 二进制中没有 PE 版本资源（`FileVersion` 为空），无法直接通过资源管理器查看版本。
因此用文件哈希识别版本：相同哈希即相同构建。

The DLL has no PE version resource, so identify builds by hash.

| 文件 / File | 大小 / Size | SHA-256 |
| --- | --- | --- |
| `CforCATIA_64.dll` | 340,480 bytes | `93419C53631094D477F70D5B50C28A21CCF1223098CE3D38E40E15B79171A284` |
| `CforCATIA_32.dll` | 270,336 bytes | `728F69D7E83519D973B63DE7C159CC916EE3678A669C82D2E3E3C6179E504A09` |

本版本 / This build:

- 构建日期 / Built: 2026-12-11
- 源码 / Source: `CforCATIA.cpp` + `CforCATIA.h`
- 工具链 / Toolchain: MSVC 14.44 (Visual Studio 2022), `/O2 /MT /utf-8`

包含功能 / Included features:

- `CforCATIA_StartAutoInitWatch` / `CforCATIA_StopAutoInitWatch`：新 CATIA 实例监听与宏库初始化提示（2026-11-01）
- `RunMacroDirect.ahk` 的 VBA 编辑器预热（`!F11` 打开后立即 `WinHide`，处理 Launch VBA 提示）（2026-11-18）
- `RunMacro` 的 `.dat` 写入时间校验（`GetSystemTimeAsFileTime` + 1 秒容差）
- 主窗口标题兼容 `CATIA P3 V5` 等品牌版本：匹配规则为“以 `CATIA` 开头且包含 `V5`”（2026-12-11）

校验方法 / Verify:

```powershell
Get-FileHash .\CforCATIA_64.dll -Algorithm SHA256
Get-FileHash .\CforCATIA_32.dll -Algorithm SHA256
```

> 若要改为在 DLL 内写入正式的 `VS_VERSION_INFO` 版本资源，需要在工程里加入 `.rc` 版本资源并重新编译。
