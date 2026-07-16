# Purpose: demo vs live data boundary — what is mock today, what becomes real later.
# Module: docs
# Public: contract for agents + humans (no secrets)

# Demo vs 真数边界

本仓演示优先走 **closed loop + mock**。真数接入必须显式换源，禁止 silently 混用。

## 总原则

| 层 | 今天（demo） | 以后（live） | 换源方式 |
|---|---|---|---|
| 任务/流程实例 | `tc.task` / `tc.workflow_*` 种子 | 设备/平台事件创建任务 | 写 API / 同步任务，不改模板语义 |
| 流程模板 | `tc.workflow_template` + node/edge 种子 | 可仍用同模板，或版本升级 | 新 `version`，旧 run 只读 |
| 村 / 地块（任务侧） | `tc.village` / `tc.plot`（1–4 村占位名） | 真实村名与地块编码 | UPDATE 主数据 + 改 `agri_meta.plot_link` |
| 农情地块（图谱侧） | `ods.plot` + `mock_tsdb.*` | 真实地块 + 时序库 | 新 `ods.plot`；link 改 `ods_plot_id` |
| 墒情/土壤指标 | `mock_tsdb.plot_latest_metrics` | TSDB / saas 遥测 | matcher 读源切换 |
| AI 填空框正文 | Prompt Library 馆内模版 + 种子 output | 模型实时填槽 | 节点 `ai_remark` 接 DashScope |
| 无人机/工单执行 | 种子 step `output` | 工单系统 / 飞控回执 | `do`/`verify` 节点换适配器 |

## 按应用

### 任务中心 (`flow-api` / `tc`)

- **demo**：列表与流程图全部来自种子 run；分支「是/否」已写死在模板与样例任务里。
- **live（第一阶段建议）**：只读同步外部任务状态 → 仍用同一套节点图展示；不要一开始就端到端自动下发。
- **禁止**：在未声明的情况下让 Sense 节点直连生产库改演示任务。

### 农业知识图谱 (`agri-api`)

- **demo**：匹配演示默认 `PLOT_DEMO_001`；时序来自 `mock_tsdb`。
- **live**：同一 matcher 接口，换 `plot_id` 与指标视图；`ads.*` 审计可保留。

### 提示词博物馆 (`plib-api`)

- **demo**：`content/` + DB 同步的填空框骨架。
- **live**：骨架可继续用；模型调用走 API 网关与密钥 env，不把 Key 写进 content。

## 村 / 地块对齐（松耦合）

- 权威运维层级：**任务侧** `tc.project → village → plot`。
- 农情物理地块：**图谱侧** `ods.plot`。
- 对齐表：`agri_meta.plot_link`（**无跨 schema FK**）。
  - `status=active`：可用于演示串联（当前 A01 → `PLOT_DEMO_001`）。
  - `status=provisional`：临时共用同一 `ods_plot_id`，允许以后整行改掉。
  - `status=deprecated`：忽略。
- `tc.plot.meta` 会镜像 `ods_plot_id`（S007），便于 UI 展示；**以 `plot_link` 为准**。

更新姿势（故意留松）：

1. 改村名/地块名：UPDATE `tc.village` / `tc.plot`。
2. 换农情地块：UPDATE `agri_meta.plot_link.ods_plot_id`（必要时新建 `ods.plot`）。
3. 需要重灌镜像 meta：删 `flow_meta.seed_migrations` 里 `S007__plot_meta_ods_link` 后再跑 `flow-schema`，或手工 UPDATE `tc.plot.meta`。

## 明确仍是 mock 的节点类型

| 节点大致类型 | demo 数据来源 |
|---|---|
| Sense / 指标 | 种子 `workflow_step.output` 或 mock_tsdb |
| Remark / AI | 种子样例文案；非必须打模型 |
| Decide | 种子边与样例路径 |
| Task / Do / Verify | 种子状态机推进结果 |

## 验收口令

- 改演示数据：只动 seed / `plot_link`，不改生产密钥。
- 接真数：先加适配器与 feature flag（env），默认仍走 mock。
- 打包前：`./deploy/scripts/smoke-schema.sh`（含 retired `flow.*` seed lint）。
