# 横版动作游戏：项目结构

这是一个 Godot 4.5 横版动作游戏原型。可从英雄大厅选择角色、预览动作，再进入**训练场**与木桩对战，或**开始闯关**：沿关卡推进，在战斗区击败成波的敌人，最后挑战首领。项目包含逐帧动画和骨骼动画两种英雄示例，以及一个完整的第一关。

- **新增或修改英雄**：阅读 [英雄配置指南](HERO_CONFIG.md)。
- **新增敌人、波次或关卡**：阅读 [关卡与敌人配置指南](STAGE_CONFIG.md)。
- 本文介绍如何运行项目、查找代码和验证改动。

## 启动与操作

使用 Godot 4.5.1 导入 [project.godot](project.godot)，按 **F5** 启动大厅。也可以在项目根目录运行以下命令，`godot` 代表本机 Godot 可执行文件：

```bash
godot --headless --import
godot --path .
```

首次运行或通过外部工具新增素材时先执行导入。要跳过大厅，可直接运行 `godot --path . res://training.tscn`（训练场）或 `godot --path . res://stage.tscn`（第一关）。

| 训练场操作 | 按键 |
| --- | --- |
| 行走 / 跑步 | A、D 或左右方向键；按住走，0.25 秒内双击同方向并按住跑。屏幕方向按钮规则相同 |
| 跳跃 | Space |
| 普攻连段 / 手动反击 | J |
| 地面 / 空中闪避 | K，闪避结束后可再次使用 |
| 防御 / 完美防反 | 按住 L，按下后的判定窗口内受击可触发防反 |
| 技能一 / 技能二 / 满怒大招 | U / I / O |
| 绯红剑士「横月」追击 | U → U → U，每段单独按键。技能栏金色倒计时表示可以接段，移动不打断追击 |
| 霜影（敏捷双刀） | J 四段连击；U 逐影三段突进，每段起手后 1 秒内再按 U；I 刃旋攻击两侧；满怒按 O 释放幻影十字斩 |
| 切换英雄 / 切换木桩反击 | C / T，仅训练场可用 |
| 返回大厅 | Esc |

## 目录与职责

```text
.
├── project.godot           项目入口、窗口和渲染设置
├── lobby.tscn / lobby.gd   英雄大厅、分类筛选、预览与设置
├── training.tscn           训练场节点：背景、镜头、木桩、英雄、HUD
├── training.gd             输入路由、场景流程、顿帧、镜头震动与伤害数字，关卡也复用它
├── training_dummy.gd       木桩：生命、受击反馈、回位与反击
├── stage.tscn / stage.gd   关卡：镜头锁定、波次、首领、通关与战败、重试
├── enemy.gd                敌人：AI 状态机、预警出招、受击与死亡
├── enemy_data.gd           EnemyData：敌人属性与招式列表
├── enemy_attack.gd         EnemyAttack：单个敌人招式
├── stage_data.gd           StageData：关卡长度、背景与波次
├── wave_data.gd            WaveData：触发位置与出场列表
├── spawn_data.gd           SpawnData：敌人、出场侧与延迟
├── fighter.gd              角色移动、动画、防反与伤害结算
├── fighter_state.gd        角色状态机、预输入、连段和取消规则
├── hurtbox.gd              Hurtbox：受击框与阵营，所有攻击都通过它找目标
├── hud.gd                  战斗按钮、血条、怒气、防御和冷却提示
├── roster.gd               英雄发现、校验和缓存
├── hero_data.gd            HeroData：英雄配置、校验与本地偏好
├── hero_rig.gd             HeroRig：骨骼动画接口
├── animation_data.gd       AnimationData：逐帧图集、播放节奏、偏移和缩放
├── category_data.gd        HeroCategory：分类资源类型
├── skill_data.gd           SkillData：招式参数、动画与时间轴
├── skill_event.gd          SkillEvent：时间轴事件类型及参数
├── skill_timeline.gd       每个角色独立的事件执行进度与命中记录
├── cutin_data.gd           CutinData：技能立绘特写配置
├── skill_cutin.gd          特写播放、暂停与恢复
├── combat_fx.gd            公共特效：闪光、花瓣、残影等
├── crescent.gd             剑气飞行、外观与轨迹
├── assets/
│   ├── maps/               公共场景背景
│   └── effects/            公共特效图集
├── categories/             可供多个英雄引用的分类 .tres
├── enemies/                敌人配置 .tres：铁卫兵、重甲斧手、首领
├── stages/                 关卡配置 .tres：第一关「城门」
├── heroes/
│   ├── knight/             逐帧示例：hero.tres、assets/
│   ├── shade/              霜影：四段普攻、三段突进、多行图集和大招特写
│   └── sword/              骨骼示例：hero.tres、rig.gd、assets/
└── tests/
    ├── training.gd         训练场回归测试，不是根目录的场景脚本
    └── stage.gd            敌人 AI 与关卡流程回归测试
```

`.godot/` 是本地导入缓存；`.uid` 和 `.import` 是 Godot 管理的资源标识与导入设置。移动资源时优先使用编辑器的文件系统面板，避免路径引用失效。

## 运行流程

1. **发现英雄**：[roster.gd](roster.gd) 按名称排序扫描 `res://heroes/` 的直接子目录，加载其中的 `hero.tres`，也兼容直接放在该目录下的 `.tres`。配置无效或 ID 重复时输出错误并跳过。列表会缓存，新增或删除英雄后请重启游戏。
2. **大厅展示**：[lobby.gd](lobby.gd) 从有效英雄引用的分类资源生成筛选项。同组多选取并集，不同组取交集。点击技能图标预览动作，不进行伤害结算。
3. **进入场景**：大厅保存当前英雄的防反偏好，再实例化 [training.tscn](training.tscn)（训练场）或 [stage.tscn](stage.tscn)（闯关）。关卡把训练场作为子场景复用，关闭其中的木桩和切换英雄功能，再由 [stage.gd](stage.gd) 接管镜头、边界和敌人。
4. **处理战斗**：[training.gd](training.gd) 把输入动作转成指令；[角色状态机](fighter_state.gd) 处理顿帧输入、预输入和取消，在移动、防御、连段、技能、闪避、受击、死亡之间切换。跳跃高度独立计算，空中仍能普攻和闪避。[fighter.gd](fighter.gd) 执行移动、动画和伤害结算，[时间轴](skill_timeline.gd) 按事件驱动技能。攻击判定遍历敌方 [Hurtbox](hurtbox.gd)，命中后发出 `hit(目标, 伤害, 击退)` 信号，训练场负责顿帧、震屏和伤害数字。
5. **敌人与关卡**：[enemy.gd](enemy.gd) 每帧由训练场的 `actors` 列表驱动，因此顿帧时同样冻结。敌人通过同一个 [Hurtbox](hurtbox.gd) 接受攻击，攻击英雄时调用 `take_hit`。英雄完美防反成功会让攻击者陷入硬直，无法招架的攻击则绕过防御，只能闪避或跳跃躲开。英雄受伤后有短暂的免疫时间，防止被围攻时连续受控。
6. **按键映射**：所有按键都在「项目设置 → 输入映射」中配置，同时绑定了键盘和手柄。英雄数据只声明技能槽对应的技能 ID，改键不需要改代码。
7. **区分配置与状态**：`.tres` 保存可复用的默认配置。当前生命、怒气、冷却和事件计数保存在角色实例中。玩家的防反设置按英雄 ID 写入 `user://combat.cfg`，不改写项目资源。

## 修改功能时从哪里开始

| 需求 | 入口 |
| --- | --- |
| 新增英雄、换图、调整普攻或组合现有技能行为 | [英雄配置指南](HERO_CONFIG.md) |
| 修改按键或手柄映射 | Godot「项目设置 → 输入映射」，动作名见 [project.godot](project.godot) 的 `[input]` 段 |
| 修改屏幕方向按钮或双击判定 | [training.gd](training.gd)、[hud.gd](hud.gd) |
| 新增敌人、波次或关卡 | [关卡与敌人配置指南](STAGE_CONFIG.md) |
| 新增可被攻击的其他物体 | 挂一个 [Hurtbox](hurtbox.gd)，设置不同的 `team`，接收者实现 `take_hit(amount, push, source) -> bool`。参考 [training_dummy.gd](training_dummy.gd) |
| 调整场地边界、复活位置或木桩数量 | [training.gd](training.gd) 的导出属性 `arena_bounds`、`spawn_x`、`extra_dummies` |
| 新增一种时间轴行为 | [skill_event.gd](skill_event.gd) 定义与校验参数，[skill_timeline.gd](skill_timeline.gd) 的 `advance()` 执行行为 |
| 接入新的骨架 | [hero_rig.gd](hero_rig.gd) 定义接口，[剑士骨架](heroes/sword/rig.gd) 提供示例 |
| 修改大招立绘播放方式 | [cutin_data.gd](cutin_data.gd)、[skill_cutin.gd](skill_cutin.gd) |

## 回归测试

在项目根目录、保留骑士和剑士两个示例包的情况下运行：

```bash
godot --headless --script res://tests/training.gd --quit-after 10
godot --headless --script res://tests/stage.gd --quit-after 400
```

两条命令分别应输出 `Training checks passed` 和 `Stage checks passed`，且没有断言失败。注意 Godot 的断言失败只打印 `SCRIPT ERROR: Assertion failed` 而不会改变退出码，所以必须检查输出内容。其中有一条 `技能「rush_wave」缺失或时间轴无效` 的 ERROR 是预期输出：测试故意构造了无效配置，用来验证它会被拒绝。训练场测试覆盖角色切换、动画模式、移动、暂停后方向键保持、空中闪避、连招、时间轴、多目标命中、顿帧输入缓存、按键映射、防反、复活和技能特写。关卡测试覆盖敌人出招与受伤保护、防反使敌人硬直、无法招架的攻击、霸体、同时出招名额、镜头与边界锁定、整关流程、首领、通关、战败和重试。测试默认只保留场景中的一个木桩，并按 `knight`、`sword` 两个 ID 查找示例。新增角色的素材对齐和动作观感还需在大厅及训练场检查。
