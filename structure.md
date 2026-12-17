# 横版动作游戏：项目结构

这是一个 Godot 4.5 横版动作游戏原型。可从英雄大厅选择角色、预览动作，再进入**训练场**与木桩对战，或**开始闯关**：沿关卡推进，在战斗区击败成波的敌人，最后挑战首领。项目包含逐帧动画、程序骨骼和原生动画库三种英雄示例，以及一个完整的第一关。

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
| 跳跃 | Space，自由下落时可在落地前 0.15 秒内提前按下接跳 |
| 普攻连段 / 手动反击 | J |
| 地面 / 空中闪避 | K，闪避结束后可再次使用 |
| 防御 / 完美防反 | 面向敌人按 L，仅防御正面 180°。长按可原地转身，松开解除。精准防反首段后继续按住 L 可连防同一招，任一段成功后按 J 反击 |
| 技能一 / 技能二 / 满怒大招 | U / I / O |
| 绯红剑士「横月」追击 | U → U → U，每段单独按键。技能栏金色倒计时表示可以接段，移动不打断追击 |
| 霜影（敏捷双刀） | J 四段连击；U 逐影三段突进，二段挑飞、三段下砸；I 刃旋可在空中释放；满怒按 O 释放幻影十字斩 |
| 流岚（敏捷剑士） | J 三段拔刀连击；U 瞬步后 0.27～1.15 秒内再按 U 追击斩岚；I 回风可在空中悬停，攻击前后两侧；满怒按 O 释放赤霞·落日；完美防反后按 J 释放折风三返 |
| 战斗调试 | F1 开关，仅开发版训练场可用 |
| 切换英雄 / 切换木桩反击 | C / T，仅训练场可用 |
| 返回大厅 | Esc |
| 通关 / 战败结算 | R 重新挑战，Esc 返回大厅；也可用方向键选择，回车确认，默认选中重新挑战 |

在训练场按 T 开启木桩反击，靠近木桩，等预警条快满时按 L。单段或末段完美防反先顿帧 0.08 秒，再以 22% 速度播放最多 0.55 秒。顿帧时按 J 会缓存输入；主动反击时恢复正常速度，朝攻击者打出反击动作。金色按键提示消失后，J 恢复普通攻击。

面对赤岩督军的「赤岩三连斩」，接准第一下后按住 L。前两次成功各顿帧 0.04 秒、慢放最多 0.15 秒；接住末段让首领硬直，也可提前按 J 打断连击。大厅开启自动反击后会在首段成功时直接反击。继续长按只会恢复普通防御，下一招需要重新按 L 才能防反。

### 试一套空中追击

选择霜影，接近木桩或非霸体敌人，按 **U → U → Space → I → U**。第一段起手后 0.26～1 秒按第二次 U。挑飞后等到可取消时起跳，离地后按 I 悬停旋转，在第二段起手后 2.4 秒内再按 U 下砸。也可以不跳直接打完三段。首领受到伤害但不浮空。

左上角显示本次连击次数、伤害和剩余时间，右上角是整场累计伤害。每次成功命中每个目标计一次，和 J 的普攻段数无关。有效战斗时间 1.5 秒未命中、受伤或换人时断连。1、3、5、7、12、20、30 次分别为 D、C、B、A、S、SS、SSS；从 A 开始，每次晋级奖励 3 怒气，大招命中不回怒。

### 调试与音频

F1 面板中红色为当前攻击判定，绿色为受击框。点击标题可换边。支持无限生命、无限怒气、无冷却、停止木桩反击、¼/½/正常速度、暂停和单步。暂停时可输入一个动作再按「单帧」；每次推进一个物理步，包括顿帧。速度和暂停只控制战斗模拟，不改变音频、界面和特写的播放速度。关闭面板恢复正常速度与规则。闯关及发布版不创建面板。

英雄共用一套原创音效和 16 秒循环战斗配乐。大厅按钮、攻击、技能、闪避、普通与重击命中、受伤、格挡、防反和阵亡使用 [公共音频](assets/audio/)，没有角色配音。

## 目录与职责

```text
.
├── project.godot           项目入口、窗口和渲染设置
├── lobby.tscn / lobby.gd   英雄大厅、分类筛选、预览与设置
├── training.tscn           训练场节点：背景、镜头、木桩、英雄、HUD
├── training.gd             输入路由、场景流程、顿帧、镜头推进与震动、伤害数字，关卡也复用它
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
├── attack_box.gd           攻击框、镜像、矩形和圆形扫掠检测
├── hit_effect_data.gd      命中反馈与击飞参数
├── air_reaction.gd         敌人和木桩共用的浮空、倒地及起身
├── hit_chain.gd            实际命中计数、连击评价及奖励
├── combat_debug.gd         开发版训练场的 F1 调试面板
├── combat_audio.gd         共用音效播放与循环音乐
├── hurtbox.gd              Hurtbox：受击框与阵营，所有攻击都通过它找目标
├── hud.gd                  战斗按钮、血条、怒气、防御和冷却提示
├── roster.gd               英雄发现、校验和缓存
├── hero_data.gd            HeroData：英雄配置、校验与本地偏好
├── hero_visual.gd          大厅与实战统一播放：逐帧、程序骨骼、原生动画库
├── hero_rig.gd             HeroRig：骨骼动画接口
├── animation_data.gd       AnimationData：逐帧图集、播放节奏、偏移和缩放
├── category_data.gd        HeroCategory：分类资源类型
├── skill_data.gd           SkillData：招式参数、动画与时间轴
├── skill_event.gd          SkillEvent：时间轴事件类型及参数
├── skill_timeline.gd       普攻、防反与技能共用的时间轴，按角色和事件分别记录命中
├── cutin_data.gd           CutinData：技能立绘特写配置
├── skill_cutin.gd          特写播放、暂停与恢复
├── combat_fx.gd            公共特效：闪光、花瓣、残影等
├── motion_fx.gd            随战斗时间推进的浮尘、落地与急转扬尘、命中碎光
├── parry_sparks.gd         完美防反的金色时钟和火花
├── crescent.gd             剑气飞行、外观与轨迹
├── assets/
│   ├── audio/              原创共用音效与战斗配乐
│   ├── maps/               公共场景背景
│   └── effects/            公共特效图集
├── categories/             可供多个英雄引用的分类 .tres
├── enemies/                敌人配置 .tres：铁卫兵、重甲斧手、首领
├── stages/                 关卡配置 .tres：第一关「城门」
├── heroes/
│   ├── knight/             逐帧示例：hero.tres、assets/
│   ├── liulan/             流岚：原生动画库 library.tres、分层模型 model.tscn、英雄配置和素材
│   ├── shade/              霜影：四段普攻、三段突进、多行图集和大招特写
│   └── sword/              骨骼示例：hero.tres、rig.gd、assets/
└── tests/
    ├── training.gd         训练场回归测试，不是根目录的场景脚本
    └── stage.gd            敌人 AI 与关卡流程回归测试
```

`.godot/` 是本地导入缓存；`.uid` 和 `.import` 是 Godot 管理的资源标识与导入设置。移动资源时优先使用编辑器的文件系统面板，避免路径引用失效。

## 运行流程

1. **发现英雄**：[roster.gd](roster.gd) 按名称排序扫描 `res://heroes/` 的直接子目录，加载其中的 `hero.tres`，也兼容直接放在该目录下的 `.tres`。配置无效或 ID 重复时输出错误并跳过。列表会缓存，新增或删除英雄后请重启游戏。
2. **大厅展示**：[lobby.gd](lobby.gd) 从有效英雄引用的分类资源生成筛选项。同组多选取并集，不同组取交集。大厅与实战各自创建[动画表现节点](hero_visual.gd)，共用动作别名、片段切换和采样逻辑。点击技能图标只预览动作，不进行伤害结算。
3. **进入场景**：大厅保存当前英雄的防反偏好，再实例化 [training.tscn](training.tscn)（训练场）或 [stage.tscn](stage.tscn)（闯关）。关卡把训练场作为子场景复用，关闭其中的木桩和切换英雄功能，再由 [stage.gd](stage.gd) 接管镜头、边界和敌人。
4. **处理战斗**：[training.gd](training.gd) 把输入动作转成指令；[角色状态机](fighter_state.gd) 处理顿帧输入、预输入和取消，在移动、防御、连段、技能、闪避、受击、死亡之间切换。跳跃高度独立计算，空中仍能普攻和闪避。[fighter.gd](fighter.gd) 执行移动、动画和伤害结算，[时间轴](skill_timeline.gd) 按事件驱动技能。攻击判定遍历敌方 [Hurtbox](hurtbox.gd)，命中后发出 `hit(目标, 伤害, 击退)` 信号，训练场负责顿帧、震屏和伤害数字。
5. **敌人与关卡**：[enemy.gd](enemy.gd) 每帧由训练场的 `actors` 列表驱动，因此顿帧时同样冻结。敌人通过同一个 [Hurtbox](hurtbox.gd) 接受攻击，攻击英雄时调用 `take_hit`。连续防反按敌人、出招编号和段序匹配。无法招架的攻击绕过防御，只能闪避或跳跃躲开。英雄受伤后有短暂的免疫时间，防止被围攻时连续受控。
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
| 使用原生 AnimationLibrary | [英雄配置指南](HERO_CONFIG.md) 第 3 节。`LIBRARY` 使用独立、手动采样的 AnimationPlayer，不驱动战斗事件 |
| 修改大招立绘播放方式 | [cutin_data.gd](cutin_data.gd)、[skill_cutin.gd](skill_cutin.gd) |

## 回归测试

在项目根目录、保留骑士、流岚、剑士和霜影四个示例包的情况下运行：

```bash
godot --headless --script res://tests/training.gd --quit-after 10
godot --headless --script res://tests/stage.gd --quit-after 400
```

两条命令分别应输出 `Training checks passed` 和 `Stage checks passed`，且没有断言失败。Godot 的断言失败只打印 `SCRIPT ERROR: Assertion failed` 而不会改变退出码，所以必须检查输出内容。`技能「rush_wave」缺失或时间轴无效` 是故意构造的无效配置，属于预期错误。

训练场测试覆盖英雄切换、动画、移动、输入、连招、时间轴、攻击框、多目标、顿帧、防反、复活、特写、霜影浮空追击、评级与调试单步。关卡测试覆盖敌人出招、硬直、受伤保护、倒地起身、霸体、首领抗击飞、镜头、通关、战败和重试。动作观感与混音仍需在游戏内试听、试玩。
