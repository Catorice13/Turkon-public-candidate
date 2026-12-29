# 美食主题动作 Roguelike｜正式文档 v0.5

本目录是从 v0.4 设计契约迁移形成的统一正式文档结构，供 Astra 6.2 最终审查。

**2026-12-29 整合入口**：[现状、Claude 分工与复现种子](handoff/2026-12-29-现有内容整合交接.md) · [TODO 与验收](handoff/2026-12-28-整合TODO.md) · [设计者复核单](handoff/2026-12-29-设计复核单.md) · [事件与奖励](handoff/2026-12-28-事件房整合交接.md) · [双主题与暗门](../production/fog_ferry/INTEGRATION.md)。新近裁决见 [decisions](decisions/)，与历史试样分开阅读。

## 文档目录

- `AGENTS.md`：Agent 进入项目的根目录说明
- [09_WORLD_AND_IDENTITY.md](09_WORLD_AND_IDENTITY.md) 为角色、大厅与旅途相关任务的前置阅读，记录追画人、机器人、共同入画和朱印长卷。
- `00_GAME_DESIGN.md`：游戏定位、核心循环、房间、角色与输入基线
- `01_COMBAT_AND_BUILD.md`：战斗与构筑契约
- `02_SYSTEM_ARCHITECTURE.md`：运行时架构、事件和因果链语义
- `03_DATA_SCHEMA_AND_CONTRACTS.md`：数据分层、字段身份、内容校验
- `04_ART_AND_ASSET_PIPELINE.md`：美术方向、动画/VFX 与资产验收
- [敌人设计与实现约定](10_ENEMY_DESIGN_AND_IMPLEMENTATION.md) 记录敌人移动、轮廓、攻击预警、受击和审片的共用做法。
- `05_PROGRESSION_AND_SAVE.md`：食材、调味料、烹煮、成长、复活、存档
- `06_DEVELOPMENT_ROADMAP.md`：M0–M5 MVP 里程碑及后续阶段
- `07_AGENT_WORKFLOW.md`：模块负责人、Agent 协作和交付规范
- `08_OPEN_QUESTIONS_AND_TEST_PLAN.md`：未决问题、T001–T016 与决策记录
- `ASTRA_REVIEW_CONSTRAINTS.md`：不可擅自改写的设计边界
- `ASTRA_FINAL_REVIEW_PROMPT.md`：Astra 最终审查任务

## 版本与状态

- 源版本：v0.4 六份设计/审查文件
- 迁移版本：v0.5
- 当前状态：MVP 已签署通过，后续试点和验收进展见 [路线图](06_DEVELOPMENT_ROADMAP.md)。玩法契约尚未整体冻结。
- 引擎基线：Godot 4.7.2

## 迁移原则

已批准规则保留原意；未决问题继续开放；技术 Proposal 和原型调优参数不升级为设计决定。原始 v0.4 文件应作为历史归档保留，不再作为后续新增内容的权威入口。
