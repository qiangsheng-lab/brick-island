# 源码导览与内容扩展

用 Godot 4.7.2 打开仓库根目录的 `project.godot`。下面的命令从仓库根目录运行，测试脚本使用 Bash 和 GNU `timeout`。

```sh
godot --headless --import
bash tools/test.sh navigation workshop
godot --path .
```

首条命令导入资源，第二条只跑指定测试，第三条启动游戏。省略测试名的 `bash tools/test.sh` 会逐个运行 `tests/*_test.gd`。在 Linux 下，脚本给每组测试单独设置临时存档目录。测试家庭档案时请使用虚构数据。

## 目录与依赖

| 目录 | 职责 | 可以引用的游戏脚本 |
| --- | --- | --- |
| `app/` | 主场景、菜单路由、家庭设置和版本检查 | 界面、玩法、核心和语言资源 |
| `features/` | 各玩法的页面、交互与专用规则 | 玩法、共享组件和核心 |
| `shared/` | 通用控件、渲染和声音 | 共享组件和核心 |
| `core/` | 拼装、动力、编程、地图、战斗与存档 | 核心 |
| `locales/` | 菜单文案与回退 | 语言资源 |
| `tests/` | 回归用例和 `support/ui_test.gd` 的平板操作工具 | 待测模块 |

脚本移动时保留相邻的 `.gd.uid`，同时更新场景、预加载、路由表、测试和工具。运行 `python3 tools/check_project.py` 检查脚本路径、依赖方向和标识。路由表直接保存资源全路径，旧存档只保存玩法键。

## 从一次点击追到模拟结果

[main.tscn](../main.tscn) 挂载 [app/main.gd](../app/main.gd)。首页和二级菜单由 `app/navigation/island_menu.gd` 显示，菜单关系、页名和脚本在 [app/navigation/navigation.gd](../app/navigation/navigation.gd) 中。跟踪试车时可从 `host.go("lab")` 开始。`app/main.gd` 会替换当前页面，有需要的页面用 `nav_state()` 和 `restore_nav(state)` 保留返回时的选项。`cancel_tool()` 处理临时工具的退出，`round_active()` 与 `host.refresh_header()` 协调对局时的顶栏。

首页按当前档案的任务键读取星星。入口与目标在 [navigation.gd](../app/navigation/navigation.gd) 和语言表中配对，玩法在达成条件后调用 `host.earn()`。首页的「继续上局」只读取暂存摘要，点击后仍要完整校验。失去焦点时，页面用 `release_input()` 收尾，运行中的活动由[返回提示](../app/return_guard.gd)暂停。用 `bash tools/test.sh island_progress challenges interruption` 检查档案隔离和中断恢复。

| 要修改的内容 | 先读哪些文件 | 检查什么 |
| --- | --- | --- |
| 拼装与试车 | `features/workshop/workshop.gd`、`shared/rendering/assembly.gd`、`shared/rendering/bricks.gd`、`features/test_drive/lab.gd`、`features/test_drive/lab_track.gd` | 编辑器放置、占格、模型、动力分析、赛道 |
| 地图与布阵 | `features/map_editor/world.gd`、`core/maps/world_placement.gd`、`core/simulation/world_sim.gd`、`shared/rendering/world/world_stage.gd` | 编辑、放置限制、寻路和计分、场景显示 |
| 耐久与动作 | `core/simulation/integrity.gd`、`shared/ui/integrity_hud.gd`、`shared/rendering/world/world_damage_fx.gd`、`shared/rendering/people_model.gd` | 规则、面板、掉件效果、人物动画 |
| 专用对局 | `features/campaign/campaign.gd`、`core/simulation/campaign_rules.gd`、`core/simulation/campaign_sim.gd`、`features/armor/armor.gd`、`core/simulation/armor_sim.gd` | 经典战役与钢铁洪流各自的布阵、规则和回放 |
| 即时战略 | `features/strategy/strategy_page.gd`、`core/strategy/strategy_sim.gd`、`core/strategy/command_log.gd` | 三个入口切换、指令与编队、经济和生产、任务、回放 |
| 战术沙盘 | `features/turns/operations/field_page.gd`、`core/turns/operations/operation.gd`、`core/turns/operations/journal.gd` | 同步行军、视野、目标结算、逐轮回放和终局对照 |
| 三路练习 | `features/turns/turn_page.gd`、`core/turns/turn_match.gd`、`core/turns/records.gd` | 三路部署、预判与结算、暂存、回放和单轮对照 |
| 亲子游戏 | `features/hide_seek/seek.gd`、`features/hide_seek/seek_map.gd`、`features/hide_seek/seek_rules.gd` | 交接遮挡、地图持久化、脚印和搬家 |
| 造桥 | `features/bridge/bridge.gd`、`features/bridge/bridge_session.gd`、`features/bridge/bridge_rules.gd`、`features/bridge/bridge_inspector.gd` | 操作、草稿、计算、读数和图示 |
| 编程 | `features/programming/code.gd`、`core/programming/code_vm.gd`、`features/programming/code_stage.gd` | 指令编辑、执行、预览。见[指令扩展示例](programming.md) |

[game_modes.gd](../core/simulation/game_modes.gd) 将 `task0` 到 `task4` 映射到固定编号，调整菜单只需更改 `GROUPS`。地图、最近活动和回放沿用旧编号。胜负判断用 `Outcome`，战役星级和目标由 `CampaignRules.assess()` 统一计算。界面文案不参与计分。

[战场页面](../features/battle/battle_page.gd) 管理镜头、回放和播放速度。自定义地图与战役共用布阵页面，钢铁洪流单独配置编队。[地图历史](../features/map_editor/map_history.gd) 在编辑与布阵间切换时核对撤销记录。

经典战役和钢铁洪流共用[尺寸选择器](../features/battle/field_selector.gd)。最近活动的 `field_size` 只决定再次进入时的选项。开局和回放的边长取自各自的 `map.n`，格子编号始终为 `z * n + x`。新档案没有地图时才创建 64 格的双岛争夺赛。已有地图、旧回放以及固定为 32 格的试车路线沿用各自的尺寸。

- [战役地形](../core/maps/world_battlefields.gd) 保留了快速局的 32 格布局，64 格布局在 [campaign_landscapes.gd](../core/maps/campaign_landscapes.gd) 中生成。六张 128 格[远征地图](../core/maps/campaign_expeditions.gd)保留原玩法的三条道路，外围通路延伸到南北两翼。调整道路时同步检查上下路途经点、布阵区域和中央目标。运行 `bash tools/test.sh world_battlefields campaign_rules` 验证连通性、坡度和新旧关卡的得星条件。快速局沿用关卡编号作为成绩键，大地图和远征分别用 `64/关卡编号` 和 `128/关卡编号`，各自保存最高星级及对应的最短用时。
- [钢铁洪流地形](../core/maps/armor_fields.gd) 的 `lanes()`、`tracks()` 和 `launch()` 分别确定信标、车道和发车位置。[远征地形](../core/maps/armor_expeditions.gd)以第 63、64 列之间的线为镜轴，每条战线有两条车道。布阵、重组、控制点和回放取用同一套坐标。修改后运行 `bash tools/test.sh armor_fields armor_sim`。
- [小地图](../features/battle/field_minimap.gd) 为当前场景缓存地形纹理，并从可见模型读取队伍位置。家庭轮流布阵时，另一队的坐标不会出现在小地图上。触摸只调用页面的 `locate()` 移动镜头。运行 `bash tools/test.sh large_field_ui` 检查尺寸切换、隐藏队伍、镜头与调度手势。

推演从开局快照进入 `start()`，使用 `AStarGrid2D` 沿网格寻路，每次 `step()` 推进 0.1 秒。修改规则时，先用同一份输入在无画面的测试中核对结果，再检查播放速度、特写和回放。

经典战役的[指挥面板](../features/campaign/dispatch_panel.gd)管理多选和确认，[地图标记](../features/campaign/dispatch_map.gd)将路径和编号投影到屏幕。[调度规则](../core/simulation/campaign_dispatch.gd)用同一个 `plan()` 预览、校验和执行指令。在 `campaign_sim.gd` 的 `trigger_events()` 阶段，调度按模拟步执行，之后才处理维修、射击和移动。步间改道先沿原来的边走到相邻格，集结点独立于送货和占旗的计分逻辑。

调度只写入本关内存快照的可选字段 `dispatches`。每条记录保存执行步 `tick`、单位 ID 列表 `units`、指令 `action` 和参数 `value`。同一步内每个单位分别保留最后的行进和火力指令。回放从初始布阵重算路径和目标，沿用独立的 `order` 战法及 `services` 维修记录。回归用例可运行 `bash tools/test.sh campaign_dispatch campaign_dispatch_ui campaign_orders integrity_campaign`。

试车和推演通过 [vehicle_physics.gd](../core/physics/vehicle_physics.gd) 计算动力，受损后用剩余部件重新计算。试车步进由 [drive_motion.gd](../core/physics/drive_motion.gd) 处理。[code_vm.gd](../core/programming/code_vm.gd) 的 `evaluate()` 执行模块指令，错误草稿不会提交半套参数。

[试车实验](../core/physics/trial_book.gd)保留当前车辆的两次自由试车读数。[试车对比](../features/test_drive/trial_report.gd)读取这些样本，返回页面时用内存中的导航状态恢复。家庭存档仍按原来的路况键记录成绩。

[三维战场](../shared/rendering/world/world_stage.gd)在地图、镜头或姿态变化时发出 `frame_requested`。[战场页](../features/battle/battle_page.gd)按需更新三维视口，雨雪粒子运动时连续绘制。完整坦克把固定车身合成一个网格，掉件前恢复分件以便复制脱落的积木。三线态势用[同一套争夺规则](../core/strategy/armor_lanes.gd)读取当前状态。相关测试为 `battle_render`、`armor_tank` 和 `armor_lanes`。

## 回合布阵从地图到复盘

### 战术沙盘

1. [战场](../core/turns/operations/arena.gd)复制地形与地标，复用四向路网，校验连通性，选出三个据点和十个独立起点。寻路费用随天气变化。可卸货的格子按距离、连通性和视线计算，画面、绕行和交货共用这份结果。
2. [视野](../core/turns/operations/recon.gd)按队伍计算，离开视野的目标只保留两轮旧位置。红队在蓝队编辑前根据地形、据点和己方观察[决定计划](../core/turns/operations/staff.gd)。[蓝队草稿](../core/turns/operations/orders.gd)展示路线和已知风险，确认前可以撤销。
3. [回合](../core/turns/operations/operation.gd)按步交错执行[行军和警戒](../core/turns/operations/march.gd)，再依次拦云、[同时发射](../core/turns/operations/engagement.gd)、[结算任务](../core/turns/operations/objectives.gd)、维修和刷新视野。战果由据点、交货和拦截决定。
4. [指挥页](../features/turns/operations/field_page.gd)保存结果，再用[同一套地图投影](../shared/rendering/operations/diorama.gd)显示路径、可见车辆、天气和运动。暂停、加速和跳过都只影响演示。查看已结束的比赛时，[复盘](../core/turns/operations/journal.gd)为两个方案分别重建起点、路网及对手观察，推演时只在选中轮接受新指令。后续两种方案中的蓝队都沿用指令，结果不写入档案。

内置远征的起点随地图扩大，路程预算、视野和射程沿用 64 格尺度。工坊的 128 格地图保持原算法。路线估时逐格扣除当轮可用路程，每次换轮查天气，不读取红方指令。[战术小地图](../features/turns/operations/navigator.gd)从主镜头读取当前可见车辆和窗口范围，触摸只改变镜头。

[路网](../core/strategy/routes.gd)生成时缓存地面高度。回合玩法只建单格路网，即时战略另建三格宽车道。仅固定地形的沙盘调用 `index_sight()` 建立遮挡物前缀和。射线范围内有可能挡住视线的地形、视点过低或有动态建筑时，仍按原步长逐段检查。

运行 `bash tools/test.sh expedition expedition_ui operation operation_history operation_routes operation_ui`，检查单独规则、不同战场的完整回合、旧记录容错、回放一致性、真实控件和手势。官渡回放用第 5 回合护送与休整的对照检查分支互不影响。

[轻装通关测试](../tests/operation_routes_test.gd)从[指令样本](../tests/field_orders.fixture)读取开局设置和蓝队指令。6 场战役和 3 张钢铁洪流地图各有三档尺寸、两档难度。另有 4 种自定义计分任务，使用 32 和 64 格的初始地图，各跑两档难度。合计 70 局。每局都使用初始轻装，重新计算红队行动、星级与停驶次数。调平衡时如果现有路线失效，需要在同样的初始条件下确认还有三星路线。

钢铁洪流的挑战档按公开信标和红队看到的蓝车分配两翼支援。每辆车只对最近的信标贡献一次压力。信标变蓝至少表明该处需要留意，不能据此知道隐藏车的数量。测试遍历 3 张地图、3 种尺寸、4 种开局部署，检查沿用任一固定部署都无法赢遍所有挑战，并对照松涛浅滩和极光冰港的教学回放。

运输车的堵车提醒和红队的让路指令都用同一队五条预计路线。只检查装货运输车本轮能走到的格子，找出停在前方或正迎面开来的空车。挑战档的红队从返回路线向两旁找相通的空格，排除自己人和已发现的蓝车，用普通目的地和途经点下令。双方仍按原来的路程、拦截和占用规则结算。

防线预告按关卡、轮次和难度计算。「下轮新云」调用与实际出发相同的波次函数。地图继续画出本轮新旧云团的真实路线。淝水挑战最后两波的总数与初试相同，南渡口出现两朵后，下一轮北渡口出现四朵。回放测试验证第 5 轮提前调车后，两种方案在第 6 轮比分相同，第 7 轮一胜一负。

履带与轮子按两次采样之间经过的路段长度滚动，包含起点和终点处的部分路段。重复格不计里程。暂停、缩放、车辆重新出现或跨回合重置不会产生额外转动。

### 三路练习

1. [战场取样](../core/turns/field.gd)读取战役、钢铁洪流或当前自定义地图，用既有四向路网从中央目标遍历一次。两营和三个落脚点必须相通。编辑器继续拥有原地图。
2. [红队决策](../core/turns/opponent.gd)只看已结算的回合。确定红队计划后，[指令草稿](../core/turns/orders.gd)允许蓝队调车、换阵、用计或撤销。阵法预览和实际换阵共用计策校验。[车队规则](../core/turns/squad.gd)按真正出力的车辆计算阵法。
3. [回合结算](../core/turns/turn_match.gd)的 `preview()` 返回双方计划、逐车力量、损伤、维修、交付和得分。`advance()` 验证计划后采用这份结果。页面在播放动画前保存下一轮草稿或完局记录，跳过动画不会重复结算。
4. [沙盘](../features/turns/board.gd)用[同一台正交相机](../shared/rendering/turns/theater.gd)显示十辆车。控件和标记共用投影。回放里的「换个打法」重算指定轮次以前的蓝队指令，再在临时对局上预判一次。试排不能提交回合、存档或刷新成绩。

运行 `bash tools/test.sh turn_match turn_ui`。前者包含六关无需解锁配件的三星路线，并逐轮比较预判、实际结果和回放。后者用真实控件走完官渡，检查重开后的草稿、另一局暂存、玩法和家庭档案切换。

设计参考了 [Quantum-Links/TunShiTianDi.Godot 的玩法说明](https://github.com/Quantum-Links/TunShiTianDi.Godot/blob/7402c538728461eda314969189e8df610f9315dc/README.md)中五人队列、全队共享计策点和阵位影响战斗的思路。这里使用自有的积木车、地图、阵法和回合规则。没有引入对方的代码、地图、角色、游戏数据、音画或资源包。[参考项目的授权范围](https://github.com/Quantum-Links/TunShiTianDi.Godot/blob/7402c538728461eda314969189e8df610f9315dc/THIRD_PARTY.md)单独说明了第三方内容的限制。

## 即时战略从手势到回放

### 课堂如何观察一局

[课堂界面](../features/battle/classroom.gd)共用战场页面的暂停和返回逻辑。每局开始时重置[观察器](../core/strategy/field_study.gd)，在每个模拟步结束后采样。最近 30 秒保留逐步读数，趋势图保留最多 121 个间隔 5 秒的采样点和当前值。[30 秒预测](../core/strategy/field_experiment.gd)只看模拟步和可见目标，不下指令，不推进时钟，不使用随机数。回放重新计算这些观测。

[地形读图](../core/strategy/terrain_reader.gd)复用即时战略路网和每格速度，按固定步长对每条边估时。原玩法按当前路径或钢铁洪流的固定车道显示。结束时仅将首分钟的比较数字写入当前档案的即时战略回放副本，可选字段为 `study_minute`。没有旧记录、对照数字损坏、地形或难度变化时跳过对照。用 `bash tools/test.sh battle_learning battle_learning_ui` 检查预测、对照、图表、路线和实际触屏事件。

### 兵法小课怎样判定

[六关内容](../core/strategy/stratagems.gd)和战役索引一一对应，分开存放引文、白话、计名、历史联系及两种玩法的任务。每次开局、预览、回放都创建新的[任务观察器](../core/strategy/campaign_challenge.gd)。它只读每个模拟步的结果。按下战法时能看到的带货人数和云团数取自上一个已完成的模拟步，防止同一步新装的货物被提前计入。交付要核对同一单位和同一批货，护送要连续 10 步。塔防只统计战法生效的 60 步。

[跟练界面](../features/battle/campaign_practice.gd)决定何时暂停。它只在非回放的对局中把新获得的印写入当前档案的可选字典 `campaign_seals`，键为 `classic/0` 至 `classic/5` 或 `rts/0` 至 `rts/5`，只识别布尔值 `true`。原星级键、存档版本和回放格式不变。答题选择、找图位置和「再练一局」对照只在内存里。对照从课堂已有的 5 秒采样中读取同一时间点，缺测就略过。

运行 `bash tools/test.sh campaign_challenge campaign_lessons_ui` 可复测三种尺寸、三档即时战略难度、回放一致性、点图、暂停与家庭档案隔离。

### 调度与模拟

三个战场沿用原有的导航键。准备页的模式切换由 `app/main.gd` 处理，选择即时战略后都进入 [strategy_page.gd](../features/strategy/strategy_page.gd)。该页复用战场时钟、镜头、声音和小地图。[原玩法的目标条](../features/battle/round_info.gd)和即时战略界面共享事件定位。事件仍是两列，`event_cells` 只在模拟时记录有位置的事件下标。

1. [战前准备](../features/strategy/preparation.gd)读取地图、难度和作品。[strategy_map.gd](../core/strategy/strategy_map.gd)在副本上放置资源、补给站、双方营门和出生位。编辑器只把玩家指定的坐标写进 `world.strategy_pins`，顺序见 `PINS`，值为 −1 时自动选择。原布阵继续留在编辑器。
2. [触摸输入](../features/strategy/command_input.gd)区分点选、框选、长按与双指手势。[commander.gd](../features/strategy/commander.gd)把选择和编队转换为指令。点击预览、切换视角和保存小队不改变单位。路径预览与实际调度都调用 `Duties.plan()`，库存、人口和退款预览共用 `Economy.projection()`。
3. [strategy_sim.gd](../core/strategy/strategy_sim.gd)继承 `WorldSim`。每步推进 0.1 秒。天气、波次和电脑决策之后，[command_log.gd](../core/strategy/command_log.gd)依次复核并执行双方指令，再处理恢复、生产、交火、移动和目标判定。只有实际执行的指令进入回放。电脑和玩家用同一套资源与单位上限。
4. [routes.gd](../core/strategy/routes.gd)维护普通与宽车两张 `AStar2D` 路网，判定边坡、建筑、通道宽度和射线遮挡。[traffic.gd](../core/strategy/traffic.gd)保留行进中相邻两格的占用。模型、炮口、音效和物理损伤按单位的 `team` 与 `design` 读取开局车型。车辆报废后保留编号，渲染层在最后一次齐射后释放模型。
5. [fronts.gd](../core/strategy/fronts.gd)处理补给站、夺点、物资、云团、战法和星级。回放按执行步重放双方命令，不再运行电脑决策。地图、两方车型、程序结果、难度、规则与结束步随回放保存。测试时将回放经 JSON 往返后逐步比较比分、事件、库存、位置与耐久。

```sh
bash tools/test.sh strategy_commands strategy_routes strategy_economy strategy_fronts strategy_state strategy_ui
```

## 存档边界

[回合记录](../core/turns/records.gd)使用家庭档案下的可选 `turns`。三个入口各有独立偏好、未完成局和上局回放。`drill` 为真时选择三路练习。该玩法沿用 `options`、`resume`、`last`、`turns.stars` 和三路地形摘要，读档最多重新推演六轮。

[战术沙盘](../core/turns/operations/journal.gd)按入口使用 `map_options`、`map_resume` 和 `map_last`，内置关卡星级在 `turns.map_stars` 中。两种回合玩法共用已解锁的配件。沙盘只记录开局设置、蓝队每轮指令和待确认的草稿。自定义地图额外保存当时的地形、天气、地图名和三个地标。只接受 32、64 或 128 格的合法地图，并限制回合数不超过关卡上限和 20 轮。读档重建红队决策和成绩。无效记录无法继续或回放，其他进度仍可读取。调整判定规则时要考虑已有记录的复算兼容性。

`app/main.gd` 的 `save()` 延迟保存，`flush()` 触发写盘。[core/storage/storage.gd](../core/storage/storage.gd) 在原有的 `BrickCommander` 用户目录中读写 `user://atelier.json`。四个档案各有当前作品 `work`，包括 `title`、`parts`、`actor`、`world`、`program` 和 `modules`。写入时先生成 `.new`，保留上一份 `.backup`。导航历史只在内存中保存。

[save_schema.gd](../core/storage/save_schema.gd) 验证版本 1 的档案、历史、地图和零件。主文件损坏时优先恢复有效备份。检测到更高版本或两份存档均不可用时暂停写入，临时作品可手动导出。历史版本最多 40 份，回收站最多 20 份。

页面通过 `host.saved_versions()` 读取作品列表，使用 `host.progress(section)` 与 `host.save_progress(section, value)` 读写造桥、躲猫猫和战役记录。不要在玩法中直接操作存档文件。

[战略记录](../core/strategy/records.gd)使用档案内的可选字段。旧档案缺少 `strategy` 时默认进入原玩法。该字段按入口存放偏好，记录是否完成引导，并按「边长/关卡/难度」保存最高星级。`strategy_battle`、`strategy_campaign` 和 `strategy_armor` 各保存一份 `strategy_version = 1` 的回放。读取前检查地图、车型、命令和时间。某一份回放无效时，仅关闭相应的回放入口。原有的 `world_replay`、战役调度、成绩及作品不依赖这些字段。

`read_family()` 校验 `BrickCommander-1` 备份，只取四份档案和当前档案序号。`unpack()` 继续提供逐件复制的选项。只有四份本机档案仍为初始状态时，家庭中心才显示整份迁入。确认时再次检查本机档案，写入失败会恢复原内存状态。自动更新授权、语言和其他设备偏好都不会从备份读取。修改数据结构应为旧字段保留默认值，测试导入、切换档案、保存和重开。玩家操作见[存档和备份](gameplay.md#存档和备份)。

## 增加一种零件

在 [core/building/part_catalog.gd](../core/building/part_catalog.gd) 的 `catalog()` 末尾、最后一个 `return _parts` 之前加一行，复用现有光面板造型。

```gdscript
_register("tile_1x11", "光面板 1×11", "薄板", 1, 11, 1, "plate", "tile")
```

1. 前三项为稳定的零件键、名称和分类。随后的三个数为宽、深和层数。`plate` 指定功能类型，`tile` 让 `_build()` 使用光面造型。可选的最后一个参数是质量系数。
2. 作品保存 `kind、x、y、z、r、c` 及可选的 `flip`。`r` 每次绕竖轴转 90°，奇数次交换宽深。一层对应场景高度 0.36。检查 `core/building/assembly_grid.gd` 的 `dims()` 和 `problem()`，试放、旋转并验证重叠提示。增加动力件时还要核对 `features/test_drive/lab.gd` 的 `analyze()` 和 `core/simulation/integrity.gd` 的损坏逻辑。
3. 缩略图按目录顺序排布。在有图形显示的环境运行 `godot --audio-driver Dummy --script tools/thumbs.gd`，然后重新导入。图集生成说明见[素材说明](assets.md)。

```sh
godot --headless --import
bash tools/test.sh bricks models workshop lab integrity
```

## 增加一张可编辑地图

在 [core/maps/world_presets.gd](../core/maps/world_presets.gd) 的 `NAMES`、`TIPS`、`WEATHER` 末尾对应追加一项。在 `create()` 的 `match index` 增加同序号分支，仿照 `_forest(x,z,r)` 编写函数。

- 函数用 32 格草图坐标。`x` 为距中央的横向距离，`z` 有正负，`r` 来自固定种子。生成器会左右镜像、缩放并写入 `tiles[行 * n + 列]`。装饰使用现有的 `r` 采样，以控制大地图的物件数。
- 返回 `地形编号 + 20 × 高度`，高度为 0 至 5。草地编号 1，道路编号 3。水面 0、木桥 6、浅滩 `Sim.SHALLOW`、冰面 `Sim.ICE` 均用零高度。`marks` 依次记录蓝堡、红堡、水晶的位置，单位按 `[队伍, 类型, 位置]` 存放。
- 在 32、64、128 格上检查地标、运输车周围 3 × 3 的平坦干地，装饰数量应为 1 至 499。检查双方到水晶的耗时、上下路和塔防通路。
- `features/map_editor/world.gd` 的 `_choose_map()` 每行四张卡，增加第九张常规地图后要检查第三行能否点到。用 `godot --audio-driver Dummy --script tools/scene_thumbs.gd` 重新生成图集，核对 `shared/ui/catalog.gd` 的索引和 `tests/catalog_test.gd` 的图格数。当前地图与试车路线共占 13 格。

```sh
godot --headless --import
bash tools/test.sh world_presets world_courses world_placement world catalog
```

## 增加一关造桥挑战

按[关卡扩展指南](bridge-content.md)编辑 [data/bridge_levels.json](../data/bridge_levels.json)。保留已有的关卡编号与槽位，加入参考方案并运行受力、评分、提示和读档测试。Android 和 Web 均打包同一份关卡数据。

## 翻译菜单

菜单默认使用简体中文，英文可在家庭设置中预览。添加译文时保留路由键、任务编号、用户输入和文件格式。参见[菜单翻译指南](localization.md)。
