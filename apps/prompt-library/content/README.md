# Purpose: Prompt Library source-of-truth markdown tree.
# Module: apps.prompt-library.content
# Public: synced into Postgres schema `plib` by seed_from_content.py

`.md` 模版馆。当前重点：农业设备 AI 研判的**填空框**提示词。

| 分区 | 说明 |
|------|------|
| [agri_aiot/](./agri_aiot/) | 五类设备：骨架写死，模型只填 〈数值〉 / 〖选项〗 / 〈短词〉 |
