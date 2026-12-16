# 关卡与敌人配置指南

[返回项目结构](structure.md) · [英雄配置指南](HERO_CONFIG.md) · [第一关示例](stages/castle_gate.tres)

敌人、波次和关卡都是 Godot Resource，在检查器中编辑即可。本文使用脚本字段名，时间单位为秒，距离为游戏逻辑像素。

训练场与使用同一城堡背景的关卡共用 [庭院着色器](assets/maps/courtyard.gdshader)。塔楼、城墙和地面随场景移动，远山和城堡缓慢移动。遮罩对应原图的像素布局；换用其他背景贴图时不套用此遮罩。

## 1. 它们如何组合

```text
StageData（关卡）
├── backdrop、length、spawn_x、max_attackers
└── waves: WaveData[]（按 trigger_x 从小到大）
    ├── trigger_x、banner
    └── spawns: SpawnData[]
        ├── enemy: EnemyData
        │       └── attacks: EnemyAttack[]
        ├── side：LEFT / RIGHT
        └── delay
```

玩法流程：英雄向右走到某一波的 `trigger_x`，镜头锁定，敌人从屏幕两侧入场；全部击败后镜头解锁，屏幕出现闪烁的 `GO ▶`，继续前进。**最后一波被清除即通关。** 英雄死亡则显示战败界面，可以重新挑战或返回大厅。

非霸体敌人受击时顺击退方向后仰，血条短暂显示本次损失。敌人被击败时立即退出战斗判定，在当前高度按自身配色消散，0.7 秒后移除节点；消散不会延迟清波。

## 2. 新增一种敌人

在 [enemies/](enemies/) 下新建 `EnemyData` 资源，或复制 [grunt.tres](enemies/grunt.tres) 再修改。

| 字段 | 说明 |
| --- | --- |
| `id`、`title` | 必填，`title` 会显示在首领血条上方 |
| `max_hp`、`speed` | 生命值和移动速度（每秒像素），必须大于 0 |
| `body_scale` | 整体缩放，同时影响外观、血条和受击框，默认 1.0 |
| `color`、`accent` | 衣服主色和装饰色 |
| `hurtbox_size` | 受击框宽高，实际尺寸再乘以 `body_scale` |
| `armor` | 霸体：出招期间受到普通攻击不会被打断也不会被击退，**完美防反仍然有效** |
| `launch_immune` | 免疫击飞但仍受伤害，赤岩督军已开启。普通敌人浮空时停止出招，落地后倒地 0.38 秒、起身 0.24 秒，这两个阶段不接受新命中 |
| `stun_time` | 被击中后的硬直秒数 |
| `cooldown` | 两次出招之间的最短间隔 |
| `spawn_time` | 入场后的无敌淡入时间，期间不会被攻击 |
| `show_name` | 在血条上显示名称，并使用更宽的橙色血条，通常用于首领 |
| `attacks` | 招式列表，**不能为空** |

### 配置招式 `EnemyAttack`

| 字段 | 说明 |
| --- | --- |
| `windup` | 抬手预警时间。玩家用这段时间防反、闪避或跳跃，建议不低于 0.45 |
| `recover` | 收招时间，是玩家的输出窗口 |
| `damage`、`push` | 伤害和击退距离 |
| `reach` | 判定距离，从敌人中心向前计算 |
| `attack_box` | 可选的 [AttackBox](attack_box.gd)，覆盖默认矩形。中心相对脚底，X 正值向前；追击距离仍由 `reach` 决定 |
| `unblockable` | 无法防御和防反，只能闪避或跳过。预警标记变成红色「!!」 |
| `weight` | 多个招式之间的随机权重 |

出招判定发生在抬手结束的一瞬间，默认是敌人前方高度等于受击框的矩形。英雄跳到判定范围上方就能躲过。

敌人怎么选择行动：

1. 随机选好下一招，追到该招 `reach` 的 80% 以内。
2. 同时出招的敌人数达到 `StageData.max_attackers` 时，其他敌人会等待而不是围殴。
3. 被完美防反会陷入硬直（时长由英雄的 `parry_stun` 决定），即使有霸体也一样。

当前敌人使用程序绘制的占位外观：用 `color`、`accent` 和 `body_scale` 区分类型。

## 3. 编辑关卡

在 [stages/](stages/) 下新建 `StageData` 或复制 [castle_gate.tres](stages/castle_gate.tres)。

| 字段 | 说明 |
| --- | --- |
| `id`、`title` | 必填，`title` 显示在屏幕上方 |
| `backdrop` | 640 像素宽的背景图。每 640 像素重复一次，相邻两张左右镜像以保证衔接 |
| `length` | 关卡总长度，不小于 960 |
| `spawn_x` | 英雄出生位置，在 44 到 `length` 之间 |
| `max_attackers` | 同一时间最多几个敌人处于出招状态，1 到 6，默认 2 |
| `waves` | 波次列表，**`trigger_x` 必须严格递增，且不超过 `length - 320`** |

每个 `WaveData`：

- `trigger_x`：英雄走到这个世界坐标时开战。
- `banner`：开战时在屏幕上方淡出的文字，留空则不显示。
- `spawns`：出场列表，不能为空。

每个 `SpawnData`：

- `enemy`：敌人资源。
- `side`：`LEFT` 或 `RIGHT`，从锁定屏幕的对应边缘入场。
- `delay`：波次开始后延迟多少秒出现，用来错开登场。

战斗区锁定时，英雄和敌人都被限制在当前屏幕范围内。镜头只会向前推进，不会往回走。

### 示例：增加一波夹击

1. 在 `waves` 中，比前一波的 `trigger_x` 更大的位置新增一个 `WaveData`，例如 `trigger_x = 1250`。
2. 设置 `banner = "夹击"`。
3. 加入三个 `SpawnData`：铁卫兵 `RIGHT`，铁卫兵 `LEFT`、`delay = 1.0`，重甲斧手 `RIGHT`、`delay = 2.5`。
4. 确认所有波次递增，并且 `length - 320` 不小于最大的 `trigger_x`。

## 4. 让游戏使用你的关卡

闯关入口是 [stage.tscn](stage.tscn)，它的 `stage` 属性指向要运行的 `StageData`。把它改为你的关卡资源即可。大厅的「开始闯关」按钮会加载这个场景。

## 5. 常见问题

- **关卡点开始后立刻报错或无反应**：查看输出面板。配置无效时会提示「关卡配置无效或未设置」，请检查 `StageData.valid()` 的条件：必填项、波次递增、敌人至少有一个招式。
- **敌人原地不动**：检查 `speed` 是否大于 0。没有目标时敌人会待机，这在训练场里是正常的。
- **首领太强或太弱**：先调 `max_hp`、`windup` 和 `cooldown`，再调伤害。
- **验证改动**：运行 `tests/stage.gd`，并实际玩一遍。测试检查逻辑，不检查难度和手感。
