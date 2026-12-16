# Phase 4.4：频率相关性与 Coherence Bandwidth 分析

> [审查 01 补充](issue_01_delay_reference.md)　时延零点未确认。单个 Snapshot 内的公共时移不改变频率相关模值或 Bc50。不同 Snapshot 的时移若不同，先平均复相关再取模的结果可能改变。逐径误差不受该结论保护。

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

Theory PDF 第 217–219 页（印刷 201–203）给出 PDP 的傅里叶关系、频率相关近零的描述和一般近似 Bc≈k/στ。k 取决于 PDP 形状及定义。课件没有指定通用 0.2，也没有指定唯一的 0.5 判据。0.2 来自本项目 phase4_4_main 的 1/5 配置，仅为工程参考；未建立它与本数据首次过 0.5 的等价关系。

## 4. 场景级结果

### 4.1 基于 RMS Delay Spread 的近似参考

| Scenario | RMS Delay Spread 中位数 (μs) | IQR (μs) | (1/(5sigma_τ)) 中位数 (MHz) | IQR (MHz) |
|---|---:|---|---:|---|
| Scenario I | 0.11943 | 0.06276–0.15646 | 1.67466 | 1.27839–3.18695 |
| Scenario II | 0.04657 | 0.03295–0.07223 | 4.29417 | 2.76902–6.07063 |

按照 RMS Delay Spread 的近似关系，Scenario II 的 RMS Delay Spread 更小，因此对应的近似 Coherence Bandwidth 更大。这个结果符合 (B_c) 与 (sigma_τ) 反比的理论趋势。

### 4.2 相关函数首次达到 0.5 的结果

| Scenario | 相关模值 ≤0.5 的 Snapshot | 未达到阈值的 Snapshot | 仅已解析 Snapshot 的 Bc 中位数 (MHz) | Q1–Q3 (MHz) |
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

Theory PDF 第 247–250 页与本项目带宽口径如下：

| 对象 | 已知内容与限制 |
|---|---|
| OFDM/FBMC 帧 | 600 个已用子载波，间隔 15 kHz，有效占用 9 MHz；这是帧配置 |
| 当前 MAT 的估计有效带宽 | 未确认。仅凭 SAGE 标记不能确定估计所用信号、有效频段或校准范围 |
| PDP 推导的相关函数 | 0–50 MHz 是数值求值区间。38.7457 MHz 是模型交点，不是实测扫频点 |
| 目标业务带宽 B | 未指定。只能使用上面的条件判断，不能直接代入帧带宽给场景分类 |

## 7. 验证结果

审查 03–04 修订后在 MATLAB R2026b 运行 phase4_4_main 和 [phase4_4_bandwidth_test](../src/phase4_4_bandwidth_test.m)。140 行的 RuleOfThumb_k 均为无量纲 0.2，近似值 RuleOfThumbBc50_Hz 与 RuleOfThumbBc50_MHz 分列。Hz 乘以 RMS 时延扩展秒数与 0.2 最大相差 2.78×10⁻¹⁷。CSV、两个分场景 MAT 和合并 MAT 一致。除修订字段外，原逐行数据和场景汇总不变。严格带宽 138 行仍为 NaN。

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
6. 本阶段没有绝对功率标定，目标业务带宽与估计有效带宽待确认。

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
- [Scenario I #40](../results/figures/phase4_4/scenario_i__25_m_frequency_correlation.png) 和 [Scenario II #13](../results/figures/phase4_4/scenario_ii__90_m_frequency_correlation.png) 选取 RMS 时延扩展最接近本场景中位数的原始编号，另画两种场景平均曲线。交点只从各 Snapshot 自身的相关模值提取；
- [严格 Bc50 逐点图](../results/figures/phase4_4/coherence_bandwidth_distribution.png) 标注两个交点和未解析数。旧对数分箱因末端舍入漏掉 #56。20.9662 MHz 仅为两个交点的中位数，不再画作场景参考线；
- RMS Delay Spread 与相关函数 Bc 的关系图。

## 10. 本阶段结论

RMS Delay Spread 的近似结果显示，Scenario I 的典型延迟扩展更大，对应的近似 Coherence Bandwidth 更小；Scenario II 的近似 Coherence Bandwidth 更大。但在严格的 Snapshot 级 |ρ|≤0.5 操作性定义下，Scenario I 只有 2 个 Snapshot 在 50 MHz 内达到阈值，Scenario II 没有 Snapshot 达到阈值。因此，当前数据支持“RMS Delay Spread 与近似 Coherence Bandwidth 呈反比”的趋势性结论，但不支持把两个场景都概括为具有一个稳定、唯一的严格 Bc50 数值。

Flat Fading 或 Frequency-Selective Fading 必须结合具体通信信号带宽与所采用的 Bc 定义判断。本阶段不对 Group 5 的实际信道作无条件分类，也不进入 Phase 5 模型整合。
