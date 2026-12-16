# Phase 4.3：Doppler 特性与时间相关性分析

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
数据来源：实测 MPC 的 `alpha` 和 `nu` 直接派生  
本阶段状态：已完成，等待审查

## 1. 分析范围

本阶段使用 clean dataset，对 Doppler 频移的功率加权分布和由 Doppler 谱推导的模型化时间自相关函数进行分析。没有使用 Snapshot 时间戳进行 FFT，也没有将 1–2 秒间隔的测量采样当作几十 Hz Doppler 频谱的时间采样。

| Scenario | UAV 高度 | Clean Snapshot | MPC/Snapshot | MPC 总记录 |
|---|---:|---:|---:|---:|
| Scenario I | 25 m | 83 | 15 | 1245 |
| Scenario II | 90 m | 57 | 15 | 855 |
| 合计 | -- | 140 | 15 | 2100 |

每个 Snapshot 的 15 条 MPC 共同组成该 Snapshot 的 Doppler 谱和 ACF。它们不是 15 个独立 Snapshot 样本。原始 MAT 文件以及 Phase 1–4.2 的输出没有修改。

## 2. Doppler Spectrum 的定义

对第 (i) 个 Snapshot 的第 (l) 条 MPC，路径功率定义为：

\[
P_{i,l}=|\alpha_{i,l}|^2.
\]

在 MPC 离散表示下，Snapshot 级 Doppler 功率谱为：

\[
S_i(\nu)=\sum_{l=1}^{15}P_{i,l}\delta(\nu-\nu_{i,l}).
\]

归一化谱为：

\[
\widetilde S_i(\nu)=
\frac{S_i(\nu)}{\sum_lP_{i,l}}.
\]

使用 (P_{i,l}) 作为权重，是因为 `alpha` 的模平方表示该 MPC 的相对功率贡献。功率较大的 MPC 对场景 Doppler 能量分布和 ACF 的贡献应更大。这里的功率仍是相对信道量，不是绝对接收功率。

由于数据是离散 MPC 线谱，本阶段使用固定 2 Hz 直方图分箱将离散谱显示为连续曲线。分箱边界为 (-80) Hz 到 (+80) Hz，分箱宽度为 2 Hz。没有使用 KDE，因此没有额外的核函数带宽或平滑参数。原始 MPC 频移和每条路径的功率仍保存在明细表中。

## 3. 两种场景级汇总方式

### 3.1 Snapshot 等权平均

先对每个 Snapshot 归一化，再对 Snapshot 等权平均：

\[
\widetilde S_{\mathrm{eq}}(\nu)=
\frac{1}{N}\sum_{i=1}^{N}\widetilde S_i(\nu).
\]

这种方法回答的是“一个典型 Snapshot 的 Doppler 能量分布是什么样”，不会让少数高功率 Snapshot 完全主导场景统计。

### 3.2 全 MPC 功率加权汇总

将所有 clean MPC 的功率统一汇总：

\[
\widetilde S_{\mathrm{global}}(\nu)=
\frac{\sum_i S_i(\nu)}{\sum_i\sum_lP_{i,l}}.
\]

这种方法回答的是“整个测量数据集的总 Doppler 能量集中在哪里”，但高功率 Snapshot 会获得更大权重。两种结果都保留，避免把一个汇总定义误认为唯一的场景统计。

## 4. Doppler 统计结果

### 4.1 场景汇总

| Scenario | Snapshot 等权 Mean (Hz) | 全 MPC 加权 Mean (Hz) | Snapshot 等权 Spread (Hz) | 全 MPC 加权 Spread (Hz) | Snapshot 等权 5–95% 能量范围 (Hz) | 全 MPC 加权 5–95% 能量范围 (Hz) |
|---|---:|---:|---:|---:|---|---|
| Scenario I | 49.1458 | 49.3752 | 3.5083 | 4.0608 | 33 至 53 | 47 至 53 |
| Scenario II | -38.7313 | -32.6847 | 1.9557 | 10.0486 | -45 至 -19 | -45 至 -17 |

这里的 Spread 是功率加权 RMS Doppler spread。Mean 和 Spread 的 Snapshot 级数值直接复用 Phase 4.1 表，并在本阶段用原始 `alpha` 和 `nu` 独立复算验证。最大 Mean 一致性误差为 (4.97\times10^{-14}) Hz，最大 Spread 一致性误差为 (5.33\times10^{-15}) Hz。

### 4.2 物理观察

- Scenario I 的主峰约 +50 Hz。行内 RMS 的算术平均为 3.5083 Hz，等权混合谱与全功率混合谱的 RMS 分别为 7.9530、4.0608 Hz，主峰相近不代表谱宽相同。
- Scenario II 的主峰约 −40 Hz。上述三项依次为 1.9557、8.1716、10.0486 Hz。
- 两场景的等权与功率加权混合谱不同；不能由全功率谱宽推断单个位置的多径扩展。
- 两个场景的 Doppler 主导符号相反，可能与飞行方向、传播几何和场景路径结构有关。当前数据不足以只根据 UAV 高度解释这一差异。

## 5. 由 Doppler Spectrum 推导时间 ACF

在非相关散射假设下，不同 MPC 的复包络贡献在二阶统计意义上互不相关，因此功率谱可以直接作为自相关函数的权重。对第 (i) 个 Snapshot：

\[
R_i(\Delta t)=
\sum_{l=1}^{15}P_{i,l}e^{j2\pi\nu_{i,l}\Delta t}.
\]

归一化 ACF 为：

\[
\rho_i(\Delta t)=
\frac{R_i(\Delta t)}{R_i(0)}
=
\frac{\sum_lP_{i,l}e^{j2\pi\nu_{i,l}\Delta t}}
{\sum_lP_{i,l}}.
\]

这就是离散 Doppler 谱与时间相关函数之间的 Fourier 变换关系。代码对每个 Snapshot 单独计算 ρ_i，然后提供：

1. Snapshot 等权平均 ACF；
2. 所有 clean MPC 的全局功率加权 ACF；
3. 一个 Doppler spread 接近场景中位数的代表性 Snapshot ACF。

ACF 使用局部时间间隔 (Δt)，计算范围为 0–100 ms，步长为 0.05 ms。这个 (Δt) 是信道模型中的局部时间变量，不是测量文件的 `Time_s` 时间戳。

### 5.1 ACF 结果

下表为 Snapshot 等权平均 ACF 在几个局部时间间隔处的结果：

| Scenario | ρ real (5 ms) | ρ imag (5 ms) | abs(ρ) (5 ms) | ρ real (10 ms) | ρ imag (10 ms) | abs(ρ) (10 ms) | ρ real (20 ms) | ρ imag (20 ms) | abs(ρ) (20 ms) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Scenario I | 0.0171 | 0.9721 | 0.9722 | -0.9160 | -0.0039 | 0.9160 | 0.8392 | 0.1245 | 0.8484 |
| Scenario II | 0.3309 | -0.9102 | 0.9685 | -0.6952 | -0.5500 | 0.8865 | 0.2961 | 0.6146 | 0.6822 |

设第 i 行的中心频移和 RMS 为 μᵢ、σᵢ，归一化行权重为 qᵢ。混合谱方差 = Σqᵢσᵢ² + Σqᵢ(μᵢ−Σqⱼμⱼ)²。前项为行内方差的加权平均，后项为位置间中心变化。等权谱采用 1/N；全功率谱采用行总功率占比。每种谱只对应同权重的复 ACF。以下为 20 ms 模型值：

| 场景 / 权重 | 位置间方差占比 | 先平均复数再取模 | 先取模再平均 |
|---|---:|---:|---:|
| I 等权 | 75.92% | 0.8484 | 0.9787 |
| II 等权 | 92.18% | 0.6822 | 0.9929 |
| I 全功率 | 34.54% | 0.9527 | 0.9859 |
| II 全功率 | 95.34% | 0.3857 | 0.9938 |

II 等权复平均模较小，但逐行平均模反而较大。中心频移差异能造成相位抵消。Theory PDF 第 221 页用谱支撑边界定义 Doppler spread，本项目表格采用功率加权 RMS 中心矩，两者不互换。第 246 页显示 25 m 为返程、90 m 为去程，不能把符号差异单独归因于高度。

### 5.2 ACF 的性质边界

这里的 ACF 是根据测量得到的 MPC Doppler 参数推导的模型化时间相关函数。它不是从连续时间复信道序列直接计算的经验 ACF，原因是当前数据没有提供足够密集的连续时间复信道采样。`Time_s` 只用于保留测量 Snapshot 的位置和时间元数据，没有被用来估计几十 Hz 的 Doppler 周期性。

因此，当前 ACF 可以用于研究“给定测量 Doppler 结构时，模型预测的时间相关性”，但不能直接证明真实连续时间信道在每一个局部时间间隔都具有相同相关性。

## 6. ±75 Hz 边界候选审查

本阶段保留 clean dataset 中所有 MPC。接近 ±75 Hz 的记录只被标记，并在敏感性分析中临时屏蔽，没有写回 clean dataset，也没有从正式结果中删除。

在 0.5 Hz 阈值下：

| Scenario | 候选 MPC | 候选 Snapshot | 候选功率占比 | 原始全局 Mean (Hz) | 屏蔽后 Mean (Hz) | 原始全局 Spread (Hz) | 屏蔽后 Spread (Hz) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Scenario I | 1 | 1 | 0.004056% | 49.3752 | 49.3741 | 4.0608 | 4.0576 |
| Scenario II | 2 | 2 | 0.011347% | -32.6847 | -32.6801 | 10.0486 | 10.0382 |

候选明细为：

- Scenario I：Snapshot 64，MPC 5，ν = +74.999932 Hz，归一化路径功率约 0.015408。
- Scenario II：Snapshot 15，MPC 5，ν = -74.999932 Hz，归一化路径功率约 0.008446。
- Scenario II：Snapshot 21，MPC 15，ν = +74.954132 Hz，归一化路径功率约 0.0000514。

在 0.5 Hz 屏蔽敏感性中，场景级归一化 Spectrum 最大变化约为 (1.86\times10^{-4})（Scenario I Snapshot 等权）和 (1.48\times10^{-4})（Scenario II Snapshot 等权）；场景级复数 ACF 最大变化约为 (3.20\times10^{-4}) 和 (2.82\times10^{-4})。因此，候选对当前场景汇总结果的影响很小，但仍应保留其待确认的边界状态，不能据此断言 Doppler 估计器一定使用了 ±75 Hz 截断。

## 7. 验证结果

两个 Scenario 均通过：

- clean 标记和 `PotentialOutlier` 检查；
- 每个 Snapshot 恰好 15 条 MPC；
- Phase 4.1 Mean Doppler 和 RMS Doppler spread 的一致性检查；
- 每个 Snapshot 的归一化 Doppler 分箱功率和为 1，最大误差为 (6.66\times10^{-16})；
- 每个 Snapshot 的 ρ_i(0)=1，最大误差为 (4.44\times10^{-16})；
- 功率、频移、谱和 ACF 结果均为有限值；
- 0.5 Hz 边界候选已单独标记，未从 clean 数据删除；
- 两个 Scenario 的 `ValidationPassed` 均为 1。

## 8. 当前数据不能支持的结论

当前数据不支持以下强结论：

1. 不能把本阶段的模型化 ACF 称为连续时间实测 ACF。
2. 不能使用 Snapshot 的秒级测量时间戳直接估计几十 Hz 的 Doppler PSD。
3. 不能仅凭当前两条场景轨迹估计完整、平稳且可外推的 Doppler 统计模型。
4. 不能确认 ±75 Hz 是 Doppler 搜索边界、量化边界还是估计器输出特性。
5. 不能把两个场景的差异单独归因于 UAV 高度，因为飞行方向、路径几何和环境结构也可能影响 Doppler。
6. 本阶段没有正式计算 Coherence Time，也没有把某个 ACF 阈值对应的时间称为相干时间。

## 9. 输出文件

### MATLAB 程序

- [`src/phase4_3_main.m`](../src/phase4_3_main.m)：Phase 4.3 主程序、输出和图表生成。
- [`src/computeDopplerTemporalScenario.m`](../src/computeDopplerTemporalScenario.m)：场景级 Doppler 分箱、ACF、边界敏感性和验证计算。

### 数据与结果表

- [`data/processed/phase4_3_doppler_temporal_correlation.mat`](../data/processed/phase4_3_doppler_temporal_correlation.mat)：完整 MAT 结果。
- [`results/tables/phase4_3_doppler_summary.csv`](../results/tables/phase4_3_doppler_summary.csv)：场景级 Doppler 与 ACF 特征。
- [`results/tables/phase4_3_scene_doppler_spectrum_summary.csv`](../results/tables/phase4_3_scene_doppler_spectrum_summary.csv)：两种场景级 Doppler Spectrum 汇总。
- [`results/tables/phase4_3_snapshot_doppler_binned_spectrum.csv`](../results/tables/phase4_3_snapshot_doppler_binned_spectrum.csv)：Snapshot 级 2 Hz 分箱谱。
- [`results/tables/phase4_3_snapshot_doppler_mpc_records.csv`](../results/tables/phase4_3_snapshot_doppler_mpc_records.csv)：MPC 级频移、功率和边界标记。
- [`results/tables/phase4_3_scene_model_acf.csv`](../results/tables/phase4_3_scene_model_acf.csv)：场景平均、全局加权和代表性 Snapshot ACF。
- [`results/tables/phase4_3_snapshot_model_acf.csv`](../results/tables/phase4_3_snapshot_model_acf.csv)：Snapshot 级模型化 ACF。
- [`results/tables/phase4_3_boundary_sensitivity.csv`](../results/tables/phase4_3_boundary_sensitivity.csv)：保留/临时屏蔽边界候选的敏感性结果。
- [`results/tables/phase4_3_boundary_candidates_0p5Hz.csv`](../results/tables/phase4_3_boundary_candidates_0p5Hz.csv)：0.5 Hz 阈值下的候选明细。
- [`results/tables/phase4_3_validation_summary.csv`](../results/tables/phase4_3_validation_summary.csv)：完整验证记录。

### 图表

图表位于 [`results/figures/phase4_3`](../results/figures/phase4_3/)：

- 原始功率加权 Doppler Spectrum 对比图；
- Snapshot 等权与全 MPC 功率加权的归一化 Spectrum 对比图；
- Snapshot 级归一化 Doppler Spectrum 热图；
- 两个场景的平均 ACF 实部、虚部和模值对比图；
- 每个场景的平均、全局功率加权和代表性 Snapshot ACF 图；
- ±75 Hz 候选保留/临时屏蔽敏感性图。

## 10. 本阶段结论

模型 ACF 按非相关散射假设由 MPC 推导，不是连续时间实测 ACF。II 全功率混合谱较宽，主要来自位置间中心频移变化；局部 RMS 平均值反而较小。不据此推断局部衰落更快，也不报告相干时间。

当前 ±75 Hz 候选的功率占比很小，对场景级 Spectrum 和模型化 ACF 的影响有限，但这些记录仍保留为边界审查事件。Phase 4.3 仅完成 Doppler 特性和模型化时间相关性分析，未进入正式 Coherence Time、Coherence Bandwidth 或 Phase 5 统计信道模型整合。
