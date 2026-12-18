# 英雄资产清单：新增角色要准备什么

[项目结构](structure.md) · [英雄配置指南](HERO_CONFIG.md) · [现有英雄包](heroes/)

**先准备 1 个头像、5 个技能栏图标和 1 套角色动作。** 再根据玩法决定是否增加特写、弹体、刀光、水流、音效等。要做侧身分层角色，直接参考[流岚](heroes/liulan/)或[赫丽贝尔](heroes/tide/)，不用再为每个动作画一张整身图集。

| 标记 | 含义 |
| --- | --- |
| **必需** | 所有英雄都要提供的配置或引用。要求有引用，不要求每项都有独立文件 |
| **条件必需** | 只在选用指定动画模式、技能机制或模型节点时需要 |
| **可选** | 新英雄可以不配，使用默认表现或不显示该效果 |

“可选”不代表能直接删除现有文件。只要配置、场景、动画轨道或脚本还引用它，就要先解除或替换引用。

## 1. 英雄包与配置文件

推荐每个英雄一个目录。下例使用 Godot 原生动画库，文件名除入口 `hero.tres` 外均为约定，实际按资源引用加载。

```text
heroes/flame/
├── hero.tres           必需：英雄入口，关联头像、招式、动画和特效
├── library.tres        条件必需：LIBRARY 动画库，也可以内嵌
├── model.tscn          条件必需：分层角色的节点、贴图区域和关节位置
└── assets/
    ├── portrait.png    战斗头像
    ├── icon_attack.png / icon_dodge.png
    ├── icon_spark.png / icon_burst.png / icon_sun.png
    ├── parts.png       本例用一张部件图集拼出角色
    └── cutin.png       可选：技能特写立绘
```

| 配置项 | 要求 | 用途与填写方式 |
| --- | --- | --- |
| `HeroData.id`、`title` | 必需 | 唯一且非空的内部 ID、非空显示名。复制模板后先改这两项 |
| `portrait` | 必需 | 战斗头像，类型为 `Texture2D`，不是招式立绘 |
| `animation_mode` | 三选一 | 默认 `FRAMES`，也可选 `LIBRARY` 或 `SKELETON`，见第 3 节 |
| `combo`、`skills` | 必需 | 普攻至少一段。`skills` 保存按钮入口、各段动作和招式数据，可内嵌，不要求每招单独一个文件 |
| `skill_one`、`skill_two`、`ultimate` | 必需 | 分别填写 U、I、O 对应的技能 ID，三者不同，不能与普攻段或保留名称冲突 |
| `accent`、`categories` | 可选 | 主题色及大厅筛选标签。分类可复用 [categories/](categories/) 下的资源，数组可为空但不能含空项 |

[加载器](roster.gd)启动时扫描 `heroes/` 并缓存结果。不要在该目录**根层**放备用英雄文件夹、公共素材目录或独立技能 `.tres`，它们会被当成英雄入口。复制模板后，检查新包里的外部引用是否仍指向旧英雄。

## 2. 界面图片：头像、按钮、特写

下面以[赫丽贝尔的配置](heroes/tide/hero.tres)为例。`skills["surge"]` 表示在 `skills` 字典中找到键为 `surge` 的 `SkillData`，不是把文件命名为 `surge` 就会自动绑定。

| 资产 | 要求 | 绑定位置 | 示例文件 |
| --- | --- | --- | --- |
| 战斗头像 | 必需 | `HeroData.portrait` | [portrait.png](heroes/tide/assets/portrait.png) |
| J 普攻图标 | 必需 | `skills["attack"].icon`，不是 `attack1` | [icon_attack.png](heroes/tide/assets/icon_attack.png) |
| K 闪避图标 | 必需 | `skills["dodge"].icon` | [icon_dodge.png](heroes/tide/assets/icon_dodge.png) |
| U 技能一图标 | 必需 | `skill_one` 指向的招式，本例为 `skills["surge"].icon` | [icon_surge.png](heroes/tide/assets/icon_surge.png) |
| I 技能二图标 | 必需 | `skill_two` 指向的招式，本例为 `skills["heart"].icon` | [icon_heart.png](heroes/tide/assets/icon_heart.png) |
| O 大招图标 | 必需 | `ultimate` 指向的招式，本例为 `skills["ocean"].icon` | [icon_ocean.png](heroes/tide/assets/icon_ocean.png) |
| 技能特写立绘 | 条件必需 | 配置 `SkillData.cutin` 且 `enabled = true` 时必须填 `cutin.portrait` | [cutin.png](heroes/tide/assets/cutin.png) |

- **尺寸参考**：现有头像为 64×64、80×80 或 112×112，图标为 64×64 或 96×96。这是现有素材尺寸，不是校验限制。推荐透明背景，图标主体居中，五个槽位都填好技能名 `title`。
- **不用另画**：L 防御、跳跃、每一段普攻、同键追击和反击没有独立按钮，不要求额外图标。大厅展示模型或动画，不要求另一张全身卡面。
- **特写可不做**：留空 `cutin` 或关闭 `enabled`。启用时可用 `portrait_scale`、`portrait_center` 调整立绘，用 `title`、`title_offset` 调整文字；`duration` 控制时长，`pause_combat` 控制是否暂停战斗。详见 [CutinData](cutin_data.gd)。

## 3. 人物素材：按动画类型三选一

| 模式 | 必须准备 | 不需要额外准备 | 现有模板 |
| --- | --- | --- | --- |
| `LIBRARY` 原生动画库 | `animation_library` 及其用到的素材；多部件模型还要提供 `visual_scene` | 不要求每招一张整身 PNG，也不要求角色脚本 | [流岚](heroes/liulan/hero.tres)、[赫丽贝尔](heroes/tide/hero.tres) |
| `FRAMES` 逐帧图集 | 每个所需动作对应的 `animations` 配置和 `texture`，可复用 | 不需要模型场景、动画库或骨骼脚本 | [黄金骑士](heroes/knight/hero.tres) |
| `SKELETON` 程序骨骼 | `rig_script` 指向可无参实例化的 `HeroRig` 子类，以及该实现依赖的素材 | 不需要原生动画库；新骨架可能需要自行写角色脚本 | [绯红剑士配置](heroes/sword/hero.tres)、[骨架实现](heroes/sword/rig.gd) |

### 原生动画库：分层人物

| 资产或设置 | 要求 | 用途 |
| --- | --- | --- |
| [library.tres](heroes/tide/library.tres) | 条件必需 | `AnimationLibrary` 保存动作名、时长、循环和关键帧。绑定到 `animation_library`，不是绑定单个 `Animation` 或播放器 |
| [model.tscn](heroes/tide/model.tscn) | 分层时必需 | `visual_scene` 根节点为 `Node2D`，原点在脚底，默认朝右。头、躯干、手臂、腿、头发、裙摆、手持物和特效可分开打键 |
| [parts.png](heroes/tide/assets/parts.png) | 模型引用时必需 | `Sprite2D` 通过 `region_rect` 切出部件。换图时若排版改变，需同步修改裁切区、偏移和关节位置。也可以用多张独立贴图 |
| `RESET` 片段 | 可选，建议 | 重置姿势、显隐和透明度，避免取消技能后特效残留 |
| `SkillData.preview_bounds` | 可选 | 大厅预览的包围框，以朝右时脚底为原点；大范围技能可单独缩放、居中，不改变实战判定 |

只用一个精灵时可不填 `visual_scene`，系统会创建 `Body`。此时需在动画中设置 `Body:texture` 等属性。分层场景中可放一个直接挂在根节点下的 `AnimationPlayer` 供编辑器预览；运行时由战斗时钟统一采样。轨道只能使用模型内有效的属性或贝塞尔轨道，改节点名要同步更新轨道路径。

### 逐帧动画：每个动作的图集配置

在 `animations[动作名]` 中创建 [AnimationData](animation_data.gd)。例如 [骑士跑步图](heroes/knight/assets/knight_run_8.png) 为 1024×128，设为 8 列、1 行，每格 128×128。

| 字段 | 要求 | 用途 |
| --- | --- | --- |
| `texture` | 必需 | 等尺寸网格图集，从左到右、从上到下播放 |
| `columns`、`rows` | 按图填写 | 默认各 1；均须为正整数，图宽和图高必须分别能整除列数和行数 |
| `frame_count` | 可选 | 默认 0 表示用完所有格；最后一行有空格则填实际帧数 |
| `frame_durations` | 可选 | 每帧秒数，留空为等间隔；填写时每项必须大于 0，数量等于有效帧数 |
| `loop` | 可选 | 待机、跑步建议循环；攻击通常不循环 |
| `offset`、`scale`、`flip_h` | 可选 | 单动作偏移、正数缩放、水平翻转；全局脚底对齐用 `HeroData.sprite_offset` |

旧版单行图集仍支持 `sheets` + `frames`，同名时优先读取 `animations`。新英雄建议只用一种写法。

## 4. 动作清单：哪些必须做

这里列的是**动作用途，不是 PNG 数量**。逐帧模式用动作键，原生动画库用片段名，程序骨骼由脚本实现对应姿势。招式默认按技能 ID 找动作，也可用 `SkillData.animation` 指向已有动作。

| 动作键或来源 | 要求 | 用途与缺省行为 |
| --- | --- | --- |
| `idle`、`run` | 必需 | 待机、跑步，直接使用这两个名称。无需另建 `SkillData` |
| `dodge`、`hurt`、`death` | 必需 | 闪避、受击、死亡；三项都要有 `skills` 配置和可用动作 |
| `combo` 的每一项 | 必需 | 至少一段，默认 `attack1`、`attack2`、`attack3`。每段有自己的招式配置；`attack` 只是按钮入口 |
| U、I、O 对应技能 | 必需 | 每招都要有可用动作及非空、有效的 `timeline`。只画动画不会自动造成伤害 |
| `follow_up` 指向的追击 | 条件必需 | 每个追击都要有技能配置、有效时间轴和动作；可以复用。例如流岚 `windfall` 复用 `cleave` |
| `counter_skill` | 条件必需 | 指定独立反击时提供对应招式和动作；留空复用普攻最后一段 |
| `CLIP` 事件的 `clip` | 条件必需 | 在技能中途换动作时，目标片段必须可用；不用换动作就不需要 |
| `walk`、`jump`、`fall` | 可选 | 原生动画库：慢走缺 `walk` 时放慢 `run`；空中缺 `jump` 时用 `run`；下降缺 `fall` 时沿用空中动作。逐帧模式走路和跳跃复用 `run` |
| `guard_start`、`guard`、`guard_hit`、`parry` | 可选 | 起防、持防、格挡受击、完美防反。可只做 `guard`；缺动作时优先用持防或待机，不需要单独的 `SkillData` |

**估算工作量**：一段普攻、无追击、不单做反击时，先覆盖 `5 个基础动作 + 1 段普攻 + 3 个技能 = 9 个动作用途`。默认三段普攻则为 11 个。共用动画可减少实际制作量，但不能漏掉对应的招式配置。

## 5. 技能资产：按效果选配

| 效果 | 要求 | 配置位置与用途 |
| --- | --- | --- |
| 近战、持续范围伤害 | 无需专属图片 | `MELEE`、`AREA` 由事件结算，`count` 控制范围伤害段数。可在角色动画中直接画出效果 |
| 普通弹体、齐射 | 弹体图可选 | `PROJECTILE`、`VOLLEY` 要求 `SkillData.speed > 0`。`SkillEvent.projectile_texture` 留空用默认剑气；自定义图以中心为原点，朝右绘制，飞行时按速度方向旋转。`projectile_origin` 默认 `(18, -53)` |
| 往返飞盾 | 条件必需 | 用 `RETURNING_DISC` 时绑定 `HeroData.disc`，每条时间轴最多一个该事件。当前场景按横向 4 帧播放，参考 [256×64 飞盾图](heroes/knight/assets/knight_disc_4.png) |
| 自定义刀光、光环、爆发 | 可选 | 可画进逐帧图集，或挂到分层模型上用轨道控制显隐、帧号和缩放。没有统一的文件名要求 |
| 攻击判定 | 自定义资源可选 | `SkillData.attack_box` 或事件的 `attack_box` 引用 [AttackBox](attack_box.gd)，事件优先。图片尺寸不等于判定范围 |
| 命中反馈、音效 | 可选 | `hit_effect` 可复用[公共资源](assets/effects/)或内嵌 [HitEffectData](hit_effect_data.gd)；`hit_sound` 可指定 `AudioStream`，不填则使用默认打击音效 |

### 实例：赫丽贝尔为什么有 14 张 PNG

6 张界面图（头像 + 5 个图标）、1 张特写、1 张人物部件图，再加下列 6 张效果图。**这 6 张不是新英雄的统一要求。**

| 文件 | 尺寸 | 谁在使用 |
| --- | --- | --- |
| [arc.png](heroes/tide/assets/arc.png) | 226×226 | `Arc` 节点，前两段普攻刀光 |
| [water.png](heroes/tide/assets/water.png) | 105×58 | U 的飞行水刃；`Foam` 节点也用于闪避、第三段普攻和 U 的水花 |
| [coil_back.png](heroes/tide/assets/coil_back.png)、[coil_front.png](heroes/tide/assets/coil_front.png) | 各 992×1024，4 列 4 行 | I 的后层和前层水流，角色夹在中间形成绕身效果 |
| [bloom.png](heroes/tide/assets/bloom.png) | 480×416 | I 的心形爆发，仅控制画面；终击由第二个 `AREA` 事件结算 |
| [breaker.png](heroes/tide/assets/breaker.png) | 480×320 | O 的海浪，由 `Breaker` 节点播放 |

## 6. PNG、导入记录与缓存

| 文件 | 谁提供 | 作用与处理 |
| --- | --- | --- |
| `*.png` | 美术或开发者 | 原始图片。放入英雄自己的 `assets/` 后在 Godot 中绑定；提交到 Git |
| `*.png.import` | Godot 自动生成 | 每张 PNG 对应的文本配置，不是第二张图片。包含 UID、源路径、导入目标、压缩和透明度参数。保留并提交，不用手写或复制旧图的 UID |
| `.godot/imported/*.ctex` | Godot 自动生成 | 本地导入缓存，不作为英雄源资产提交 |

新图片放入项目后，等待 Godot 导入完成。要调整参数，在编辑器的**导入**面板修改后重新导入。当前英雄贴图使用无损压缩和透明边缘修复；大多数关闭 Mipmaps，[绯红剑士部件图](heroes/sword/assets/parts.png.import)开启。不要批量覆盖已有设置。

替换同路径原图时保留原有 `.import`。彻底移除图片时先检查 `hero.tres`、`model.tscn`、`library.tres` 和角色脚本中的引用，再通过 Godot 文件系统面板删除，确认配对记录一并移除。只想移除一个英雄时，先确认没有跨英雄引用，再移走整个英雄包，至少保留一个有效英雄。

## 7. 下次新增时，照这份清单勾选

- [ ] 选一个同类型模板，建立独立目录，修改 `id`、`title`，检查外部引用。
- [ ] 绑定头像和 J、K、U、I、O 五个图标；确认技能栏标题正确。
- [ ] 选择一种动画方式，配齐第 4 节的必需动作、普攻段和三个技能时间轴。
- [ ] 按玩法添加追击、反击、独立步态、防御、特写、弹体或音效；不用的模板效果先解除引用。
- [ ] 等待导入完成，重启游戏，在大厅检查卡片和技能预览。在训练场测试左右朝向、动作衔接和伤害，按 F1 核对判定框。
- [ ] 提交原图、配对的 `.import`、配置、场景和动画库，不提交本地缓存。

配置加载失败时，先看 Godot 输出中的英雄 ID 和错误原因。具体校验见 [HeroData](hero_data.gd)、[SkillData](skill_data.gd) 和 [SkillEvent](skill_event.gd)；数值、命中时序及完整招式示例见[英雄配置指南](HERO_CONFIG.md)。
