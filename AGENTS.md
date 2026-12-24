# Turkon 工作入口

先读 `docs/AGENTS.md`、`docs/07_AGENT_WORKFLOW.md`、对应主题的设计文档及 `docs/08_OPEN_QUESTIONS_AND_TEST_PLAN.md`。设计者负责最终验收。生产环境交付不代表里程碑开工。

涉及背景、角色、机器人、大厅、折画、选人、控制交接、结算或图鉴时，先读 [追画人与画卷世界](docs/09_WORLD_AND_IDENTITY.md)，再读对应主题。局外操控出餐机器人，局内直接操控追画人，二者共同入画。旧试模和讨论稿不能替代正式框架。

内容制作从项目 Skill `food-game-art-direction` 和 `production/art_bible/` 开始。`3d-art-direction` 用于分析偏差与制定检查方法，`blender-image-to-3d` 用于有参考图的 Blender 建模和往返验证。上游通用参数服从项目镜头与设计文档。

源文件、授权和预览归 `production/`。运行时只接收通过审核、导入已验证的自包含导出。独立的工具链样件只用于验证。不要改动正式场景、主入口或玩法来运行样件。
