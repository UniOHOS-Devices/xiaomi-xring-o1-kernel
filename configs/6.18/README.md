# 6.18 原厂内核配置与白名单基线（`main` / `sdk/os4.0.5.0`）

本目录在 `main` 分支中仅保留设备原厂 `OS4` 系列底包提取的纯净配置与符号白名单基线；跨系统通用加速片段与 HarmonyOS NEXT 专属适配片段分别按三级级联分支维护：

- `dijun-os4.config`：`OS4.0.0.19`（6.18.21）`/proc/config.gz` 原始配置；
- `dijun-os4.0.4.0.config`：`OS4.0.4.0`（6.18.21）`/proc/config.gz` 原始配置；
- `dijun-os4.0.5.0.config`：**现役 `OS4.0.5.0` 基准配置**（`boot.img` `extract-ikconfig` 原样导出，严守 `CONFIG_HZ=250`）；
- `ksym-whitelist-os4.0.{0.19,4.0,5.0}.txt`（`ksym-whitelist.txt` 软链指向 `os4.0.5.0`，共 `4,951` 条）：用于 `CONFIG_TRIM_UNUSED_KSYMS=y` 下保证全机 332 个原厂驱动所需内核导出符号零遗漏；
- 派生分支增量配置：
  - `main` 分支：`configs/6.18/fragments/os4-ultra-v331.config` + `ksym-whitelist-os4-ultra.txt`；
  - `main` 分支：`configs/6.18/fragments/hmos-opt4-v331.config` + `ksym-whitelist-hmos-opt4.txt`。
