# 数据结构与内容契约

> Version: v0.5
> Status: v0.5｜正式迁移稿，提交 Astra 最终审查
> Scope: Definition/Runtime State/Effect Instance、ID、引用、字段语义、内容校验和持久化结构边界
> Authority: 设计者拥有最终设计决策权。未决事项以 `08_OPEN_QUESTIONS_AND_TEST_PLAN.md` 为准；本文件不得把 Proposal 或 Prototype Tuning 改写成已批准规则。

## 统一 ID 原则

- 运行时实例、事件事实、效果实例、攻击动作、Strike、Hit、伤害结算和稳定提交必须拥有各自身份。
- ID 在其生命周期内稳定且唯一；不得以数组下标、显示名称或当前持有槽位代替身份。
- Definition ID 标识内容类型；Instance ID 标识局内具体对象。
- 引用必须指向存在且类型正确的定义或实例；缺失引用应在内容加载/校验阶段报告，不应静默降级。
- ID 前缀、GUID/字符串形式、资源文件命名和目录约定属于待 Astra 提出技术方案的内容，不在本迁移中伪造已批准规范。

## 事件字段职责索引

`02_SYSTEM_ARCHITECTURE.md` 定义事件字段的运行语义；本文件负责字段类型、可空性、序列化与校验约定。字段语义不得仅凭名称推断，尤其不得混用 `DirectSource`、`OriginalSource`、`SourceWeaponInstanceID`、`AttackSourceKey`、`ParentEventID`、`ParentEffectID` 和 `CreatedByEffectID`。

## 1. 核心分层

必须区分三类对象：

### 1.1 Definition（静态定义）
描述内容是什么，不随某次运行改变。
例如 WeaponDefinition、SeasoningDefinition、FoodDefinition、AttackRecipe、SkillDefinition、ReviveSourceDefinition。

### 1.2 Runtime State（运行时状态）
描述当前局内对象处于什么状态。
例如 WeaponInstance 的持有者、调味料配置、冷却、连招状态；FoodInstance 的触发状态；敌人 HP、状态效果；当前房间快照。

### 1.3 Effect Instance（效果实例）
描述已经开始执行的某一次效果。效果开始后必须拥有独立身份和生命周期，不得依赖之后变化的当前选择状态。
例如已发射的投射物、持续伤害、爆炸、限时强化、区域效果。

Definition 是只读权威内容；Runtime State 持有可变状态；Effect Instance 持有已经开始的效果上下文。

## 2. 武器身份与快照

必须区分：
- `WeaponDefinitionID`：武器类型身份。
- `WeaponInstanceID`：具体武器实例身份。
- `OwnerID`：当前持有者。
- `AttackSourceKey`：攻击来源类别/键，用于事件筛选和来源冷却。
- `AttackActionID`：一次完整攻击动作执行的身份。
- `StrikeID`：动作内具体打击身份。

同一种武器可以有多个实例；实例的调味料、Flavor Profile、冷却、连招状态完全独立。

## 13. 内容数据校验

建议逐步建立自动校验：
- ID 唯一且稳定；
- 引用的 Definition 存在；
- 武器槽位和调味料排列合法；
- AttackRecipe 必须完整定义连招动作与时间线；
- Attack Action / Strike / Hit 语义不可混用；
- 来源冷却键有效；
- 味觉条件引用有效维度；
- 效果因果来源字段满足该效果需求；
- 复活来源优先级唯一；
- 烹煮配方材料、结果和次数规则完整；
- 不允许同一事件同一规则重复注册或重复激活。

数据定义、运行时状态和效果实例应分别校验，避免用一个大字典混装所有生命周期。

## 14. v0.4 已批准的交互与边界约定（历史决策记录）

### 14.1 攻击型技能的两个事实

`WeaponSkillActivated` 表示技能成功施放；`AttackActionCommitted` 表示技能所启动的攻击动作越过 AttackRecipe 提交点。前者成立不要求后者同时成立。攻击动作在提交前被取消时，保留技能施放事实，不增加 Attack Action 次数；已经发生的 Hit/Damage 不会因之后取消而撤销。

### 14.2 同帧致死归属

建议以权威伤害结算顺序而非物理回调到达顺序选择 `LethalDamageResolutionID`。同一逻辑时点先被确定性排序并实际将 HP 从正值变为零的伤害结算取得致死身份。任何稳定排序字段/队列结构属于技术选择；精确玩法倾向（如玩家优先）需要设计者批准。

### 14.3 木桩正式归属

按 [Q011](08_OPEN_QUESTIONS_AND_TEST_PLAN.md)，木桩的 `DeathOccurred` 为真，不授予正式 `KillCreditGranted`，不计正式奖励与统计；允许测试用来源追踪和非正式死亡效果。其他资源隔离见 Q004。

### 14.4 恢复提交序列

每次稳定节点提交应产生可比较的提交身份/版本。恢复时选择最近且适用于当前流程阶段的已提交状态；活动房间入口快照只负责回滚该房间的未提交变化，不得覆盖较新的已提交状态。

### 14.5 交互资格与拾取时点

- 食材与武器拾取均通过交互执行。玩家进入交互范围后显示 `F` 提示；只有按下 `F` 时才产生拾取尝试并检查唯一持有、可拾取状态和其他资格。
- 接近物品、显示提示或按键提示不构成拾取事实。
- 食材拾取资格与本层烹煮次数无关。即使烹煮次数为 0，只要玩家当前未持有该唯一食材，仍可拾取地面上的实例。
- 复制产生的同名食材在按下 `F` 时因唯一持有规则拒绝拾取；若原持有实例后来被烹煮消耗，之后再次按 `F` 可正常拾取该地面实例，不要求本层仍有烹煮机会。
- 主题首领宝箱天赋改为[站圈投票](decisions/2026-12-29-首领、天赋与补给.md)。按宝箱保存三个候选，区分每席锁定项和队伍最终获得的天赋；交互键可重绑。最终首领没有待投票的宝箱记录。
