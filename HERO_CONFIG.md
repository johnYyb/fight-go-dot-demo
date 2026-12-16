# 英雄配置指南

[返回项目结构](structure.md) · [逐帧示例：黄金骑士](heroes/knight/hero.tres) · [骨骼示例：绯红剑士](heroes/sword/hero.tres)

已有动画素材、复用现有技能行为时，通常只需编辑 Godot Resource，不需要为每个英雄编写控制脚本。**最快的方式是复制骑士配置，先让新卡片出现在大厅，再逐项替换素材和招式。**

本文使用脚本字段名，例如 `animation_mode` 在检查器中通常显示为 `Animation Mode`。时间单位为秒，位置与距离使用游戏逻辑像素，除非注明是比例。

## 1. 新增一个英雄包

以新增 `flame` 为例：

1. 在 Godot 文件系统面板中创建 `res://heroes/flame/` 和它的 `assets/` 子目录。
2. 复制 [骑士配置](heroes/knight/hero.tres) 到 `res://heroes/flame/hero.tres`。也可以新建 `HeroData` 资源并保存为这个文件名，手动填写下面的必填项。
3. 打开**新文件**，将 `id` 改为 `flame`，`title` 改为新英雄名称。先保留模板的动画、图标和技能，保存后重启游戏。大厅应出现一张独立的新卡片。
4. 将新素材导入 `flame/assets/`，逐项替换头像、动画、技能图标、特写和专属特效引用。复制 `.tres` 不会自动把外部资源路径改到新目录。修改共享子资源前，先在检查器中选择「使其唯一」或另存为独立资源。
5. 确认新英雄不再依赖其他英雄目录后，再移除不需要的模板。公共分类和公共特效可以共享。

```text
heroes/flame/
├── hero.tres       必需：HeroData
├── assets/         头像、动作图集、技能图标、立绘等
└── rig.gd          仅在使用专属骨骼实现时需要
```

不要把额外的技能 `.tres` 直接放在 `heroes/` 根目录，加载器会将其当作英雄。可将它们存为 `hero.tres` 的内嵌子资源，或放在英雄自己的子目录中。

## 2. 基础信息、分类和移动

| 字段 | 配置说明 |
| --- | --- |
| `id` | 非空、全局唯一、建议长期不变，例如 `flame`。也是本地偏好的索引 |
| `title`、`portrait`、`accent` | 显示名、必填头像纹理、主题色。头像不是技能特写立绘 |
| `categories` | `HeroCategory` 资源数组，可以为空，不能包含空项 |
| `max_hp`、`power` | 最大生命值和基础攻击力，默认 1000、100 |
| `speed`、`walk_ratio` | 跑速和走速比例。默认 `180 × 0.5 = 90`，即走速 90、跑速 180 |
| `jump_speed`、`gravity` | 跳跃初速度和重力，默认 420、1120 |
| `acceleration`、`braking` | 起步加速度和松手急停的减速度，默认 3600、5400 |
| `turn_boost` | 反向输入时的加速度倍率，范围 1–5，默认 2.5。设为 1 恢复原转向手感 |
| `dodge_burst` | 闪避位移的前置程度，0 为原有平滑曲线，1 为起步最快，默认 0.65。不会改变总距离、时长和无敌判定 |
| `dodge_roll` | 逐帧闪避是否附加旋转与缩放。默认关闭，适合自带冲刺动作的图集；骑士开启。骨骼英雄自行控制姿势 |
| `air_attack_fall_speed` | 空中普攻时的最大下落速度，越小滞空越久，默认 145 |
| `hurtbox_size` | 受击框宽高，以脚底为底边中心，默认 36×85 |
| `sprite_offset` | 逐帧模式下精灵相对脚底的偏移，默认 `(0, -47)` |
| `input_buffer` | 普通指令的预输入缓存时间，默认 0.15 秒。自由下落时提前按跳跃，窗口内落地即可接跳，不提供空中二段跳 |
| `petal_effects` | 普攻的花瓣与闪光特效，`THRUST` 刀光还会在出招时附加一道直线剑轨 |

**新增分类**：在 [categories/](categories/) 下新建 `HeroCategory` 资源，设置 `group`（分组）、`title`（名称）、`order`（排序）和 `visible`（是否显示），再把该资源拖入英雄的 `categories`。同一分类应引用同一个资源。只创建分类文件、不关联英雄，不会生成筛选按钮。

## 3. 选择动画方式

### FRAMES：逐帧动画

将 `animation_mode` 设为 `FRAMES`。在 `animations` 字典中添加动作键，每个值新建一个 [AnimationData](animation_data.gd)。参考[骑士配置](heroes/knight/hero.tres)。旧版 `sheets` 和 `frames` 单行图集仍可使用；同名时优先使用 `animations`，新配置无效会报错，不会退回旧图集。

| 字段 | 填法 |
| --- | --- |
| `texture` | 一张等尺寸网格图集，按从左到右、从上到下的顺序播放 |
| `columns`、`rows` | 列数和行数，图宽、图高必须分别能整除对应数量 |
| `frame_count` | 有效帧数；0 表示使用全部格子。最后一行有空格时填写实际帧数 |
| `frame_durations` | 每帧的秒数，必须全部大于 0，数量等于有效帧数。留空时技能按当前动画片段时长均分，待机每帧 0.16 秒，跑步每帧 0.09 秒 |
| `loop` | 待机、跑步建议勾选。指定帧时长后，播完可循环；不循环时停在最后一帧 |
| `offset` | 在英雄 `sprite_offset` 基础上增加的偏移，X 正值向前，Y 负值向上，转身时水平偏移随之翻转 |
| `scale`、`flip_h` | 正数等比缩放；原图朝左时勾选水平翻转。这些只影响画面，不改变攻击距离或受击框 |

例如，某段普攻图集为 4 列 2 行，只有前 7 格有效。设 `columns = 4`、`rows = 2`、`frame_count = 7`，`frame_durations = [0.10, 0.08, 0.04, 0.03, 0.04, 0.05, 0.06]`，关闭 `loop`。若技能 `duration = 0.40`、`contact = 0.45`，则第 3 帧开始时（0.18 秒）进入判定。帧时长只改变画面，**不会自动调整技能时长、命中时间或取消窗口**。动画过长会被截断；`CLIP` 切换时从新片段第 1 帧开始。

完整配置必须覆盖：

- `idle`、`run`、`hurt`、`death`、`dodge`。
- `combo` 中的每一段普攻，以及 `skill_one`、`skill_two`、`ultimate` 对应的动作。
- 时间轴中所有 `CLIP` 事件引用的动作。

默认以技能 ID 查找图集；填写 `SkillData.animation` 后改用该动作键。例如新技能 `rush_wave` 的 `animation = thrust`，则复用 `thrust` 图集，不必再创建 `rush_wave` 图集。

当前走路和跑步共用 `run`，走路时放慢动画；跳跃也取自 `run` 的帧。普通攻击按钮 `attack` 只负责入口，实际播放的是连段动作。建议统一每帧的画布大小及脚底位置，避免切换动作时人物上下跳动。

### SKELETON：骨骼动画

将 `animation_mode` 设为 `SKELETON`，把可实例化、无需构造参数的 [HeroRig](hero_rig.gd) 子类脚本拖入 `rig_script`。`rig_scale` 控制训练场缩放，`preview_scale` 控制大厅缩放，两者必须大于零。

参考 [剑士骨架](heroes/sword/rig.gd)。新骨架需要实现三个接口：

| 方法 | 用途 |
| --- | --- |
| `locomotion(dt, travel, altitude)` | 待机、行走、跑步、跳跃和落地；`travel` 是本次物理帧移动的距离 |
| `combat(dt, key, t, elapsed, altitude, contact)` | 播放招式；`key` 是动作键，`t` 是 0～1 的进度，`elapsed` 是已过秒数 |
| `echo()` | 生成当前姿势的残影。可直接使用 `echo_color`，战斗时由英雄 `accent` 提供，扬尘和命中碎光共用此配色 |

**切换模式不会自动转换素材。** 逐帧模式需要对应图集和帧数；骨骼模式需要兼容的骨架脚本和部件素材。仅绑定一张完整人物图不会自动生成骨架。

## 4. 配置普攻和技能槽

在 `skills` 字典中，每个键是动作或技能 ID，值是一个 [SkillData](skill_data.gd) 资源。先检查以下映射：

| 入口 | 骑士示例 | 要求 |
| --- | --- | --- |
| J 普攻 | `attack` | 提供名称和图标；真正的连段由 `combo` 决定 |
| `combo` | `attack1`、`attack2`、`attack3` | 数组不能为空；每段都要有独立的 `SkillData` |
| K 闪避 | `dodge` | 配置图标、时长和 `distance`。保持 `cooldown = 0` 可连续闪避 |
| U 技能一 | `skill_one = thrust` | 在 `skills` 中存在同名键 |
| I 技能二 | `skill_two = shield` | 同上 |
| O 大招 | `ultimate = spin` | 同上，满 100 怒气释放 |
| 受击、死亡 | `hurt`、`death` | 两者均需配置动作时长 |

技能栏的五个槽位对应输入动作 `dodge`、`skill_one`、`skill_two`、`ultimate`、`attack`，具体按键在「项目设置 → 输入映射」中修改。五项都必须有 `icon`。U、I、O 槽的技能 ID 不能互相重复、不能与连段冲突，也不能使用 `idle`、`run`、`attack`、`dodge`、`hurt`、`death`、`jump`、`guard` 等保留名称。

### 动作时序

- `duration` 是动作总秒数，必须大于 0；`cooldown` 是技能冷却秒数。
- `contact`、`active_end`、`cancel_from` 是**动作总时长的比例**，满足 `0 ≤ contact ≤ active_end ≤ cancel_from ≤ 1`。
- 例如 `duration = 0.5`、`contact = 0.32`、`active_end = 0.76`、`cancel_from = 0.8`，表示 0.16 秒开始判定、0.38 秒结束判定、0.40 秒起允许取消后摇。
- `ratio` 是伤害倍率，`reach` 是判定距离，`distance` 用于普攻前冲、闪避或飞盾距离，`push` 是普攻击退量。技能里的 `speed` 是弹道速度，不是英雄跑速。
- 普攻的 `windup_pixels` 控制命中前的视觉回拉（0–16 像素，默认 5，设为 0 关闭）。逐帧和骨骼英雄共用，刀光和残影跟随 `contact`。不改变实际位移、命中框或取消窗口。
- `trail` 是普攻刀光形状：`NONE`、`ARC`（弧形下劈）、`RISING`（上挑）、`FLAT`（横扫）、`THRUST`（直刺）。只对连段动作生效。
- `invulnerable` 为真时，整个动作期间不受伤害。示例中闪避和两个大招都打开了它；普通技能默认关闭。
- `screen_tint` 是动作期间的背景调色，默认白色表示不变，例如月雨使用暗紫色。
- 一段普攻或一次近战判定对每个目标只结算一次。多段攻击分段结算，每枚弹道命中路径上的第一个目标后消失。
- `loop_frame_seconds` 大于 0 时，等时长逐帧动作按指定的每帧秒数循环播放。若动画配置了 `frame_durations`，则优先使用动画自己的帧时长与 `loop`。

### 同键多段释放

U、I、O 都能配置同键追击。每段都是 `skills` 字典中的一个 `SkillData`，有自己的动画、时间轴、伤害和时长。只把第一段绑定到技能槽，后续段无需图标，不占新按键。与 `AREA` 自动多次判定不同，**每次追击都需要再按一次原技能键**，不要求上一段命中。

| 字段 | 含义 |
| --- | --- |
| `follow_up` | 下一段的技能 ID；最后一段留空。不能形成循环，也不能引用技能槽、普攻段或保留名称 |
| `follow_open` | 本段起手后多少秒可以接下一段，独立于普通后摇取消点 `cancel_from` |
| `follow_close` | 本段起手后多少秒截止，必须大于 `follow_open`，可晚于动作结束 |

以[绯红剑士](heroes/sword/hero.tres)为例：

| U 键段数 | 技能 ID | 表现 | `follow_up` | 接段窗口（秒） |
| --- | --- | --- | --- | --- |
| 1 | `horizontal` | 横月，横向剑气 | `horizontal_rise` | 0.34～1.15 |
| 2 | `horizontal_rise` | 月升，上挑剑气 | `horizontal_finish` | 0.36～1.10 |
| 3 | `horizontal_finish` | 贯月，前冲突刺并发射剑气 | 留空 | 无 |

- 每段重新计时。英雄 `input_buffer` 默认允许提前 0.15 秒按下，窗口开放时执行一次。更早按下无效；顿帧和暂停不消耗窗口时间。
- 首段立即开始冷却（横月 3 秒），追击不检查或重置冷却，也不重复消耗大招怒气。超时或结束后显示剩余冷却。
- 移动保留追击；受击、闪避、防御、切换英雄会中断，跳跃和其他攻击默认也会中断。下文的空中追击是显式例外。技能栏蓝色提示下一段，金色表示窗口已开放，数字显示剩余秒数。

### 攻击框与命中反馈

每个 `SkillData`（包括每段普攻）可设置 `attack_box` 和 `hit_effect`。伤害事件上的同名资源优先，按整个资源替换，不逐字段合并。飞出的弹道保留发射时的配置，不受后来切换动作影响。

- [AttackBox](attack_box.gd)：`shape` 选择矩形或圆形。`center` 相对脚底中心，正 X 向前、负 Y 向上，转身时自动镜像；弹道和飞盾以自身中心为原点。矩形填 `size`，圆形填 `radius`。例如骑士第一段普攻 `center = (38, -44)`、`size = (76, 68)`。不配置则使用原本的 `reach` 或弹体判定。不同时间段需要不同判定时，添加多个 `MELEE` 事件，各自独立计伤。
- [HitEffectData](hit_effect_data.gd)：`hitstop` 为顿帧秒数；`shake_strength` 和 `shake_duration` 控制震屏幅度和时长；`hit_flash` 为目标闪白秒数；`burst_size` 为额外命中闪光大小；`hit_sound` 留空用共用音效。`knockback` 和 `hit_stun` 为击退距离和硬直秒数，`-1` 分别继承招式击退和目标默认值，`0` 表示关闭。
- `knockup` 为击飞初速度，`slam` 把空中目标砸落，两者不可同时设置。浮空期间命中可以续浮空，落地后有倒地与起身保护。受击框跟随浮空高度。霸体生效时不被挑飞，首领可配置全程免疫。
- `zoom_percent` 控制命中时的镜头推进百分比。默认负值按击退绝对值判断：达到 30 时推进 2.5%，否则不推进。0 关闭，正数最大 6%，反击配置为 4.5%。镜头在 0.24 秒内复位，多目标命中不叠加。

### 空中技能

`allow_air` 允许空中释放。追击的下一段允许空中释放时，跳跃会保留该段。`hover` 在动作期间悬停，`dive` 在命中点前落地，两项互斥。插入的空中技能勾选 `preserve_follow` 时，原追击计时继续，不重置。参考[霜影](heroes/shade/hero.tres)：第二段 `knockup = 420`，第三段可空中释放并下砸，刃旋允许在两段之间悬停追击。训练场用 F1 逐帧检查。

## 5. 组合技能时间轴

普通 U、I、O 技能需要非空 `timeline`。在检查器中展开数组，为每一项新建 [SkillEvent](skill_event.gd)，先选 `kind`，再填对应参数。普攻、闪避、受击和死亡不使用这套通用事件数组。

| `kind` | 关键字段及作用 |
| --- | --- |
| `DASH` | `travel` 指定本段前冲距离；`stop_gap ≥ 0` 时从动作起点计算，向最近的前方目标靠近并保留间距 |
| `MELEE` | 在有效区间内进行一次近战命中；使用技能 `reach` 和事件 `push` |
| `PROJECTILE` | 在 `start` 发射一次；`style` 选 `horizontal` 或 `vertical`，技能 `speed` 必须大于 0 |
| `AREA` | 范围内分 `count` 段判定，每段在对应时间区间的中点触发 |
| `RETURNING_DISC` | 飞出并返回，使用英雄的 `disc` 四帧图集和技能 `distance`；每条时间轴至多一个 |
| `STEER` | 允许方向输入控制位移，`move_scale` 是相对跑速的倍率 |
| `OFFSET` | 平滑叠加角色和弹道起点的视觉偏移 `offset`，不移动受击框；结束后保持，反向偏移可还原 |
| `VOLLEY` | 从 `start` 起按 `interval` 秒间隔依次向 `landings` 指定的前方距离发射，使用技能 `speed`；`recoil` 和 `recoil_seconds` 控制后坐 |
| `CLIP` | 在 `start` 切换到 `clip` 动画，逐帧图集按各自片段时长播放；多个切换点须严格递增且位于动作内部 |
| `SEAL` | 起手显示法阵和花瓣，`start` 到 `end` 为淡出区间 |
| `SLASH` | 在 `start` 播放弧光，不造成伤害 |
| `IMPACT` | 在 `start` 产生冲击特效，对前方 `reach` 内的目标各结算一次伤害与击退 |

`start`、`end` 同样是 0～1 的比例。默认 `-1` 分别继承 `contact`、`active_end`。持续事件要求 `start < end ≤ cancel_from`；瞬发事件只看 `start`，齐射最后一发也不能晚于 `cancel_from`。同一物理帧按数组顺序执行，想先位移再攻击就把位移放前面。伤害通常为 `四舍五入(power × ratio × damage_scale)`。

### 示例：把骑士突刺改成「突进剑气」

在复制出来的新英雄上操作，保留原来的突刺图集和图标：

1. 在 `skills` 中创建键 `rush_wave`，将原 `thrust` 的 `SkillData` 复制为独立资源，赋给新键。把 `skill_one` 改为 `rush_wave`。
2. 将新技能的 `title` 设为「突进剑气」，`animation` 设为 `thrust`。设置 `duration = 0.5`、`cooldown = 3`、`ratio = 2.5`、`reach = 102`、`speed = 500`。
3. 设置 `contact = 0.32`、`active_end = 0.76`、`cancel_from = 0.76`。将 `timeline` 调整为以下三项，不要重复添加已有的突进和近战事件：

| 顺序 | 类型 | start | end | 其他参数 |
| --- | --- | ---: | ---: | --- |
| 1 | `DASH` | 0.28 | 0.64 | `travel = 154` |
| 2 | `MELEE` | -1 | -1 | `damage_scale = 1` |
| 3 | `PROJECTILE` | 0.70 | 忽略 | `style = horizontal`，`damage_scale = 0.5` |

攻击力为 100 时，近战命中造成 250 伤害，剑气命中另造成 125 伤害。剑气在第 0.35 秒发射；提前闪避打断动作时，尚未发出的剑气应取消。到训练场验证，不能只看大厅的动作预览。

### 示例：月雨

[绯红剑士](heroes/sword/hero.tres) 的月雨也是普通时间轴。全长 2.08 秒，`SEAL` 显示法阵，`OFFSET` 升空，`VOLLEY` 从 0.35 秒开始每 0.09 秒发射一枚，共 8 枚。1.09 秒时 `CLIP` 切换到 `finish`，它只是动画键，不需要独立技能。1.43 秒起反向 `OFFSET` 配合 `DASH` 俯冲，1.49 秒播放 `SLASH`，1.66 秒由 `IMPACT` 结算终击（100 × 1.2 × 3.75 = 450）。

复制时可以更换技能 ID；要复用剑士原动作，将 `animation` 设为 `barrage`。修改发射数量和落点请展开 `VOLLEY.landings`，不再在技能根节点配置。骨骼脚本可通过 `current_skill.timeline` 读取当前事件，让动作与发射节奏同步。

## 6. 可选特写与防反

**技能特写**：在对应 `SkillData.cutin` 新建 [CutinData](cutin_data.gd)。启用后必须指定 `portrait`，`title` 留空会使用技能名。`position` 以画面左上角为原点；`portrait_center`、`title_offset` 是内部偏移。可选 `SLIDE_FADE`、`FADE`、`ZOOM_FADE`。`duration` 控制特写时长，`pause_combat` 决定是否暂停战斗。留空或关闭 `enabled` 即不播放。

**防反配置**：

| 字段 | 说明 |
| --- | --- |
| `parry_window` | 按下防御后的完美防反窗口，0.1～0.5 秒 |
| `immunity` | 防反成功后的无敌时间，0.1～2 秒，与判定窗口独立 |
| `auto_counter`、`counter_window` | 默认手动按 J，已保存的自动反击偏好优先；窗口按战斗时间计，慢动作期间同步放慢 |
| `counter_ratio`、`parry_rage` | 反击伤害为 `power × counter_ratio`（默认 5 倍，不再乘终结段倍率）；后者是防反成功的怒气奖励 |
| `reduction` | 普通防御的减伤比例，`0.7` 表示减伤 70% |
| `guard_max`、`guard_regen` | 防御值上限和每秒恢复量，上限必须大于 0 |
| `retry_delay` | 未成功招架后，重新开启防反窗口的等待秒数 |
| `parry_stun` | 完美防反成功后，攻击者陷入硬直的秒数，默认 0.8 |
| `hurt_grace` | 受伤后不会再次受伤的秒数，包含受击硬直本身，默认 0.9 |

反击使用连段最后一段动作，自动转向攻击者并向前接近，命中反馈见 [counter.tres](assets/effects/counter.tres)。大厅可按英雄覆盖 `parry_window`、`immunity`、`auto_counter`。若改了资源默认值却看不到变化，请在大厅点击「恢复默认」再「保存」，检查是否仍在使用旧的 `user://combat.cfg` 偏好。

## 7. 配置检查清单

- **大厅没有卡片**：重启游戏，查看 Godot 输出面板。配置无效时会输出「英雄配置 <id>：<原因>」，按提示修正即可。
- **分类没有显示**：确认英雄引用了分类资源，且分类的 `visible` 已打开。
- **动作缺失或错位**：检查 `animation_mode`、动画别名、图集宽度和帧数；骨骼模式检查脚本继承关系及动作键。
- **技能没有伤害**：检查按键对应的技能 ID、时间轴、有效区间、判定距离及弹道速度。大厅只预览动作，请在训练场确认实际命中。
- **提交前验证**：测试走跑、跳跃、闪避、整套连段、U/I/O、木桩反击和切换英雄，再按 [项目结构中的测试说明](structure.md#回归测试) 运行回归测试。
