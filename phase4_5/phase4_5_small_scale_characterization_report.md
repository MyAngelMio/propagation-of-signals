# Phase 4.5：小尺度传播特性综合分析

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
分析对象：Scenario I（25 m，83 个 Snapshot）和 Scenario II（90 m，57 个 Snapshot）

## 1. 阶段定位

本阶段只整合 Phase 4.1–4.4 的正式结果，不重新实现 PDP、Doppler Spectrum、包络分布拟合、ACF 或频率相关函数计算。原始 MAT 文件以及 Phase 1–4.4 的结果均未修改。

每个 Snapshot 的 15 条 MPC 作为同一个信道实现的路径组成部分。它们没有被当作 15 个独立的小尺度衰落样本。

## 2. 统一结果摘要

| 参数 | Scenario I | Scenario II | 单位 | 统计口径 | 性质 |
|---|---:|---:|---|---|---|
| 最佳包络分布 | Rician | Rician | - | Scenario 内 83/57 个 Snapshot 拟合比较 | 模型估计 |
| Rician K-factor | 8.5114 | 5.8381 | 线性比值 | MLE | 模型估计 |
| Rician K-factor | 9.30 | 7.66 | dB | `10 log10(K)` | 模型估计 |
| RMS Delay Spread | 0.11943（0.06276–0.15646） | 0.04657（0.03295–0.07223） | μs | 中位数（Q1–Q3） | 实测 MPC 派生 |
| Mean Delay | 1.11028（0.64602–1.56874） | 0.62017（0.33876–0.89590） | μs | 中位数（Q1–Q3） | 实测 MPC 派生 |
| Snapshot 等权平均 Doppler Mean | 49.1458 | -38.7313 | Hz | Snapshot 等权平均 | 实测 MPC 派生 |
| Snapshot Doppler Mean 中位数 | 51.0651（50.0174–51.8752） | −42.4439（−43.6674–−37.3193） | Hz | 中位数（Q1–Q3） | 实测 MPC 派生 |
| Snapshot 内 Doppler Spread 均值 | 3.5083 | 1.9557 | Hz | 各行 RMS 算术平均 | 实测 MPC 派生 |
| Snapshot 内 Doppler Spread 中位数 | 3.0590（2.3915–4.2612） | 1.6220（1.2028–2.4519） | Hz | 中位数（Q1–Q3） | 实测 MPC 派生 |
| 全 MPC 功率加权 Doppler Spread | 4.0608 | 10.0486 | Hz | 全部 MPC 统一功率加权 | 实测 MPC 派生 |
| 模型化 ACF 模值（5 ms） | 0.9722 | 0.9685 | - | Snapshot 等权平均 ACF | MPC 参数模型推导 |
| 模型化 ACF 模值（10 ms） | 0.9160 | 0.8865 | - | Snapshot 等权平均 ACF | MPC 参数模型推导 |
| 模型化 ACF 模值（20 ms） | 0.8484 | 0.6822 | - | Snapshot 等权平均 ACF | MPC 参数模型推导 |
| 近似 Coherence Bandwidth | 1.67466（1.27839–3.18695） | 4.29417（2.76902–6.07063） | MHz | `0.2/σ_τ` 的中位数（Q1–Q3） | 理论近似 |
| 严格 Bc50 解析数 | 2/83 | 0/57 | Snapshot | 首次 `abs(ρ(Δf))≤0.5`，0–50 MHz | MPC-PDP 模型推导 |
| Coherence Time | 未估计 | 未估计 | s | 当前无唯一操作性 ACF 阈值 | 待定 |

完整参数表见 `tables/phase4_5_small_scale_parameter_summary.csv`，机器可读的场景对比见 `tables/phase4_5_scenario_comparison.csv`。

逐行统计分别提供 Mean、Median、Q1、Q3、IQR。升序排列后在位置 1+(N−1)p 线性插值，IQR = Q3−Q1，括号内给出两端点。严格带宽仅统计已解析子集，空集不填值。分布标签从 [Phase 4.2 审核记录](../src/envelope_review.csv) 读取，若全样本的 AIC、BIC、KS 或自助法结果与审核依据冲突，程序中止，需重新审查。

## 3. 衰落幅度分布

两个场景的归一化 Snapshot 级信道包络均由 Rician 分布获得最佳综合拟合。Scenario I 的 `K=8.5114`（9.30 dB），Scenario II 的 `K=5.8381`（7.66 dB）。因此，在当前数据和 Phase 4.2 的大尺度归一化假设下，Scenario I 的拟合确定性分量与散射分量功率比更高，Scenario II 的相对散射成分更强。

该结论来自有限 Snapshot 样本的分布拟合。Rician 拟合中的确定性分量不等同于已经确认的几何 LOS 路径，不能仅凭 Rician 拟合断言主导分量一定是 LOS。Phase 4.2 的 AIC、BIC、KS 统计量和参数自助法 KS p 值共同支持 Rician，而不是只依据一个拟合指标。

## 4. 多径时延与频率选择性

Scenario I 的 RMS Delay Spread 中位数约为 `0.11943 μs`，明显高于 Scenario II 的 `0.04657 μs`。这表示 Scenario I 的功率加权多径时延结构更分散，频率选择性倾向更明显。

相应地，RMS 时延扩展近似给出的 Coherence Bandwidth 为 Scenario I 的 `1.675 MHz` 和 Scenario II 的 `4.294 MHz`。这两个数采用 `B_c≈0.2/σ_τ`，属于理论工程近似，不是直接扫频测得的带宽。

严格的模型化频率相关函数判据 `|ρ|≤0.5` 只有 Scenario I 的 2/83 个 Snapshot 在 0–50 MHz 内解析成功，Scenario II 为 0/57。解析数量过少，不能把严格 Bc50 的有限结果当作稳定的场景总体估计；未解析样本没有被外推。

如果实际通信带宽 `B << Bc`，可以采用 Flat Fading 近似；如果 `B >> Bc`，则可能表现为 Frequency-Selective Fading。当前没有给出实际通信信号带宽，因此不对两个场景作无条件分类。

## 5. Doppler 与时间相关性

Scenario I 的 Doppler 能量主要集中在正频率约 `+50 Hz` 附近，Scenario II 主要集中在负频率约 `-40 Hz` 附近。该符号差异可能受到飞行方向、传播几何和场景路线影响，不能只归因于 UAV 高度。

需要严格区分两种 Doppler Spread：

1. Snapshot 内部 RMS Spread 的等权平均为 Scenario I `3.5083 Hz`、Scenario II `1.9557 Hz`。这描述典型 Snapshot 内部的局部多径 Doppler 展宽。
2. 全功率混合谱 RMS 为 I 4.0608、II 10.0486 Hz，位置间中心变化占方差的 34.54% 和 95.34%。等权混合谱 RMS 为 7.9530、8.1716 Hz。

因此，不能把 Scenario II 较大的全局 Spread 直接解释为其每个局部 Snapshot 的多径 Doppler 展宽更大。按 Snapshot 内部统计，Scenario II 反而具有更小的典型局部 Spread。

Phase 4.3 按非相关散射假设推导模型 ACF。20 ms 时，等权复平均模为 I 0.8484、II 0.6822，逐行取模再平均为 0.9787、0.9929。位置间中心频移不同可造成复平均抵消，不能用全功率谱宽解释等权复平均，也不能认定 II 局部衰落更快。这些不是连续时间实测结果。

## 6. Coherence Time 状态

课件第 205–206 页将 Coherence Time 定义为 ACF 近似非零的时间间隔范围，并给出 Doppler Spread 与 Coherence Time 的互反关系。这个定义本身没有指定唯一的数值阈值。

Phase 4.3 已生成 0–100 ms 的模型化 ACF，但当前没有预先确定的 ACF 模值阈值，也没有足够密集的连续时间复信道序列。因此，本阶段不把某个任意交点称为 Coherence Time，也不报告外推的 `T_c` 数值。Coherence Time 保持“待定”，留待有明确操作性定义或更密集时间测量后再估计。

## 7. 可供最终模型使用的参数

当前数据支持一个“测量驱动、参数化、有限适用范围”的小尺度模型框架：

\[
h(t,\tau)=\sum_{l=1}^{L}a_l(t)\delta(\tau-\tau_l).
\]

可以使用以下已有结果作为模型参数来源：

- `L=15` 作为本数据集每个 Snapshot 的 MPC 数量参考，或在模型扩展时使用测量得到的离散路径结构；
- `τ_l` 使用测量 MPC 时延及其分布，Scenario I 的 RMS 时延扩展大于 Scenario II；
- 路径包络可使用 Rician 作为当前两个场景的优先候选分布，K-factor 分别为 8.5114 和 5.8381；
- 时间变化可用测量 Doppler 的功率加权统计描述，Scenario I 以正 Doppler 为主，Scenario II 以负 Doppler 为主；
- 在非相关散射假设下，可使用 Phase 4.3 的模型化 ACF 描述由 Doppler 结构诱导的时间相关性；
- 频率选择性可用 RMS Delay Spread 和 `B_c≈0.2/σ_τ` 的近似参数化，严格 Bc50 只能作为少数已解析 Snapshot 的辅助结果。

当前数据不支持直接构造所有参数的联合概率分布，也不支持假设路径增益、时延、Doppler 和 K-factor 彼此独立。完整随机信道生成器留待后续模型整合阶段。

## 8. 适用条件与限制

- 样本量为 83 和 57 个 Snapshot，适合初步场景比较，但不适合给出很窄的总体参数置信区间。
- Snapshot 沿飞行轨迹稀疏采样，样本可能存在空间相关性，不能简单视为完全独立随机样本。
- 没有绝对功率标定，因此包络归一化和功率结果不应解释为绝对接收功率或绝对信道增益。
- 不同 Snapshot 之间的复数相位连续性没有得到保证，Phase 4.2 的窄带响应是每个 Snapshot 的局部重建样本。
- Phase 4.3 ACF 和 Phase 4.4 频率相关性是基于 MPC 参数的模型推导结果，不是连续时间或直接扫频的经验相关函数。
- 严格 Bc50 存在大量未解析样本，不能用近似 Bc 替代严格定义下的结果。
- 两个场景除 UAV 高度外还可能存在飞行方向、传播几何、环境结构和采样路线差异，不能把所有差异归因于高度。

## 9. 验证与输出

MATLAB R2026b 运行通过，检查了：

- Phase 4.1 输入包含 140 个 clean Snapshot，且每个 Snapshot 有 15 条 MPC；
- Scenario I/II 分别为 83/57 个 Snapshot；
- Phase 4.2、4.3、4.4 的场景标识和汇总行一致；
- 既有结果中的 K-factor、Doppler、RMS Delay Spread 和 Coherence Bandwidth 数值被一致读取；
- 没有修改前面阶段的 MAT、CSV 或图表文件。

输出目录：`phase4_5/`。

- `phase4_5_main.m`：`src/phase4_5_main.m`；
- `tables/phase4_5_small_scale_parameter_summary.csv`；
- `tables/phase4_5_scenario_comparison.csv`；
- `figures/phase4_5_core_parameter_comparison.png`；
- `phase4_5_integrated_results.mat`；
- `phase4_5_small_scale_model_framework.md`。

Phase 4 至此完成。本阶段没有开始 Phase 5，也没有增加新的传播指标。
