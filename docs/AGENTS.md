# AGENTS.md — 项目 Agent 入口

本仓库是美食主题 2.5D 俯视角动作 Roguelike，当前基线为 Godot 4.7.2，当前制作阶段见 `06_DEVELOPMENT_ROADMAP.md` 的设计者签署记录。

## 开始任何任务前

**当前阶段：INT-02 正式整合已获设计者授权。** 先看[整合总交接](handoff/2026-12-28-整合总交接.md)与[分项 TODO](handoff/2026-12-28-整合TODO.md)。宿主机负责主集成；改高冲突文件前先对齐负责人和基线。

**性能测试只在设计者的 RTX 5080 Laptop 宿主机执行。** Claude 所在虚拟机不得启动图形或无画面压测、性能回归、批量走测及并行全套测试。只做静态审查、单脚本解析或必要的轻量单测，性能验证交宿主机。2026-12-29 起，设计者允许虚拟机用 CPU 渲染少量截图验画面。见[给 Claude 的交接](handoff/2026-12-27-给Claude-首次整合事项.md)。

1. 阅读本文件。
2. 阅读 `07_AGENT_WORKFLOW.md`。
3. 涉及背景、角色、机器人、大厅、画卷、选人、交接、结算与图鉴时，先读 [09_WORLD_AND_IDENTITY.md](09_WORLD_AND_IDENTITY.md)。阅读与任务相关的正式文档；涉及核心玩法时同时检查 `ASTRA_REVIEW_CONSTRAINTS.md`。
4. 检查 `08_OPEN_QUESTIONS_AND_TEST_PLAN.md`，确认任务是否依赖未决问题或待验证假设。
5. 阅读路线图，确认任务所属里程碑、前置条件和验收标准。

## 文档权威顺序

- 世界背景、跨局身份、追画人与共同入画的演出方向见 `09_WORLD_AND_IDENTITY.md`。具体行为和数据归属依下列分工。
- 玩家可感知玩法：`00_GAME_DESIGN.md`。
- 战斗和构筑行为：`01_COMBAT_AND_BUILD.md`。
- 系统运行语义与依赖：`02_SYSTEM_ARCHITECTURE.md`。
- 数据字段、ID、资源引用和校验：`03_DATA_SCHEMA_AND_CONTRACTS.md`。
- 美术与资产生产：`04_ART_AND_ASSET_PIPELINE.md`。
- 制作或修改动作声、场景声、战斗反馈和音乐时，先读[音效与动态配乐 §8](04_ART_AND_ASSET_PIPELINE.md#8-音效与动态配乐)，交接时附实机听样。
- 制作敌人、关联食材射弹和战斗提示时，先读[敌人设计与实现约定](10_ENEMY_DESIGN_AND_IMPLEMENTATION.md)。所有主题的新敌人、替换模型必验：玩家当前一击可达时白色外轮廓，敌人蓄力和本体危险时红色外轮廓，红优先；提交实机切换和退红证据。
- 成长、烹煮、死亡结算和存档行为：`05_PROGRESSION_AND_SAVE.md`。
- 开发顺序和验收：`06_DEVELOPMENT_ROADMAP.md`。
- Agent 分工和交付规则：`07_AGENT_WORKFLOW.md`。
- 未决事项与测试状态：`08_OPEN_QUESTIONS_AND_TEST_PLAN.md`。

如文档之间出现冲突，不得自行挑选一个并继续实现。先记录冲突位置、影响和最小解决方案，交由主集成 Agent；若涉及玩家体验则提交设计者决定。

## 不可擅自改变的原则

- 不得将 Proposal、Open Question 或 Prototype Tuning 改写为已批准规则。
- 不得把动画、UI、粒子或场景节点当作玩法权威状态。
- 不得混用 Definition、Runtime State、Effect Instance。
- 不得混用 Attack Input、Combo Step、Attack Action、Strike、Hit、Damage。
- 不得以全局冷却替代因果递归保护。
- 不得将事件来源、原始来源、来源武器、攻击来源键合并为一个模糊布尔值。
- 不得同时修改未分配给自己的高冲突核心模块。
- 不得报告未实际执行的测试为通过。

## 任务交付最低要求

说明修改文件、实现行为、测试命令和真实结果、手动验收步骤、已知问题、临时假设、契约影响及下一步依赖。详细格式见 `07_AGENT_WORKFLOW.md`。

## 当前项目状态

- 文档版本：v0.5，正在提交 Astra 最终审查。
- 引擎：Godot 4.7.2。
- 开发阶段：MVP 已于 2026 年 12 月 10 日由设计者签署通过。大厅 A/B、GPT 龙女人形及[银龙浮游体](../production/characters/hover_pilot/FROZEN_DRIFT.md)试点已冻结。大厅 B 为正式目录占位，后续阶段以[路线图](06_DEVELOPMENT_ROADMAP.md)的设计者决定为准。
- Astra 的审查建议不会自动成为设计决定；由设计者裁决后再更新文档。
