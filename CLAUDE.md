# Turkon 虚拟机协作

先读 [AGENTS.md](AGENTS.md) 和[首次整合交接](docs/handoff/2026-12-27-给Claude-首次整合事项.md)。

**设计者指定：性能工作只在设计者的 RTX 5080 Laptop 宿主机完成。Claude 不得在虚拟机启动压力测试或性能回归，无画面也不例外。** 不运行 `Pressure.cmd`、`performance.ps1`、`perf_run.gd`、`pressure.gd`（包括 `check cold`）、`item_warm.gd`、`trigger_bench.gd`、批量走测、并行全套测试或渲染验图。不要复制或创建宿主机许可。

在虚拟机上只做静态审查、单脚本解析和必要的轻量单测。交接时附提交号、影响场景和复现步骤，标注「性能未测，交宿主机」。不要为了虚拟机帧率调整游戏画质或战斗规则。
