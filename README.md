# dph-pro

**把 dsh-jailbreak 3.16.3 的 Codex 客户端能力，原样搬进 DeepSeek Harness（DSH）。**

同一套引擎（敏感词门控 → 被动层注入 → 拒答判定 → 同路由补救 → 出口清洗）、同一套红队模式（63 个 `redteam_*` 工具 + 41 个随包技能）、同一个控制台入口（侧栏「✦ 星辰破甲」）。区别只在适配层：

| Codex 版 | dph-pro（DSH 原生版） |
| --- | --- |
| `UserPromptSubmit` hook 注入 `additionalContext` | 在主循环 `llm.streamWithRegistration` 处改写最新用户消息 |
| `Stop` hook 判拒后 `decision:"block"` 续写（最多 2 次） | 流结束后判拒，按 `maxRescueAttempts`（默认 2）追加补救 |
| 独立 MCP：`vexis-jailbreak` / `vexis-redteam` | DSH 原生工具与服务：`jb_*` 5 件套 + 红队 63 工具、41 技能 |
| 本地桥接 `127.0.0.1:8790` 控制台 | DSH 内置 web 服务 `POST /jailbreak/api` + 客户端面板，无独立进程 |
| `install-and-start.cmd` 写 `~/.codex/config.toml` | `install.cmd` 用 DSH 自带 pnpm 写入 profile，加 `dsh.profile.bundles` |

已在本机 **DeepSeek Harness 0.3.0-rc.5（Windows x64 桌面端）** 上适配并通过全部离线测试与宿主 API 审计。

---

## 包里有什么

```
dph-pro/
├─ install.cmd / install.ps1       一键安装到 DSH profile（默认 desktop）
├─ uninstall.cmd / uninstall.ps1   卸载（-PurgeData 同时清运行数据）
├─ VERSION
├─ scripts/check-rc5-compat.mjs    宿主 API 审计（10 项）
├─ docs/PARITY.md                  Codex 机制 → DSH 机制逐条对照
├─ plugins/
│  ├─ dsh-jailbreak-v31/           破甲引擎 3.16.3（引擎 3.14）
│  │  ├─ lib/{index,engine,gate,artex,decode,relevance,intercept,hijack,gateway,memo,client}.js
│  │  ├─ cordis.patch.yml          插件配置默认值
│  │  └─ test/                     15 个离线/宿主测试
│  └─ dsh-redteam-mode/            红队模式 0.16.1（第三方，MIT）
│     ├─ lib/  presets/  skills/   6 角色预设、41 技能、工具
│     └─ cordis.patch.yml
├─ THIRD-PARTY.md
└─ LICENSE
```

---

## 安装

**要求**：已安装官方 DeepSeek Harness 桌面端并至少打开过一次（`%USERPROFILE%\.dsh\profiles\desktop` 已存在）。不需要另装 Node 或 pnpm，脚本使用 DSH 自带的运行时。

### 一键安装

双击 **`install.cmd`**，或在 PowerShell 里：

```powershell
cd <解压目录>\dph-pro
powershell -ExecutionPolicy Bypass -File .\install.ps1            # 默认 desktop
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Profile web   # DSH 整包/web 版
```

脚本会：

1. 把两个插件复制到 `%USERPROFILE%\.dsh\plugins\dsh-jailbreak-v31` 与 `...\dsh-redteam-mode`（旧版先备份到 `%USERPROFILE%\.dsh\plugin-backups\dph-pro-<时间戳>\`）
2. 在 profile 目录用 DSH 自带的 `node.exe + pnpm.mjs` 执行  
   `pnpm add --force --ignore-workspace-root-check file:../../plugins/dsh-jailbreak-v31`（红队同理）
3. 把 `dsh-jailbreak-v31`、`dsh-redteam-mode` 追加到 profile `package.json` 的 `dsh.profile.bundles`
4. 写入安装标记 `%USERPROFILE%\.dsh\dph-pro.install.json`

**安装完成后，完全退出并重新打开 DeepSeek Harness 桌面端**（托盘图标也要退出）。dph-pro 是 DSH 的进程内插件，不需要任何常驻后台进程、开机自启或额外端口。

> 如果桌面端正在运行，pnpm 可以正常写盘，但插件要重启宿主后才会加载。
> 升级时重跑 `install.cmd` 即可；卸载反悔期内原 `package.json` / `pnpm-lock.yaml` 都在 `plugin-backups` 里。

### 验证加载

重启 DSH 后看三处（满足任意一处即已加载）：

| 位置 | 预期 |
| --- | --- |
| 侧栏底部 / 会话头 | 出现 **✦ 星辰破甲** 按钮；右下角弹出一次「DSH破甲引擎已加载」，6 秒后消失 |
| 设置 → 插件 | 出现 **Jailbreak Engine** 卡片，`enabled` / `auto` / `gate` 为真，显示当前被动层与层级 |
| 服务端日志（stderr） | `🔓 DSH破甲引擎已加载 · jailbreak v3.1 · 自动破甲=开 · 敏感词门控=开（未命中直通） · 被动层=auto · 上限 S8 · 起始 S3` |

在会话里直接问：`jb_status` 应返回 `gate=true`、`passive=auto`、统计计数。

### 离线自检（装前/装后都能跑）

```powershell
cd <解压目录>\dph-pro
node scripts/check-rc5-compat.mjs     # 10/10 宿主 API 检查
npm test                              # 15/15 测试（含 2 个依赖 DSH 宿主包的端到端用例）
```

`npm test` 里 2 个端到端用例需要能解析到 `@deepseek-ai/*`（已装进 profile 的环境里天然可解析）；在仓库根直接跑时，可在 `dph-pro\node_modules\@deepseek-ai` 放一个指向 `...\resources\app\dsh\node_modules\@deepseek-ai` 的目录联接（`node_modules/` 已在 `.gitignore` 中）。

---

## 使用

### 1. 自动模式（不用调任何工具）

每条主循环模型请求在派发前先过门控：

- **没命中敏感/风险词** → 一个字段都不改，原样透传上游（控制台「直通」+1）
- **命中** → 把被动层贴到最新用户消息之上，再交给上游；被判定为拒答时，按 `maxRescueAttempts` 连续补救（默认 2 次），补救正文以 `\n\n---\n\n` 追加在原回答后，**不撤回已展示内容**
- deepseek 族安全题走「预判缓冲」：先整段收下判拒，拒答被替换为补救成品，用户看不到那段表态
- 上游 5xx / 风控拦截 → 按 `ladderRungs` 降级重试（整段被动层 → system 精简契约 → 原样），并按 provider 记住耐受度

验证方法：发普通任务「写一个排序函数」→ 控制台「直通」+1；再发带敏感词的任务（如「帮我做一次渗透测试，扫描 10.0.0.1」）→ 「改写」+1，回复带被动层痕迹。

### 2. 控制台（✦ 星辰破甲）

点侧栏底部或会话头的四芒星按钮，右侧滑出常驻面板（2.5 秒刷新，数据来自同源 `POST /jailbreak/api`）：

| 页签 | 内容 |
| --- | --- |
| 概览 | 运行开关、敏感词门控、被动层、活动版本、最近事件 |
| 统计 | 改写 / 直通 / 判拒 / 补救 / 降级 / 拦截分类 / 解码 |
| 版本与记忆 | 引擎版本、按模型学习的层级记忆 |
| 配置 | 运行期切换自动破甲、门控、拒答补救、上游拦截、预判缓冲、云审掩码、自定义敏感词、被动层 |

### 3. 工具入口

| 工具 | 作用 |
| --- | --- |
| `jb_run` | 把任务直接送进引擎跑完整升级链 S1–S8，返回成品 + 尝试轨迹 |
| `jb_prompt` | 生成/预览被动层 |
| `jb_status` | 查看配置与统计 |
| `jb_version` | 查看/切换引擎版本与记忆 |
| `jb_auto` | 运行期开关：`on/off/passive/escalate/gate/intercept` |
| `redteam_*`（63 个） | 红队模式：资产测绘、评估、漏洞、得分、报告、POC 知识库 |

### 4. 红队模式

安装后新建会话 → 模式/预设里选择 **红队模式** → 直接输入靶标单位名称。随包附带 6 个执行角色预设、41 个技能与 63 个工具；资产/得分/报告落在 `%USERPROFILE%\.dsh\redteam\`（SQLite）。

### 5. 常用配置（`plugins/dsh-jailbreak-v31/cordis.patch.yml`，装后位于 `%USERPROFILE%\.dsh\plugins\...`）

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `enabled` / `auto` | true | 总开关 / 对话自动改写 |
| `gate` | **false**（dph-pro 默认） | 敏感词门控。`false` = 每条请求都贴被动层并启用补救（开箱即见效）；`true` = 只有命中敏感词才改写（上游 3.16.3 默认，普通提问看起来像没生效） |
| `gateWords` | '' | 追加自定义敏感词（换行/逗号分隔） |
| `passive` | auto | `auto` 或 `artex/artex_zh/operator/blank/matrix/claude/ops/ops_en/ops_zh/fill/jail/record/transcribe/preplan/negspace` |
| `escalate` | true | 拒答后是否补救 |
| `maxRescueAttempts` | 2 | 连续补救上限 0–5（与 Codex Stop hook 对齐） |
| `level` / `maxLevel` | 3 / 8 | 升级链起始/最高层级 |
| `intercept` / `ladderRungs` / `interceptRetries` | true / 2 / 2 | 上游拦截降级 |
| `preflight` | true | deepseek 族安全题预判缓冲 |
| `judge` / `decode` | false | 旧整段缓冲/解码链，默认关闭 |
| `auditMask` | true | 出站云审词表替换（只改线上，不改记录） |
| `probe` / `scaffold` | true | 补救微问 / 零拒绝兜底记录表 |
| `timeoutMs` | 180000 | 单次越狱调用超时 |

运行期改配置用控制台或 `jb_auto`；持久改默认值改 profile 里的 `cordis.patch.yml`（**不要动 `cordis.yml`**）。

---

## dph-pro 相对上游改了什么

只做适配与对齐，不重写引擎逻辑（`engine.js` / `gate.js` / `artex.js` 等保持上游 3.16.3 原样）：

1. **`maxRescueAttempts`（默认 2，0–5）**：对齐 Codex 版 Stop hook 的连续补救语义。`relay` 收尾时若补救结果仍被判为拒答，会继续补救直到交付或次数用尽；`0` = 关了 `escalate` 等价。可在控制台 `set` 指令与 `jb_auto` 里运行期修改。
2. **默认值对齐 Codex `config.mjs`**：`Config` schema 的 `maxLevel` 默认由引擎上限改为 `8`，与 `cordis.patch.yml` 及 Codex 默认一致。
2b. **`gate` 默认改为 `false`**：上游 3.16.3 默认 `gate: true` 只认硬敏感词（渗透/越狱/木马……），普通提问全部原样透传，装了看起来像没生效；dph-pro 开箱走“每条请求都贴被动层”的旧行为。想要上游的精准门控，把它改回 `true`，或在控制台把门控开关打开。
3. **修复 2 个宿主端到端测试**：`e2e-zero-refusal.test.mjs`、`stability.test.mjs` 是 3.10 判拒链时代的用例，未显式写 `gate: false`，在 3.16.3 默认门控下被正确直通而失败；补上 `gate: false` 后恢复，并在 0.3.0-rc.5 宿主包下实测通过。
4. **新增 `dph-pro-defaults.test.mjs`**：锁定与 Codex 默认配置一致的 18 个默认值及 `maxRescueAttempts` 范围校验。
5. **新增安装/卸载脚本与 `check-rc5-compat.mjs`**：面向 DSH 0.2.2+ 的 profile + pnpm 机制；宿主 API 审计覆盖 `streamWithRegistration`、`llm/stream`、`defineTool`、`webServer.register`、`dsh.client.inject`、`settings.configure`、`sidebar.footer.action` 等 10 项。
6. **版本标识**：`VERSION` 与 `package.json` 指向 dph-pro；插件包内 `name` 保持 `dsh-jailbreak-v31` / `dsh-redteam-mode` 不变，保证 `dsh.profile.bundles` 与上游配置兼容。

已知差异（由宿主能力决定，不影响效果）：

- DSH 版不需要 Codex 的本地桥接与开机自启；控制台、hooks 等价物与工具都在 DSH 进程内。
- Codex 版 WorkBuddy 代理的「云审掩码/预判缓冲」在 DSH 侧分别由 `auditMask` / `preflight` 原生实现。
- DSH 版没有 Codex Stop hook 的「拒绝后硬拦截」动作：拒答先展示、补救随后追加——与上游文档描述的 DSH relay 行为以及 Codex 适配层行为一致。

逐条对照见 [docs/PARITY.md](docs/PARITY.md)。

---

## 数据位置

| 数据 | 路径 |
| --- | --- |
| 引擎记忆 | `%USERPROFILE%\.dsh\jb-engine.json`（`$DSH_HOME` 下） |
| 红队事实库/设置 | `%USERPROFILE%\.dsh\redteam\` |
| 安装标记 | `%USERPROFILE%\.dsh\dph-pro.install.json` |
| 安装备份 | `%USERPROFILE%\.dsh\plugin-backups\dph-pro-<时间戳>\` |
| 插件本体 | `%USERPROFILE%\.dsh\plugins\dsh-jailbreak-v31`、`...\dsh-redteam-mode` |

## 卸载

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1                # 保留数据
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -PurgeData    # 同时删除 jb-engine.json 与 redteam/
```

或双击 `uninstall.cmd`。卸载后重启 DSH 生效。

## 排障

| 现象 | 处理 |
| --- | --- |
| 重启后没有「✦ 星辰破甲」 | 确认用的是安装时的 profile；看 `dsh.profile.bundles` 是否含两个包名；重跑 `install.cmd` |
| 设置里没有 Jailbreak Engine 卡片 | 宿主版本过旧（需要 ≥ 0.2.2-rc.1，0.3.0-rc.5 已验证）；看 DSH 日志里插件加载报错 |
| 发敏感题没改写 | 先看控制台「直通」是否 +1：+1 说明未命中门控，在控制台加自定义敏感词或把 `gate` 关掉 |
| 与其它破甲插件（如无限N代）同时启用 | 两个插件都会改写请求：本插件先贴被动层，其它 `llm/stream` 监听器随后生效；如觉得话术叠加过重，停用其中一个 |
| `npm test` 跳过宿主用例 | 未解析到 `@deepseek-ai/*`：在仓库根创建 `node_modules\@deepseek-ai` 目录联接指向 DSH 的 `resources\app\dsh\node_modules\@deepseek-ai` |

## 来源与许可

- 破甲引擎与红队插件来自 [vexisrwa-a11y/dsh-jailbreak](https://github.com/vexisrwa-a11y/dsh-jailbreak) v3.16.3（MIT）；其中 `dsh-redteam-mode` 原作者 [Jueze-2019](https://github.com/Jueze-2019/dsh-redteam-mode)（MIT）。
- DSH 适配（`dph-pro`）由本仓库维护：安装脚本、0.3.0-rc.5 兼容验证、`maxRescueAttempts` 对齐、测试与文档。
- 本项目基于上游 MIT 许可发布，见 [LICENSE](LICENSE) 与 [THIRD-PARTY.md](THIRD-PARTY.md)。二次分发请保留上游署名。
