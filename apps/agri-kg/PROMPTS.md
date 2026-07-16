# 可复用提示词（Cursor / AI 重建用）

> 复制整段到新文件夹对话中，按需替换 `{变量}`。

---

## 1. 从零 bootstrap 项目

```
在 {新文件夹路径} 创建农业知识图谱 Docker MVP，要求：

- Docker Compose 编排 PostgreSQL（TimescaleDB 镜像即可）+ Python FastAPI
- 只建知识层：ods.crop、ods.crop_stage_rules、dws.standard_catalog、dws.std_{crop_id}、dws.crop_instance_state
- ads.decision_event、ads.standard_match_log 用于审计
- mock_tsdb.plot_latest_metrics 模拟已有 TSDB，不重建时序采集
- 环境变量读配置，禁止硬编码 localhost/密码
- db/init/*.sql 按序初始化；先玉335 玉米样板：VT 期 NORM/ADVICE/ALERT 各至少一条
- API：POST /v1/advice/match 读地块上下文 → 匹配 std 规则 → 返回 primary_action + llm_hint
- 条件 JSON 支持 min/max/lt/gt/lte/gte；scope 支持 plot_ids、irrigation_type
- 每源文件 <500 行，文件头写模块职责
- 输出 README + 本 PROMPTS.md
```

---

## 2. 新增一个品种标准表

```
在 agri-knowledge-graph 项目中为品种 {crop_id}（如 SOYBEAN_XXX）新增标准库：

1. db/init/ 新增 SQL：CREATE TABLE dws.std_{表名}
2. INSERT dws.standard_catalog 注册
3. INSERT ods.crop + ods.crop_stage_rules（阶段：{列出 stage_code}）
4. 每阶段至少：1 条 NORM（soil_moisture 范围）、1 条 ADVICE、1 条 ALERT
5. api/config.py CROP_STD_TABLE 增加映射
6. condition/action JSON 格式与现有 std_corn_xianyu_335 保持一致
7. 给出 curl 测试命令
```

---

## 3. 为某阶段批量写规则（农艺内容）

```
你是农艺专家助手。品种：{crop_name} {variety}，阶段：{stage_code} {stage_name}。

请生成 INSERT 语句写入 dws.std_{crop_id}，字段：
- rule_type: NORM | ADVICE | ALERT
- condition: JSONB，字段 soil_moisture / soil_temp / rain_days_forecast
- action: JSONB，含 action_code、human_hint、severity（ALERT 必填）

要求：
- NORM 定义适宜区间
- ADVICE 在适宜偏干/偏湿时的农事建议
- ALERT 极端干旱、渍涝、连续阴雨
- human_hint 给 LLM 润色用，措施必须可执行，禁止空泛科普
- priority：ALERT 90-100，ADVICE 20-50，NORM 10
```

---

## 4. 对接已有 TSDB（替换 mock）

```
agri-knowledge-graph 项目已有 mock_tsdb.plot_latest_metrics。

请将匹配引擎改为从外部 TSDB 读取最新指标：
- 外部连接：host={TSDB_HOST} port={TSDB_PORT} db={TSDB_DB}（环境变量）
- 读视图或 SQL：按 plot_id 取 soil_moisture、soil_temp、rain_mm_24h、observed_at
- 保留 mock 作为 fallback（USE_MOCK_TSDB=true 时走 mock）
- 不改 dws.std_* 表结构
- 写对接说明到 README「生产对接」一节
```

---

## 5. 修复「AI 农事建议乱编」链路

```
问题：LLM 直接生成农事建议，缺少结构化知识源。

目标链路：
TSDB 实测 → 算法算 stage → 查 std_{crop_id} → 命中 action → LLM 只润色 human_hint

请检查并加固：
1. matcher 是否 ALERT > ADVICE > NORM 优先级
2. 无命中时 API 返回明确 error，禁止默认建议
3. decision_event 记录 matched_rules 全量
4. 给 LLM 的系统提示词模板：「仅基于 primary_action.human_hint 润色，不得新增措施」
5. 输出一段可粘贴到 Dify/Coze 的 system prompt
```

---

## 6. 重建到新文件夹（迁移）

```
把 /Users/alex/Desktop/agri-knowledge-graph 完整复制到 {新路径}，然后：

1. 更新 docker-compose 容器名前缀为 {项目名}
2. 更新 .env 中 POSTGRES_DB、密码
3. 确认 db/init 脚本顺序 01→04
4. docker compose down -v && docker compose up -d --build
5. curl 验证 PLOT_DEMO_001 命中干旱 ALERT
6. 列出与 Obsidian 文档（时序数据仓图谱/16-农业知识图谱.md）的表字段对照
```

---

## 7. 添加 LLM 润色层（可选）

```
在 api/ 增加 routes/llm.py：

- POST /v1/advice/render：先调 run_match，再把 primary_action.human_hint 发给 {LLM_PROVIDER}
- LLM API Key 从环境变量 DASHSCOPE_API_KEY 读取
- system prompt 使用 PROMPTS.md #5 的约束
- 返回 { matched, rendered_text, event_id }
- Docker compose 增加 env_file，不提交密钥
```

---

## 9. 数据可视化

```
agri-knowledge-graph 增加可视化：
1. Adminer 服务查 PG 表
2. /dashboard 页面：vis-network 展示 品种→阶段→NORM/ADVICE/ALERT
3. 左栏规则列表、右栏地块实测 + 匹配结果
4. GET /v1/overview、/v1/graph/{crop_id}
环境变量 ADMINER_PUBLISH_PORT，更新 README。
```

---

## 8. 单条规则调试

```
地块 PLOT_DEMO_001，当前 soil_moisture={值}。

请写 SQL UPDATE mock_tsdb.plot_latest_metrics，并预测会命中 dws.std_corn_xianyu_335 哪条 rule_id，说明 condition 如何满足。
最后给 curl 命令验证。
```

---

## LLM 系统提示词模板（可直接用）

```
你是农事建议输出助手。输入为 JSON，含 primary_action 和 metrics。

规则：
1. 只能基于 primary_action.human_hint 组织语言，不得编造新的农艺措施、用药、用量
2. 可补充 metrics 中的实测值（如当前土壤湿度 xx%）
3. 若是 ALERT，语气明确、优先可执行步骤
4. 若无 primary_action，回复「当前无匹配标准，请联系农艺员维护知识库」
5. 200 字以内，面向农户可读
```
