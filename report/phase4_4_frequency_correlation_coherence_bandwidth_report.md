# Phase 4.4：频率相关性与 Coherence Bandwidth 分析

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
分析来源：Phase 4.1 PDP 与 Phase 2 RMS Delay Spread  
本阶段状态：已完成，等待审查

## 1. 分析范围与数据边界

本阶段研究由实测 MPC 参数推导的频率相关性和 Coherence Bandwidth，不进行新的 Doppler 或时间 ACF 分析，也不使用实际频率扫描数据。计算使用：

| Scenario | UAV 高度 | Clean Snapshot | MPC/Snapshot |
|---|---:|---:|---:|
| Scenario I | 25 m | 83 | 15 |
| Scenario II | 90 m | 57 | 15 |

原始 MAT 文件和 Phase 1–4.3 输出均未修改。每个 Snapshot 的 15 条 MPC 共同构造一个频率相关函数，不被当作 15 个独立 Snapshot 样本。

## 2. 频率相关函数

在非相关散射假设下，利用 PDP 的 Fourier 变换关系构造：

\[
\rho_i(\Delta f)=
\frac{\sum_{l=1}^{15}|\alpha_{i,l}|^2
e^{-j2\pi\Delta f\tau_{i,l}}}
{\sum_{l=1}^{15}|\alpha_{i,l}|^2}.
\]

其中 `tau` 原始单位为 μs，代码在指数计算前严格转换为秒：

\[
\tau_{i,l}[s]=\tau_{i,l}[\mu s]\times10^{-6}.
\]

路径功率和时延复用 Phase 4.1 PDP 记录，并与 clean MPC 的 |alpha|² 和原始时延进行一致性检查。频率间隔网格为：

- Δf = 0–50 MHz；
- 网格步长 = 10 kHz；
- 每个 Snapshot 单独计算复数 ρ_i、实部、虚部和模值。

因此，本阶段的频率相关函数是 **由实测 MPC PDP 推导的模型化结果**，不是由直接测量得到的多频率信道响应样本计算的经验相关函数。

## 3. Coherence Bandwidth 定义

### 3.1 频率相关函数操作性定义

本项目采用以下操作性定义：

\[
B_{c,50,i}=\min\{\Delta f>0:|\rho_i(\Delta f)|\le0.5\}.
\]

0.5 是本项目的计算判据，不是课件规定的唯一标准。代码寻找第一个达到阈值的正频率，并对相邻网格点做线性插值。如果 50 MHz 内没有达到阈值，则记录为 `NaN` 并标记 `CorrelationThresholdReached=false`，不进行外推。

### 3.2 RMS Delay Spread 近似

同时保留课件形式：

\[
B_c\approx\frac{k}{\sigma_\tau}.
\]

为了提供与 0.5 相关性判据相对应的工程参考，本阶段使用常见的 50% 相关近似 (B_c\approx1/(5\sigma_\tau))，即 (k=0.2)。这个 (k) 只是规则近似，实际数值会受 PDP 形状和 Coherence Bandwidth 定义影响，不能与频率相关函数首次过阈值的结果直接混为一谈。

## 4. 场景级结果

### 4.1 基于 RMS Delay Spread 的近似参考

| Scenario | RMS Delay Spread 中位数 (μs) | IQR (μs) | (1/(5sigma_τ)) 中位数 (MHz) | IQR (MHz) |
|---|---:|---|---:|---|
| Scenario I | 0.11943 | 0.06276–0.15646 | 1.67466 | 1.27839–3.18695 |
| Scenario II | 0.04657 | 0.03295–0.07223 | 4.29417 | 2.76902–6.07063 |

按照 RMS Delay Spread 的近似关系，Scenario II 的 RMS Delay Spread 更小，因此对应的近似 Coherence Bandwidth 更大。这个结果符合 (B_c) 与 (sigma_τ) 反比的理论趋势。

### 4.2 相关函数首次达到 0.5 的结果

| Scenario | 达到 |ρ|≤0.5 的 Snapshot | 未达到阈值的 Snapshot | 已解析 Snapshot 的 Bc 中位数 (MHz) | Q1–Q3 (MHz) |
|---|---:|---:|---:|---|
| Scenario I | 2 / 83 | 81 | 20.9662 | 12.0765–29.8559 |
| Scenario II | 0 / 57 | 57 | 不可估计 | 不可估计 |

Scenario I 中达到阈值的两个 Snapshot 为：

| Snapshot | RMS Delay Spread (μs) | (1/(5sigma_τ)) (MHz) | 相关函数 Bc50 (MHz) |
|---:|---:|---:|---:|
| 56 | 0.12318 | 1.62362 | 38.74565 |
| 82 | 0.07683 | 2.60300 | 3.18673 |

Scenario II 的所有 57 个 Snapshot 在 0–50 MHz 频率范围内都没有达到 |ρ|≤0.5，因此不能从当前有限频率计算范围内给出该定义下的 Snapshot Bc 数值。这里不能用 (1/(5sigma_τ)) 的近似值替代实际相关函数定义下的 Bc。

## 5. 频率相关性曲线的观察

- 两个场景的 Snapshot 等权平均复数相关函数在较小频率间隔处下降明显，但其后存在由离散 PDP 和不同 Snapshot 相位叠加产生的振荡。
- `MagnitudeOfMeanComplexCorrelation` 表示先对复数 ρ_i 做 Snapshot 等权平均，再取模；`MeanSnapshotMagnitude` 表示先对每个 Snapshot 取模，再等权平均。两者不同，代码和图表同时保留。
- 场景平均复数相关函数可能因为不同 Snapshot 的相位抵消而下降，即使大多数单个 Snapshot 的 |ρ_i| 仍然较高。因此，不能把场景平均曲线的交点直接当作每个 Snapshot 的 Coherence Bandwidth。
- Scenario II 的单个 Snapshot 相关函数在当前 50 MHz 范围内普遍没有达到 0.5，说明其 PDP 结构或主导路径使该操作性阈值无法在本计算范围内稳定定义。

## 6. Flat Fading 与 Frequency-Selective Fading 的条件判断

课件中的判断条件为：

- 当通信信号带宽 (B\ll B_c) 时，信号带宽内的频率响应高度相关，可近似为 Flat Fading。
- 当 (B\gg B_c) 时，不同频率分量经历明显不同的衰落，可表现为 Frequency-Selective Fading。
- 当 (B) 与 (B_c) 同量级时，属于过渡区域，不能用简单二分判断。

本项目没有提供实际通信信号带宽 (B)，因此不能断言 Group 5 测量信道一定是 Flat Fading 或 Frequency-Selective Fading。实际系统设计时，应将通信信号带宽与目标场景、目标 Snapshot 或保守的 Bc 参考值比较。还必须先明确采用的是 RMS Delay Spread 近似定义，还是频率相关函数阈值定义。

## 7. 验证结果

两个 Scenario 均通过完整性验证：

- clean 标记、异常标记和 15 MPC/Snapshot 检查通过；
- Phase 4.1 PDP 路径功率与 |alpha|² 最大误差约 (4.76\times10^{-21})；
- Phase 4.1 时延与 clean MPC 时延最大误差约 (5.33\times10^{-15}) μs；
- 基于 PDP 独立计算的 Mean Delay 最大一致性误差约 (8.88\times10^{-15}) μs；
- RMS Delay Spread 最大一致性误差约 (1.08\times10^{-15}) μs；
- 所有 Snapshot 的 ρ_i(0) 与 1 的最大误差约 (4.44\times10^{-16})；
- 所有频率相关结果均为有限值；
- 未达到阈值的 Snapshot 被标记为未解析，没有外推或伪造 Bc；
- 两个 Scenario 的 `ValidationPassed` 均为 1。

## 8. 数据限制

1. 当前频率相关函数来自离散 MPC PDP，不是直接测量频率响应的经验相关性。
2. 频率网格上限为 50 MHz。超过该范围仍未达到阈值的 Snapshot 只能报告为当前范围内未解析。
3. Scenario I 的相关函数 Bc50 只有 2 个有效 Snapshot，不能把其中位数视为稳定的场景总体估计。
4. Scenario II 在当前频率范围内没有有效的相关函数 Bc50，因此只能报告 RMS Delay Spread 近似参考值，不能报告该操作性定义下的实测式 Bc 中位数。
5. (1/(5sigma_τ)) 的系数是工程近似，不应与 0.5 阈值首次交点的数值直接比较或互相替代。
6. 本阶段未引入绝对功率标定，也没有获得实际通信信号带宽，因此 Flat/Frequency-Selective 只能条件性判断。

## 9. 输出文件

### MATLAB 程序

- [`src/phase4_4_main.m`](../src/phase4_4_main.m)：Phase 4.4 主程序、输出和图表生成。
- [`src/computeFrequencyCorrelationScenario.m`](../src/computeFrequencyCorrelationScenario.m)：频率相关函数、Snapshot Bc、单位转换和验证计算。

### 表格和 MAT 结果

- [`data/processed/phase4_4_frequency_correlation_coherence_bandwidth.mat`](../data/processed/phase4_4_frequency_correlation_coherence_bandwidth.mat)：完整 MAT 结果。
- [`results/tables/phase4_4_snapshot_coherence_bandwidth.csv`](../results/tables/phase4_4_snapshot_coherence_bandwidth.csv)：Snapshot 级 RMS Delay Spread、两种 Bc 结果和阈值状态。
- [`results/tables/phase4_4_snapshot_frequency_correlation.csv`](../results/tables/phase4_4_snapshot_frequency_correlation.csv)：Snapshot 级复数频率相关函数。
- [`results/tables/phase4_4_scene_frequency_correlation.csv`](../results/tables/phase4_4_scene_frequency_correlation.csv)：场景级 Snapshot 等权相关函数汇总。
- [`results/tables/phase4_4_coherence_bandwidth_summary.csv`](../results/tables/phase4_4_coherence_bandwidth_summary.csv)：两个场景的中位数、四分位距和未解析计数。
- [`results/tables/phase4_4_validation_summary.csv`](../results/tables/phase4_4_validation_summary.csv)：MATLAB 运行验证记录。

### 图表

图表位于 [`results/figures/phase4_4`](../results/figures/phase4_4/)：

- 两个场景的频率相关函数对比图；
- 各场景的典型/平均频率相关曲线；
- Snapshot Coherence Bandwidth 分布图；
- RMS Delay Spread 与相关函数 Bc 的关系图。

## 10. 本阶段结论

RMS Delay Spread 的近似结果显示，Scenario I 的典型延迟扩展更大，对应的近似 Coherence Bandwidth 更小；Scenario II 的近似 Coherence Bandwidth 更大。但在严格的 Snapshot 级 |ρ|≤0.5 操作性定义下，Scenario I 只有 2 个 Snapshot 在 50 MHz 内达到阈值，Scenario II 没有 Snapshot 达到阈值。因此，当前数据支持“RMS Delay Spread 与近似 Coherence Bandwidth 呈反比”的趋势性结论，但不支持把两个场景都概括为具有一个稳定、唯一的严格 Bc50 数值。

Flat Fading 或 Frequency-Selective Fading 必须结合具体通信信号带宽与所采用的 Bc 定义判断。本阶段不对 Group 5 的实际信道作无条件分类，也不进入 Phase 5 模型整合。
