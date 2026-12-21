# 源码导览与内容扩展

用 Godot 4.7.2 打开仓库根目录的 `project.godot`。下面的命令从仓库根目录运行，测试脚本使用 Bash 和 GNU `timeout`。

```sh
godot --headless --import
bash tools/test.sh navigation workshop
godot --path .
```

首条命令导入资源，第二条只跑指定测试，第三条启动游戏。省略测试名的 `bash tools/test.sh` 会逐个运行 `tests/*_test.gd`。在 Linux 下，脚本给每组测试单独设置临时存档目录。测试家庭档案时请使用虚构数据。

## 从一次点击追到模拟结果

[main.tscn](../main.tscn) 挂载 [main.gd](../main.gd)。首页和二级菜单由 `island_menu.gd` 显示，菜单关系、页名和脚本在 [navigation.gd](../navigation.gd) 中。跟踪试车时可从 `host.go("lab")` 开始。`main.gd` 会替换当前页面，有需要的页面用 `nav_state()` 和 `restore_nav(state)` 保留返回时的选项。`cancel_tool()` 处理临时工具的退出，`round_active()` 与 `host.refresh_header()` 协调对局时的顶栏。

| 要修改的内容 | 先读哪些文件 | 检查什么 |
| --- | --- | --- |
| 拼装与试车 | `workshop.gd`、`assembly.gd`、`bricks.gd`、`lab.gd`、`lab_track.gd` | 编辑器放置、占格、模型、动力分析、赛道 |
| 地图与布阵 | `world.gd`、`world_placement.gd`、`world_sim.gd`、`world_stage.gd` | 编辑、放置限制、寻路和计分、场景显示 |
| 耐久与动作 | `integrity.gd`、`integrity_hud.gd`、`world_damage_fx.gd`、`people_model.gd` | 规则、面板、掉件效果、人物动画 |
| 专用对局 | `campaign.gd`、`campaign_rules.gd`、`campaign_sim.gd`、`armor.gd`、`armor_sim.gd` | 经典战役与钢铁洪流各自的布阵、规则和回放 |
| 亲子游戏 | `seek.gd`、`seek_map.gd`、`seek_rules.gd` | 交接遮挡、地图持久化、脚印和搬家 |
| 造桥 | `features/bridge/bridge.gd`、`features/bridge/bridge_session.gd`、`features/bridge/bridge_rules.gd`、`features/bridge/bridge_inspector.gd` | 操作、草稿、计算、读数和图示 |
| 编程 | `code.gd`、`code_vm.gd`、`code_stage.gd` | 指令编辑、执行、预览。见[指令扩展示例](programming.md) |

`task0` 到 `task4` 与 `world_sim.gd` 的 `MODES` 顺序一致。保留已存档的任务编号。推演从开局快照进入 `start()`，使用 `AStarGrid2D` 沿网格寻路，每次 `step()` 推进 0.1 秒。修改规则时，先用同一份输入在无画面的测试中核对结果，再检查播放速度、特写和回放。

## 存档边界

`main.gd` 的 `save()` 延迟保存，`flush()` 触发写盘。[storage.gd](../storage.gd) 在独立的 `BrickIslandCommunity` 用户目录中读写 `user://atelier.json`。四个档案各有当前作品 `work`，包括 `title`、`parts`、`actor`、`world`、`program` 和 `modules`。写入时先生成 `.new`，保留上一份 `.backup`。导航历史只在内存中保存。

手动导入旧版 `BrickCommander-1` 备份时，`unpack()` 校验并列出可复制的作品，玩家只选一件导入。修改数据结构应为旧字段保留默认值，测试导入、切换档案、保存和重开。玩家操作见[存档和备份](gameplay.md#存档和备份)。

## 增加一种零件

在 [bricks.gd](../bricks.gd) 的 `catalog()` 末尾、最后一个 `return _parts` 之前加一行，复用现有光面板造型。

```gdscript
_register("tile_1x11", "光面板 1×11", "薄板", 1, 11, 1, "plate", "tile")
```

1. 前三项为稳定的零件键、名称和分类。随后的三个数为宽、深和层数。`plate` 指定功能类型，`tile` 让 `_build()` 使用光面造型。可选的最后一个参数是质量系数。
2. 作品保存 `kind、x、y、z、r、c` 及可选的 `flip`。`r` 每次绕竖轴转 90°，奇数次交换宽深。一层对应场景高度 0.36。检查 `assembly.gd` 的 `dims()` 和 `problem()`，试放、旋转并验证重叠提示。增加动力件时还要核对 `lab.gd` 的 `analyze()` 和 `integrity.gd` 的损坏逻辑。
3. 缩略图按目录顺序排布。在有图形显示的环境运行 `godot --audio-driver Dummy --script tools/thumbs.gd`，然后重新导入。图集生成说明见[素材说明](assets.md)。

```sh
godot --headless --import
bash tools/test.sh bricks models workshop lab integrity
```

## 增加一张可编辑地图

在 [world_presets.gd](../world_presets.gd) 的 `NAMES`、`TIPS`、`WEATHER` 末尾对应追加一项。在 `create()` 的 `match index` 增加同序号分支，仿照 `_forest(x,z,r)` 编写函数。

- 函数用 32 格草图坐标。`x` 为距中央的横向距离，`z` 有正负，`r` 来自固定种子。生成器会左右镜像、缩放并写入 `tiles[行 * n + 列]`。装饰使用现有的 `r` 采样，以控制大地图的物件数。
- 返回 `地形编号 + 20 × 高度`，高度为 0 至 5。草地编号 1，道路编号 3。水面 0、木桥 6、浅滩 `Sim.SHALLOW`、冰面 `Sim.ICE` 均用零高度。`marks` 依次记录蓝堡、红堡、水晶的位置，单位按 `[队伍, 类型, 位置]` 存放。
- 在 32、64、128 格上检查地标、运输车周围 3 × 3 的平坦干地，装饰数量应为 1 至 499。检查双方到水晶的耗时、上下路和塔防通路。
- `world.gd` 的 `_choose_map()` 每行四张卡，增加第九张常规地图后要检查第三行能否点到。用 `godot --audio-driver Dummy --script tools/scene_thumbs.gd` 重新生成图集，核对 `catalog.gd` 的索引和 `tests/catalog_test.gd` 的图格数。当前地图与试车路线共占 13 格。

```sh
godot --headless --import
bash tools/test.sh world_presets world_courses world_placement world catalog
```

## 增加一关造桥挑战

在 [features/bridge/bridge_rules.gd](../features/bridge/bridge_rules.gd) 的 `levels()` 数组末尾追加关卡。下面的例子沿用四格桥的支点，提高目标载重并收紧预算。

```gdscript
{"title":"小河运货", "n":4, "piers":[2], "budget":6, "par":5, "target":6},
```

`n` 为 2 至 12 的跨度。`piers` 列出允许立墩的内部节点，取 1 到 `n - 1` 且不重复。`budget` 限制总用料，`par` 是三星的用料上限，`target` 是目标载重。`slots()` 依次列出 `n` 段桥面、`2n` 根斜撑、`n - 1` 根横梁和可选桥墩。草稿按关卡与安装位编号保存，保留旧顺序。

新跨度要在 `solution()` 中给出用于提示的参考搭法。用 `Rules.scan(level, parts, level.target)` 比较纯桥面和参考桥。纯桥面应失败，参考桥应通过且 `effective == level.par`，最高用量 `peak` 随载重增加，载重 40 时应超限。同步调整 `tests/bridge_rules_test.gd` 中的关卡数，并在平板上检查选关、提示和个人记录。

```sh
bash tools/test.sh bridge_rules bridge_physics bridge_session bridge_ui bridge_inspector
```
