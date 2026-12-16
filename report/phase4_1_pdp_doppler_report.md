# Phase 4.1：PDP 与 Doppler 描述性统计

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
数据来源：实际测量 MPC 参数直接派生  
模型重建：未进行  
分布拟合：未进行

## 1. 本阶段目标和边界

本阶段完成以下直接 MPC 派生分析：

1. 离散功率时延分布（PDP）；
2. Snapshot 内归一化 PDP；
3. 功率加权平均 Doppler 频移；
4. 功率加权 Doppler spread；
5. Delay-Doppler MPC 点云；
6. 对疑似 `±75 Hz` Doppler 搜索边界进行数据质量审查和敏感性分析。

本阶段没有构造窄带复信道频率响应，没有使用局部时间变量生成时变信道，没有做 Rayleigh/Rician/Nakagami 拟合，也没有进行 Doppler FFT。因此本报告中的结果全部属于 **measured_MPC_derived**，不是模型生成结果。

## 2. 输入数据

后续正常状态分析统一由 `src/loadPhase2CleanDataset.m` 加载：

| 场景 | UAV 高度 | clean Snapshot | MPC/Snapshot | MPC 总记录数 |
|---|---:|---:|---:|---:|
| Scenario I | 25 m | 83 | 15 | 1245 |
| Scenario II | 90 m | 57 | 15 | 855 |
| 合计 | -- | 140 | 15 | 2100 |

每个 Snapshot 的 15 条 MPC 始终作为一个信道实现的组成路径处理。没有把同一 Snapshot 中的 15 条 MPC 当作 15 个独立衰落样本，也没有删除单条弱 MPC。

## 3. 计算方法

### 3.1 路径功率和 PDP

对第 `i` 个 Snapshot 的第 `l` 条 MPC：

\[
P_{i,l}=|\alpha_{i,l}|^2.
\]

离散 MPC-based PDP 写为

\[
P_i(\tau)=\sum_{l=1}^{15}P_{i,l}\delta(\tau-\tau_{i,l}).
\]

相对 PDP 为

\[
\widetilde P_i(\tau_{i,l})=
\frac{P_{i,l}}{\sum_kP_{i,k}}.
\]

`tau` 在输出中保留原始单位 μs。本阶段没有任意设置 MPC 功率阈值；只有 Phase 2 已确认的完整 Snapshot 排除规则继续生效。

### 3.2 Doppler 描述统计

使用路径功率作为权重：

\[
\bar\nu_i=
\frac{\sum_lP_{i,l}\nu_{i,l}}{\sum_lP_{i,l}},
\]

\[
\sigma_{\nu,i}=
\sqrt{\frac{\sum_lP_{i,l}(\nu_{i,l}-\bar\nu_i)^2}
{\sum_lP_{i,l}}}.
\]

这两个量是由每个 Snapshot 的实际 MPC Doppler 参数直接计算得到的描述量，不是通过 Snapshot 时间序列 FFT 得到的 Doppler 功率谱。

### 3.3 `±75 Hz` 边界审查

以 `75 Hz` 作为待审查的候选边界，定义：

\[
d_{\mathrm{boundary}}=75-|\nu|.
\]

分别统计 `|d_boundary|` 不超过 0.001、0.01、0.1、0.5 和 1 Hz 的 MPC 数量。这里的 75 Hz 只是审查假设，不在程序中被当作已经确认的物理或算法边界。

对候选 MPC 进行“屏蔽后重新计算”的结果只用于敏感性分析；候选 MPC 没有从正式 Phase 4.1 表格中删除。

## 4. Doppler 边界审查结果

### 4.1 clean dataset

| 场景 | clean MPC | `\|nu\|` 最大值 | 距边界 ≤0.001 Hz | ≤0.1 Hz | ≤0.5 Hz | ≤1 Hz | ≤0.5 Hz 的功率占比 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Scenario I | 1245 | 74.999932 Hz | 1 | 1 | 1 | 2 | 0.004056% |
| Scenario II | 855 | 74.999932 Hz | 1 | 2 | 2 | 2 | 0.011347% |

clean 数据中距 `±75 Hz` 不超过 0.5 Hz 的 3 条 MPC 为：

| 场景 | Snapshot | MPC | `nu` (Hz) | 距边界 (Hz) | 归一化路径功率 | 距离 (m) |
|---|---:|---:|---:|---:|---:|---:|
| Scenario I | 64 | 5 | +74.999932 | 0.000068 | 0.015408 | 152.791 |
| Scenario II | 15 | 5 | -74.999932 | 0.000068 | 0.008446 | 126.508 |
| Scenario II | 21 | 15 | +74.954132 | 0.045868 | 0.000051 | 159.492 |

其中 Scenario I Snapshot 64 和 Scenario II Snapshot 15 出现了完全相同的绝对 Doppler 数值 `74.9999323644312 Hz`，这确实是搜索边界或数值量化的可疑迹象，但仅凭当前 MAT 文件不能证明估计算法采用了 `±75 Hz` 截断。

### 4.2 excluded dataset 对照

为避免把异常点带入正常统计，excluded Snapshot 没有进入 Phase 4.1 的 Snapshot 表和 Doppler 统计。但边界审查单独保留了它们：

| 场景 | excluded Snapshot | 距 ±75 Hz 候选边界 ≤0.5 Hz 的 MPC | 候选 MPC 功率占该状态数据功率 |
|---|---|---:|---:|
| Scenario I | 17 | 0 | 0 |
| Scenario II | 16、22、45 | 3 | 1.9083% |

excluded 候选记录为：Scenario II Snapshot 16 的 `+74.768732 Hz`、Snapshot 22 的 `-74.999932 Hz`、Snapshot 45 的 `-74.719908 Hz`。这说明边界邻近值不只出现在 clean 数据中；但由于这些 Snapshot 本身已经被教授确认排除，它们不应恢复到正常状态统计。

全量审计表中，clean 和 excluded 状态均被单独标记，未混入 Phase 4.1 正常状态结果。

## 5. 边界值对 Doppler 统计的影响

敏感性分析只是假设性地屏蔽边界邻近 MPC，不代表正式数据处理决定。

### Scenario I

- `±0.5 Hz` 候选：1 条 MPC；总功率占比 `4.0561×10^-5`；
- 全部 clean MPC 的功率加权平均 Doppler：`49.375187 Hz`；屏蔽后：`49.374148 Hz`；
- 平均值变化：约 `0.001039 Hz`；
- Doppler spread：`4.060785 Hz` 降至 `4.057586 Hz`；
- Snapshot 级平均 Doppler 最大变化：`0.385499 Hz`；
- Snapshot 级 spread 最大变化：`0.441507 Hz`。

### Scenario II

- `±0.5 Hz` 候选：2 条 MPC；总功率占比 `1.1347×10^-4`；
- 全部 clean MPC 的功率加权平均 Doppler：`-32.684680 Hz`；屏蔽后：`-32.680131 Hz`；
- 平均值变化：约 `0.004549 Hz`；
- Doppler spread：`10.048551 Hz` 降至 `10.038182 Hz`；
- Snapshot 级平均 Doppler 最大变化：`0.320964 Hz`；
- Snapshot 级 spread 最大变化：`0.859988 Hz`。

因此，边界邻近 MPC 对两个场景的全体 clean 功率加权统计影响很小，原因是它们的总功率权重很低。但单个 Snapshot 内的局部统计可能有可见变化，所以边界审查仍应保留在质量控制记录中。

## 6. Doppler 描述统计的主要结果

Snapshot 级功率加权 Doppler 描述范围如下：

| 场景 | 平均 Doppler 最小/中位数/最大 (Hz) | Doppler spread 最小/中位数/最大 (Hz) |
|---|---:|---:|
| Scenario I | 13.366 / 51.065 / 54.441 | 0.931 / 3.059 / 9.533 |
| Scenario II | -45.668 / -42.444 / -16.434 | 0.502 / 1.622 / 7.260 |

这反映的是各场景中 MPC Doppler 参数的功率加权统计，不能单独解释为实测窄带信道包络的时间变化速度，也不能替代连续时间 Doppler spectrum。两个场景的符号差异可能与飞行方向、传播几何和场景路线有关，不能只归因于 UAV 高度。

## 7. 验证结果

两个场景均通过：

- clean 标记检查；
- 无 `PotentialOutlier` 进入正常统计；
- 每个 Snapshot 均有 15 条 MPC；
- `sum(abs(alpha).^2)` 与 Phase 2 总功率一致，最大误差约 `5.0×10^-21`；
- 每个 Snapshot 的归一化 PDP 功率和为 1，最大误差约 `5.6×10^-16`；
- 功率加权平均 Doppler 均位于该 Snapshot 的 MPC Doppler 范围内；
- Doppler spread 非负；
- 所有 delay、Doppler、功率和统计结果有限。

## 8. 输出文件

### 数据和表格

- `data/processed/phase4_1_pdp_doppler.mat`：Phase 4.1 汇总 MAT 文件；
- `results/tables/phase4_1_snapshot_pdp_doppler_features.csv`：140 行 Snapshot 级 PDP/Doppler 特征；
- `results/tables/phase4_1_mpc_pdp_delay_doppler_records.csv`：2100 行 MPC 级记录；
- `results/tables/phase4_1_doppler_boundary_summary.csv`：clean 边界摘要；
- `results/tables/phase4_1_doppler_boundary_sensitivity.csv`：clean 边界屏蔽敏感性；
- `results/tables/phase4_1_doppler_boundary_audit_all_snapshots.csv`：clean/excluded 全量边界审计摘要；
- `results/tables/phase4_1_doppler_boundary_candidate_records_all.csv`：clean/excluded 候选边界 MPC 明细；
- `results/tables/phase4_1_validation_summary.csv`：验证结果。

### 图表

`results/figures/phase4_1/` 下生成：

- 两个场景的功率加权 Doppler 均值和 spread 随距离图；
- 两个场景的归一化 PDP—距离点云图；
- 两个场景的 Delay-Doppler MPC 点云图，红色虚线为待审查的 `±75 Hz` 候选边界；
- 两场景 Doppler 描述统计对比图。

## 9. 当前结论与下一步

当前证据支持以下表述：

> 数据中存在少量非常接近 `±75 Hz` 的 Doppler 估计值，其中至少三条记录具有几乎相同的 `74.999932 Hz` 绝对值，因而应怀疑 Doppler 估计算法存在 `±75 Hz` 搜索边界或数值量化。但在获得估计器配置、搜索网格或老师确认前，不能断言这些值已经被截断。

Phase 4.1 的正常状态统计保留这些 clean 边界候选 MPC，没有人为删除或截断。若后续获得 Doppler 估计器的搜索范围，应重新标记边界状态并重复敏感性分析。

Phase 4.2 进入窄带信道重建前，需要先确认 `alpha` 的时间相位参考，以及 `nu` 是否为已受搜索边界限制的估计值。届时应把 `model_reconstructed` 与本阶段的 `measured_MPC_derived` 输出严格分开。
