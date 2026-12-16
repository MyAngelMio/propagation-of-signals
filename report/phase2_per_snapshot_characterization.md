# Phase 2：Per-Snapshot Channel Characterization

> [审查 01 补充](issue_01_delay_reference.md)　Mean Delay 按文件零点报告，不用于测距。同一 Snapshot 各径若共享时间偏移，均值随之平移，RMS 时延扩展不变。逐径偏差尚不能排除。

运行环境：MATLAB R2026b  
数据范围：Group 5，Scenario I（25 m）和 Scenario II（90 m），2.5 GHz，全向天线

## 1. 本阶段目标与边界

本阶段把每个 Snapshot 的 15 条 MPC 转换为 Snapshot 级特征，用于后续统计信道建模。计算使用水平距离 `d` 作为主要横轴；`time` 保留在特征表中，但没有用作本阶段的横轴。

本阶段没有进行路径损耗拟合、Shadow Fading 分布拟合、Rayleigh/Rician 拟合、Doppler Spectrum 分析，也没有构建完整统计信道模型。

## 2. 计算定义

对第 `i` 个 Snapshot 的第 `l` 条 MPC，路径功率定义为

\[
P_{i,l}=|\alpha_{i,l}|^2.
\]

因此 Snapshot 总多径功率为

\[
P_i=\sum_l P_{i,l}.
\]

输出中同时保存线性自然单位和

\[
P_{i,\mathrm{dB}}=10\log_{10}(P_i).
\]

功率加权平均时延为

\[
\bar{\tau}_i=\frac{\sum_l P_{i,l}\tau_{i,l}}{\sum_l P_{i,l}},
\]

RMS 时延扩展为

\[
\sigma_{\tau,i}=\sqrt{\frac{\sum_lP_{i,l}(\tau_{i,l}-\bar{\tau}_i)^2}{\sum_lP_{i,l}}}.
\]

本阶段保持老师数据的原始单位：功率为 `|alpha|^2` 的线性自然单位，时延和 RMS 时延扩展为 `us`，距离为 `m`，时间为 `s`。如果后续需要计算以 Hz 为单位的相干带宽，必须先将时延从微秒转换为秒。

## 3. 数据对应关系与处理原则

- 每个 Snapshot 按 Phase 1 验证后的 `I × N` 结构处理，行是 Snapshot，列是 MPC。
- `alpha(i,l)` 与 `tau(i,l)` 使用同一个 MPC 索引，始终保持一一对应。
- 没有假设源向量已经按距离排序；Snapshot 分组依据同一行中共享的 UAV 位置和时间完成。
- 没有对 alpha 直接求和或取平均；所有功率权重均由 `abs(alpha).^2` 得到。
- 没有设置弱路径 MPC 阈值，也没有删除弱路径。`NumValidMPCs` 只统计有限的源数据项，不是功率门限后的路径数。
- `nu`（Doppler frequency）没有参与 PDP、平均时延或 RMS 时延扩展计算。
- 距离图为了显示连续趋势而按 `d` 排列 Snapshot 点；这只影响绘图顺序，不改变数据分组或特征计算。

## 4. 实际运行结果

| Scenario | UAV height | Snapshots | MPC/Snapshot | 所有 MPC 有效的 Snapshots | 验证 |
|---|---:|---:|---:|---:|---|
| Scenario I | 25 m | 84 | 15 | 84 | 通过 |
| Scenario II | 90 m | 60 | 15 | 60 | 通过 |

### Scenario I（25 m） · 全量 84 行

| 指标 | 最小值 | 中位数 | 最大值 |
|---|---:|---:|---:|
| Total multipath power (dB) | -109.412 dB | -78.55360 dB | -56.387 dB |
| Mean delay | 0.188 us | 1.12194 us | 3.577 us |
| RMS delay spread | 0.026 us | 0.11983 us | 1.432 us |

### Scenario II（90 m） · 全量 60 行

| 指标 | 最小值 | 中位数 | 最大值 |
|---|---:|---:|---:|
| Total multipath power (dB) | -105.927 dB | -69.38939 dB | -61.353 dB |
| Mean delay | 0.190 us | 0.63327 us | 1.742 us |
| RMS delay spread | 0.012 us | 0.05091 us | 1.174 us |

这里的 dB 是由相对信道系数的线性总功率计算得到的相对表示，不是经过绝对功率校准的接收功率，也不是路径损耗。

## 5. 结果的物理解释

- 两个场景的总多径功率随距离总体呈下降趋势，但存在明显起伏。该起伏与多径叠加、遮挡和局部深衰落相符，因此不应在本阶段用单调曲线替代原始 Snapshot 特征。
- Scenario I 的平均时延和 RMS 时延扩展总体分布更宽；其最大平均时延为 3.577 us，最大 RMS 时延扩展为 1.432 us。
- Scenario II 的中位平均时延和中位 RMS 时延扩展较小，但仍有少数 Snapshot 出现较大的时延扩展，说明不能只用中位数代表所有位置。
- 图中的尖峰已被正式标记为“教授已确认的低功率异常 Snapshot”，而不是被忽略：Scenario I 标记 1 个，Scenario II 标记 3 个。它们相对于前后相邻 Snapshot 的总功率下降分别约为 28.382 dB、35.262 dB、36.694 dB 和 31.488 dB；对应的平均时延和 RMS 时延扩展也出现同步跳变。
- 这些点的 15 条 MPC 仍然是有限值，且 `alpha–tau` 配对和 Snapshot 分组均正确。以 Scenario II Snapshot 16 为例，一个约 `0.341 us` 的 MPC 占该 Snapshot 总功率约 77.1%，而总功率本身比相邻位置低约 35 dB；因此加权平均对剩余路径的相对权重非常敏感。教授已确认四行属于异常事件，不用于解释正常深衰落。低信噪比仍为疑似原因，缺少噪声底证据。
- 这些点仍保留在完整特征表和 excluded dataset 中，并不进行插值或数值替换；从本次正式决定开始，clean dataset 和默认主图排除这 4 个 Snapshot，对照图仍保留全部 Snapshot 并用红圈高亮。
- 两个场景的 dB 中位数不能直接解释为“25 m 场景比 90 m 场景接收功率更弱或更强”，因为此处没有绝对校准，且两个场景的空间几何和测量条件可能不同。

## 6. 验证结果

自动验证包括：

1. 每个 Snapshot 的 MPC 数量和 `I × 15` 分组检查；两个场景均为 15 条有效 MPC。
2. 线性总功率、dB 总功率、平均时延和 RMS 时延扩展均为有限值；线性功率和 RMS 时延扩展均非负。
3. 功率加权平均时延均位于该 Snapshot 的 MPC 时延最小值和最大值之间。
4. 使用独立的逐 Snapshot 标量循环重新计算三条公式。两个场景的最大功率公式误差、最大平均时延误差和最大 RMS 公式误差均为 0（在 MATLAB 双精度输出精度内）。
5. 没有发现需要通过阈值删除或修复的源数据项。

按原始编号，候选条件为前后两行总功率的 dB 算术平均减去当前行总功率 dB **严格大于 20 dB**。首尾无双侧邻居，不做此筛查。候选与批准名单分别维护，若不一致则暂停发布，等待复核。敏感性检查如下：

| 复核阈值 | Scenario I 标记数 | Scenario II 标记数 |
|---:|---:|---:|
| 15 dB | 1 | 3 |
| 20 dB | 1 | 3 |
| 25 dB | 1 | 3 |

该 15/20/25 dB 检查是 Snapshot 质量复核规则，不是 MPC 弱路径删除规则。

## 7. 输出文件

主要代码：

- `src/calculateSnapshotFeatures.m`
- `src/validateSnapshotFeatures.m`
- `src/makeSnapshotFeatureTable.m`
- `src/phase2_main.m`
- `src/subsetSnapshotData.m`
- `src/loadPhase2CleanDataset.m`

数据与表格：

- `data/processed/phase2_features_scenario_i__25_m.mat`
- `data/processed/phase2_features_scenario_ii__90_m.mat`
- `data/processed/phase2_all_features.mat`
- `data/processed/phase2_clean_features.mat`
- `data/processed/phase2_excluded_features.mat`
- `data/processed/phase2_clean_mpc_data.mat`
- `data/processed/phase2_excluded_mpc_data.mat`
- `results/tables/phase2_snapshot_features.csv`
- `results/tables/phase2_snapshot_features_clean.csv`
- `results/tables/phase2_snapshot_features_excluded.csv`
- `results/tables/phase2_all_vs_clean_summary.csv`
- `results/tables/phase2_validation_summary.csv`
- `results/tables/phase2_potential_outliers.csv`
- `results/tables/phase2_outlier_sensitivity.csv`

图表：

- 每个 Scenario 各有 3 张 `Total multipath power`、`Mean delay`、`RMS delay spread` 对水平距离的图；每张同时保存 `.png` 和 MATLAB `.fig`。
- 每个 Scenario 各有 1 张包含三个经验 CDF 的图；同时保存 `.png` 和 `.fig`。

Phase 1 的 MAT、CSV 和原始 MAT 文件均未被覆盖。

## 8. 当前限制与下一阶段注意事项

- 当前功率是相对信道系数的总功率，没有绝对发射功率、天线增益、系统损耗和校准信息，因此不能直接用于路径损耗估计。
- 当前样本量为 Scenario I 的 84 个 Snapshot 和 Scenario II 的 60 个 Snapshot，分布形状仍可能受测量轨迹和空间采样影响。
- 已正式排除 4 个批准的异常 Snapshot 作为正常状态统计建模样本。原始 MAT、完整 `phase2_snapshot_features.csv` 和 excluded dataset 均保留；clean dataset 不做插值或替换。已对剔除前后的描述统计进行比较，后续 Phase 3 默认加载 clean dataset。
- RMS 时延扩展仅使用时延和路径功率，未使用 Doppler frequency。Doppler 相关分析留到后续阶段。
- 2 s 的非标准 Snapshot 时间间隔已在 Phase 1 记录；本阶段的距离特征计算不依赖等时间采样，但后续 Doppler 时间序列分析需要单独处理。

## 9. 正式 clean dataset 决策

Group 5 已决定在后续正常状态统计建模中排除以下 4 个 Snapshot：

| Scenario | Snapshot | Distance | 处理状态 | 原因 |
|---|---:|---:|---|---|
| Scenario I | 17 | 440.308 m | excluded | 孤立低功率、疑似低信噪比样本 |
| Scenario II | 16 | 131.876 m | excluded | 孤立低功率、疑似低信噪比样本 |
| Scenario II | 22 | 165.083 m | excluded | 孤立低功率、疑似低信噪比样本 |
| Scenario II | 45 | 301.990 m | excluded | 孤立低功率、疑似低信噪比样本 |

“疑似低信噪比”是质量审查描述，不表示已经获得噪声底证据，也不表示这些测量必然无效。excluded dataset 作为独立事件记录保存，不参与正常状态拟合，不进行插值或数值替换。

clean dataset 包含 Scenario I 的 83 个 Snapshot 和 Scenario II 的 57 个 Snapshot，共 140 行。完整数据集与 clean dataset 的描述统计比较保存在 `phase2_all_vs_clean_summary.csv`。例如，Scenario II 的 RMS 时延扩展中位数由全部数据的 `0.0509 us` 降为 clean dataset 的 `0.0466 us`，最大值由 `1.1741 us` 降为 `0.1209 us`；这正是排除孤立异常点对正常状态统计的影响。

后续 Phase 3 及其他正常状态分析必须通过 `src/loadPhase2CleanDataset.m` 加载 clean dataset，避免直接误用完整表或 excluded dataset。路径损耗和 Shadow Fading 拟合尚未在 Phase 2 执行；执行时应同时记录 clean/all 的参数比较。

默认 `results/figures/phase2/` 下的主图使用 clean dataset；`results/figures/phase2/all_snapshots_before_exclusion/` 下保留剔除前的完整 144 个 Snapshot 对照图，4 个排除点以红圈标出。
