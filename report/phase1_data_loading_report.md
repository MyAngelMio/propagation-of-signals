# Phase 1 数据读取与质量检查报告

检查日期：2026-12-09  
MATLAB：R2026b

## 1. 本阶段完成内容

已实现并运行以下 MATLAB 模块：

- `src/loadScenarioData.m`：读取 MAT 文件中的核心 MPC 变量；
- `src/reshapeMPCData.m`：按 Snapshot × MPC 重组数据；
- `src/validateScenarioData.m`：检查尺寸、有限值、Snapshot 对齐关系和时间间隔；
- `src/main.m`：批量处理两个 Group 5 数据集并保存结果。

原始文件位于 `data/raw/`，程序只读取原始文件，不修改原始数据。

## 2. 重组后的数据结构

每个场景输出一个 `data` 结构，主要字段如下：

| 字段 | 维度 | 含义 |
|---|---:|---|
| `distance_m` | `I×N` | 水平距离，m |
| `time_s` | `I×N` | 时间，s |
| `alpha` | `I×N` | 复数 MPC 幅度 |
| `delay_us` | `I×N` | 时延，μs |
| `doppler_Hz` | `I×N` | Doppler frequency，Hz |
| `snapshotDistance_m` | `I×1` | 每个 Snapshot 的距离 |
| `snapshotTime_s` | `I×1` | 每个 Snapshot 的时间 |
| `numSnapshots` | 标量 | `I` |
| `numMPC` | 标量 | `N` |

使用的重组方式为：

```matlab
reshape(vector, I, N)
```

其中每一行代表一个 Snapshot，每一列代表一个 MPC。

## 3. 实际运行结果

| 场景 | MPC/Snapshot | Snapshot 数量 | 总记录数 | 验证结果 |
|---|---:|---:|---:|---|
| Scenario I - 25 m | 15 | 84 | 1260 | 通过 |
| Scenario II - 90 m | 15 | 60 | 900 | 通过 |

两组数据均满足：

- 五个核心变量的总长度一致；
- 重组后的矩阵尺寸一致；
- `d` 在同一 Snapshot 内对所有 MPC 保持一致；
- `t` 在同一 Snapshot 内对所有 MPC 保持一致；
- 没有 NaN 或 Inf；
- `alpha` 被识别为复数；
- 没有负水平距离或负时延。

## 4. 时间采样结果

| 场景 | 时间间隔范围 | 中位数 | 与 1 s 的明显偏离数量 |
|---|---:|---:|---:|
| Scenario I - 25 m | 约 1–2 s | 1 s | 4 |
| Scenario II - 90 m | 约 1–2 s | 1 s | 2 |

约 1 s 的间隔存在微小浮点误差，检查程序使用 `1e-6 s` 容差判断单位间隔。剩余的 2 s 间隔是真实采样间隔差异，后续 Doppler 分析不能默认时间序列严格等间隔。

## 5. 输出文件

运行 `main.m` 后生成：

```text
data/processed/phase1_scenario_i__25_m.mat
data/processed/phase1_scenario_ii__90_m.mat
data/processed/phase1_validation_summary.csv
data/processed/phase1_all_results.mat
```

其中：

- 两个场景 `.mat` 文件保存重组后的 `data` 和 `validation`；
- `phase1_validation_summary.csv` 保存摘要表；
- `phase1_all_results.mat` 保存两个场景的完整结果结构。

## 6. Phase 1 结论

Phase 1 已完成。两个 Group 5 数据集均通过自动化数据读取和质量检查，没有发现需要删除或修复的异常记录。

当前唯一需要在后续分析中保留的注意事项是：Snapshot 时间序列存在少量 2 s 间隔。因此，功率、路径损耗、PDP 和基础统计量可以直接进入 Phase 2；Doppler 频谱分析需要单独设计时间采样处理方法。

