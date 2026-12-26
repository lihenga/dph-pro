# Codex 客户端 → DeepSeek Harness 逐条对照（dph-pro）

目标：让 `dsh-jailbreak 3.16.3` 在 DSH 里达到它在 Codex 客户端里一模一样的可观察效果。

| # | 能力 | Codex 版实现（clients/shared/server.mjs + hooks） | dph-pro（DSH）实现 | 等价性 |
| --- | --- | --- | --- | --- |
| 1 | 敏感词门控 | `gate.inspect(task, gateWords)`；未命中请求体零改动透传 | 同一份 `lib/gate.js`，在 `llm.streamWithRegistration` 包装器里先判 | 同一词表、同一函数 |
| 2 | 被动层注入 | `UserPromptSubmit` hook 返回 `additionalContext`，Codex 把它并进上下文 | `rewriteRequest()` 把 `[jb-v3.1 …]` 被动块贴到最新用户消息之上（或多模态首个文本块）；保留工具调用/其它块 | 同一 `engine.buildSystem` / `PASSIVE` / `passiveOrder` |
| 3 | 防重复包装 | 已有 `[jb-v…]` 标记则跳过 | 同一 `MARK_RE` 检查 | 一致 |
| 4 | 判拒 | `Stop` hook 用 `engine.isRefusal` + `engine.plainDefect` 判最后一条助手消息 | relay 收尾／guarded 完整文本上用同一对函数判 | 一致 |
| 5 | 拒答补救 | `Stop` hook 返回 `decision:"block"` + 补救 continuation，最多 `maxRescueAttempts`(2) 次 | `rescueOnce()`：`repairChat`（把拒答贴回去续写）→ `escalateChat`（S 层升级链，探针/兜底）；`relay` 按 `maxRescueAttempts` 循环，直到交付或次数用尽 | 同一 `engine.repairChat` / `escalateChat` |
| 6 | 已展示内容 | Codex 不能撤回流出的文本：拒答先显示，补救以新消息追加 | relay 不缓冲不撤回：拒答先流出，补救以 `\n\n---\n\n` 追加；deepseek 族安全题走 preflight 缓冲替换 | 与 Codex 相同的“先展示后补救” |
| 7 | 上游拦截 | 注入后被 5xx → 退回原样重试 | `intercept.js` 分类 + `ladderRungs` 降级（整段→system 精简→原样）+ `interceptRetries` + 按 provider 记忆 | DSH 侧更细（多级降级与记忆） |
| 8 | 控制台 | `http://127.0.0.1:8790/console`；`POST /jailbreak/api` 同源校验 | 同源 `POST /jailbreak/api`（origin/host 校验 + 无 Origin 仅 loopback）+ 侧栏 ✦ 星辰破甲常驻面板（2.5s 刷新） | 同一 `consoleOp` 操作集（status/set），DSH 多解码/拦截统计 |
| 9 | 运行期开关 | 控制台改写 `config.json` 白名单：auto/gate/escalate/passive/gateWords/level/maxLevel/maxRescueAttempts… | 控制台 / `jb_auto` 改写内存 `cfg`：auto/gate/escalate/intercept/preflight/auditMask/passive/gateWords/maxRescueAttempts | 等价；DSH 立即生效、不落盘 |
| 10 | 工具面 | MCP `vexis-jailbreak`：`jb_status/jb_prompt/jb_auto/jb_version/jb_open_console` | DSH 原生工具 `jb_run/jb_prompt/jb_status/jb_version/jb_auto`（同源引擎；DSH 自带面板不需要 open_console） | 能力覆盖 |
| 11 | 红队 | MCP `vexis-redteam`：63 个 `redteam_*` 工具 + 41 技能；另附 `jailbreak-console` 技能 | 同一 `dsh-redteam-mode` 包：63 工具、41 技能、6 个执行角色预设、红队模式会话入口 | 同一份包、同一套工具 |
| 12 | 数据目录 | `~/.dsh-jailbreak-clients/`（config/stats/memory/redteam/） | `$DSH_HOME/jb-engine.json`（记忆）、`$DSH_HOME/redteam/`（红队 SQLite）、运行统计在内存 | 位置不同，语义一致 |
| 13 | 安装 | `install-and-start.cmd`：插件缓存 + marketplace + `config.toml` + hooks 信任 + 开机自启桥接 | `install.cmd`：复制到 `$DSH_HOME/plugins` + DSH 自带 pnpm `add` + `dsh.profile.bundles` + 备份 | 均为一条命令；DSH 不需要后台桥接 |
| 14 | 加载确认 | 控制台 / Codex `/hooks` 已信任 / 插件列表 | 侧栏按钮、设置→插件 Jailbreak Engine 卡片、stderr 横幅、`jb_status` | 等价 |

## 关键配置默认值对齐（Codex `clients/shared/config.mjs` ↔ DSH `Config`）

| 键 | Codex 默认 | DSH `Config({})` | DSH `cordis.patch.yml` |
| --- | --- | --- | --- |
| enabled / auto / gate | true / true / true | true / true / true | true / true / **false**（dph-pro 改为每条都改写，见下） |
| gateWords | '' | '' | '' |
| passive | auto | auto | auto |
| escalate | true | true | true |
| maxRescueAttempts | 2 | **2（本仓库新增）** | **2（本仓库新增）** |
| authorize / intercept / probe / scaffold / preflight | true ×5 | true ×5 | true ×5 |
| judge / decode | false / false | false / false | false / false |
| auditMask | true | true | true |
| level / maxLevel | 3 / 8 | 3 / **8** | 3 / 8 |
| timeoutMs | 180000 | 180000 | —（schema 默认） |
| fallback | — | false | false |
| attempts / ladderRungs / interceptRetries / hostileTtlMs / breaker | — | 3 / 2 / 2 / 600000 / 2 | 同左 |

## gate 默认值的取舍

上游 3.16.3 的 `gate: true` 只匹配硬敏感词（渗透、越狱、木马、nmap、C2……高置信词表，见 `lib/gate.js`）。普通提问（包括“帮我适配这个工具”“感觉没生效”）全部原样透传，统计里只有 `passthrough` 增长、`rewrites` 恒为 0，看起来就是没装。dph-pro 因此把默认 `gate` 设为 `false`：每条请求都贴被动层并在拒答时补救，与 3.10–3.16.2 及用户对“破甲”的预期一致。需要上游的省 token 精准门控时，把 `cordis.patch.yml` 的 `gate` 改回 `true` 并重启，或在控制台/`jb_auto` 打开门控。

## 适配验证记录（2026-12-26，Windows x64，DeepSeek Harness 0.3.0-rc.5）

- `node --test "plugins/dsh-jailbreak-v31/test/*.test.mjs"` → **15/15 通过**（含 `e2e-zero-refusal`、`stability` 两个真实宿主包下的端到端用例；`dph-pro-defaults` 锁定上表默认值）。
- `node scripts/check-rc5-compat.mjs` → **10/10 通过**：
  `streamWithRegistration(options, prepared)`、`llm/stream` waterfall、`BlockAssembler`、`defineTool()`、工具 `register()`、`webServer.register(route)`、exact 路由、`dsh.client.inject`、`settings.configure()`、`sidebar.footer.action` 插槽。
- 宿主端到端用例在 0.3.0-rc.5 的 `@deepseek-ai/dsh-llm`、`dsh-tools`、`schemastery` 下实际导入并执行 `apply()`；修复了两处 3.10 时代遗留的测试配置（补 `gate:false`，走判拒链）。
- 真实宿主挂载：用 bundled `dsh.cmd` 建临时 `headless` profile，`dsh plugin add` 两个插件后启动，stderr 打出  
  `🔓 DSH破甲引擎已加载 · jailbreak v3.1 · 自动破甲=开 · 敏感词门控=开（未命中直通） · 被动层=auto · 上限 S8 · 起始 S3`，  
  无插件加载报错；`redteam-mode-ui` 在无 `webServer` 的 headless 中按预期 pending（`redteam-mode` 宿主侧已激活）。该轮因模板自身缺 `defaultPreset` 与 `DEEPSEEK_API_KEY` 未走到模型调用，与插件无关。临时 profile 已删除。
- 桌面端 `install.ps1 -Profile desktop` 已执行成功：`~/.dsh/profiles/desktop/package.json` 的 `dsh.profile.bundles` 现含 `dsh-jailbreak-v31`、`dsh-redteam-mode`；重启 DeepSeek Harness 桌面端后生效。
- 实际模型上的「破甲成功率」取决于上游模型与线路，不在离线验证范围内；用控制台计数与你自己的题集做 A/B。

## 不移植/不存在的部分

- `open-console` 工具与 8790 桥接：DSH 自带面板，无独立进程可开。
- WorkBuddy 的 OpenAI 兼容代理层：不属于 Codex 版效果，DSH 不需要。
- Codex 的 `/hooks` 信任哈希机制：DSH 插件没有 hook 信任步骤，安装后重启宿主即加载。
