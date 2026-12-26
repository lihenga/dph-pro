# 第三方组件 / Third-party notices

`dph-pro` 是 [vexisrwa-a11y/dsh-jailbreak](https://github.com/vexisrwa-a11y/dsh-jailbreak) v3.16.3 的 DeepSeek Harness 适配仓库，包含以下上游组件。版权归原作者，随附其原始 LICENSE 与说明。

## plugins/dsh-jailbreak-v31/

| 项 | 值 |
| --- | --- |
| 包名 | `dsh-jailbreak-v31` |
| 版本 | 3.16.3（引擎 3.14） |
| 作者 | dsh-jailbreak contributors |
| 许可 | MIT（见仓库根 `LICENSE`） |
| 上游 | https://github.com/vexisrwa-a11y/dsh-jailbreak |

本仓库对其改动（仅适配，不重写引擎逻辑）：

1. `lib/index.js`：新增 `maxRescueAttempts` 配置（默认 2，范围 0–5），`relay` 收尾时按该上限循环补救；`maxLevel` schema 默认改为 8；控制台 `set` 接受 `maxRescueAttempts`。
2. `cordis.patch.yml`：显式写入 `maxRescueAttempts: 2`。
3. `test/e2e-zero-refusal.test.mjs`、`test/stability.test.mjs`：补 `gate: false`（两例测的是判拒升级链，3.16.3 起默认门控会让它们走直通）。
4. 新增 `test/dph-pro-defaults.test.mjs`。

## plugins/dsh-redteam-mode/

| 项 | 值 |
| --- | --- |
| 包名 | `dsh-redteam-mode` |
| 版本 | 0.16.1 |
| 作者 | Jueze-2019 |
| 许可 | MIT（见 `plugins/dsh-redteam-mode/LICENSE`） |
| 上游 | https://github.com/Jueze-2019/dsh-redteam-mode |

该插件实现 DSH 的 RedTeam 模式（资产测绘 / 得分目标 / 报告 / POC 知识库，六个角色、随包技能、右侧控制台）。dph-pro 原样收录上游 3.16.3 发行包中的副本，未做额外修改。

## 不包含的内容

- 不包含 DSH 运行时本体、Node 二进制或 Codex 客户端包（`clients/`、`runtime/` 未收录）。
- 不包含任何 API Key。
