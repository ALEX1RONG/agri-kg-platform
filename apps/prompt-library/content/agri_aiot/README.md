# Purpose: agri_aiot collection — five device fill-frames.
# Module: apps.prompt-library.content.agri_aiot
# Public: category folders with meta.json + fill_frame.md

对齐 `saas_ai_device_remarks`。本馆原则：**输出骨架写死，模型只做填空。**

## 五类

| 目录 | device_type | 窗口 |
|------|-------------|------|
| [weather/](./weather/) | `Weather_station` | 24h |
| [soil/](./soil/) | `Soil_sensor` | 24h |
| [pest/](./pest/) | `Pest_analysis_device` | 5 自然日 |
| [spore/](./spore/) | `Spore_trap_Device` | 5 自然日 |
| [vision/](./vision/) | `Auto_tracking_PTZ_camera` | 最新一张图 |

## 填空约定

| 记号 | 含义 |
|------|------|
| `【固定】` | 原文照抄，一个字都不能改 |
| `〖选项：A｜B｜C〗` | 只能选其中一个，禁止自造措辞 |
| `〈数值〉` | 从遥测摘要抄入，禁止四舍五入以外的改写 |
| `〈短词〉` | ≤6 个汉字，仅描述可见事实 |
| `〈日期〉` | `YYYY-MM-DD` 或摘要里的原样时间 |

模型任务只有三件事：抄数、选题、在允许槽位写短词。禁止自由成段、农事建议、肯定诊断。

## 共用固定尾句

【固定】`以上仅为设备数据初步解读，置信度不高，须由当地业务人员现场核验后方可采信。`
