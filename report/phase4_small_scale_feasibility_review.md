# Phase 4：小尺度传播特性技术可行性审查

审查日期：2026-12-10  
数据范围：Group 5，Scenario I（25 m）和 Scenario II（90 m）  
审查结论：先完成直接可计算的 PDP、归一化多径特征和描述性 Doppler 统计；窄带分布拟合可以作为有明确假设的探索性分析；真实时间 ACF、Doppler 功率谱、时间-频率 ACF、可靠的相干时间和完整 Delay-Doppler scattering function 目前不能仅凭这两组稀疏 Snapshot 数据可靠获得。

## 1. 审查目的和数据边界

本报告只进行 Phase 4 技术审查，不创建 Phase 4 正式 MATLAB 实现，也不修改 Phase 1--3 的文件。

后续如进入实现，所有正常状态统计均必须通过 `src/loadPhase2CleanDataset.m` 读取 clean dataset：

- Scenario I：25 m，原始 84 个 Snapshot，clean 后 83 个；
- Scenario II：90 m，原始 60 个 Snapshot，clean 后 57 个；
- 每个 Snapshot：15 条 MPC；
- 共 140 个 clean Snapshot；
- Scenario I Snapshot 17，以及 Scenario II Snapshot 16、22、45，不再进入正常状态统计；它们保留在 excluded dataset 中作为独立异常事件记录。

## 2. 实际数据审计结果

Phase 1 的数据结构已经验证，主要字段如下：

| 字段 | 含义 | 单位 | Phase 4 用途 |
|---|---|---:|---|
| `alpha` | MPC 复数幅度系数 | 自然单位 | 复信道重建、路径功率 |
| `doppler_Hz` | MPC Doppler 频移 | Hz | MPC Doppler 描述、模型重建 |
| `delay_us` | MPC 传播时延 | μs | PDP、延迟相关函数、频率响应 |
| `snapshotTime_s` | Snapshot 测量时间戳 | s | 轨迹顺序、稀疏时间分析 |
| `snapshotDistance_m` | UAV 到基站的水平距离 | m | 空间顺序、大尺度归一化 |
| `N` / `numMPC` | 每个 Snapshot 的 MPC 数量 | 条 | 数据结构验证 |

实际审计结果：

| 项目 | Scenario I | Scenario II |
|---|---:|---:|
| 原始 Snapshot 数量 | 84 | 60 |
| clean Snapshot 数量 | 83 | 57 |
| MPC/Snapshot | 15 | 15 |
| 时间范围 | 97.665--184.665 s | 0.665--61.665 s |
| 总观测时长 | 87 s | 61 s |
| 时间间隔范围 | 1--2 s | 1--2 s |
| 1 s 间隔数量 | 79 | 57 |
| 2 s 间隔数量 | 4 | 2 |
| 水平距离范围 | 22.769--515.298 m | 62.148--395.584 m |
| 相邻空间间隔：最小/中位数/最大 | 1.615/5.866/12.087 m | 3.284/5.623/11.762 m |
| `tau` 范围 | 0--5.553 μs | 0.075--5.012 μs |
| `nu` 范围 | -72.828--74.9999 Hz | -74.9999--74.9541 Hz |
| `alpha` | 复数 | 复数 |

因此，数据确实包含重建离散多径信道所需的三类基本 MPC 参数 `alpha`、`tau` 和 `nu`。但它不是连续时间、连续频率采样的原始复信道矩阵，只有每个位置的 15 条 MPC 参数和稀疏 Snapshot 时间戳。

### 2.1 关键采样限制

1. Snapshot 时间间隔主要为 1 s，少数为 2 s，并非严格等间隔。若把它近似为 1 Hz 采样，普通均匀采样 Nyquist 频率只有约 0.5 Hz；这远小于数据中约 ±75 Hz 的 MPC Doppler 频移范围。因此不能直接对 Snapshot 序列做 FFT 并把结果称为真实 Doppler spectrum。
2. 84/60 个原始 Snapshot 不是 84/60 个独立样本。相邻空间点可能存在相关性，实际有效样本量小于记录数；clean 后只有 83/57 个 Snapshot。
3. 空间间隔不规则，约 1.6--12.1 m 或 3.3--11.8 m。空间相关函数需要使用实际距离滞后，不能直接把 Snapshot 序号当作等距空间坐标。
4. `tau` 给出了 MPC 时延位置，但当前 Phase 1 数据中没有单独保存测量带宽、频率采样间隔、频率点数量或原始频域响应。因此可以构造 MPC 离散 PDP 和模型频响，但不能从数据字段本身确认原始 PDP 的延迟分辨率或实测频率响应带宽。

## 3. 根据教授信道表达式重建信道

老师给出的离散多径表达式为

\[
h_i(t,\tau)=\sum_{l=1}^{M}\alpha_{i,l}
e^{j2\pi\nu_{i,l}t}
\delta(\tau-\tau_{i,l}),
\qquad M=15.
\]

这里必须区分两个时间概念：

- `t_i = snapshotTime_s(i)` 是第 `i` 个测量 Snapshot 的外部时间戳；
- 表达式中的 `t` 是用于描述该 Snapshot 周围信道相位随时间变化的局部时间变量。

如果把 `alpha_i,l` 理解为以 Snapshot 为参考时刻的复系数，建议使用局部时间 `u`：

\[
h_i(u,\tau)=\sum_l\alpha_{i,l}
e^{j2\pi\nu_{i,l}u}
\delta(\tau-\tau_{i,l}),
\]

Theory PDF 第 250–251 页列出同步处理及 Snapshot 局部模型。项目约定 alpha 为局部 u=0 的复系数，未额外叠加载波相位。误把测量时间 tᵢ 加到 u 上会给各径引入 exp(j2πνₗtᵢ)；频移不同时相对相位可能改变，进而改变相干包络。只有各径共享同一相位旋转时包络才必然不变。文件绝对相位参考及跨 Snapshot 连续性未确认。

在给定基带频率偏移 `f` 时，离散频率响应可写为

\[
H_i(u,f)=\sum_l\alpha_{i,l}
e^{j2\pi\nu_{i,l}u}
e^{-j2\pi f\tau_{i,l}}.
\]

其中 `tau` 必须先从 μs 转换为 s。若 `f` 表示相对于 2.5 GHz 载波的基带频率偏移，可以用 `f` 构造相对频响；不应在未确认 `alpha` 相位参考的情况下直接把 2.5 GHz 再乘进绝对时延，否则可能重复计入载波相位。

可重建的对象必须标注为 **model-reconstructed channel**。它不是额外的测量数据；只是在 MPC 参数和时间/频率网格假设下生成的模型响应。

### 3.1 相关函数、散射函数和相干参数的定义

这些定义说明了为什么不同分析需要不同的采样数据：

- 归一化时间自相关：
  \[
  R_H(\Delta t)=
  \frac{\mathbb{E}\{H(t)H^*(t+\Delta t)\}}
  {\mathbb{E}\{|H(t)|^2\}}.
  \]
  Doppler 功率谱是该相关函数关于时间滞后的 Fourier transform。没有密集复信道时间序列时，不能由有限的 `nu` 列表直接替代它。
- 频率相关函数：
  \[
  R_H(\Delta f)=
  \frac{\mathbb{E}\{H(f)H^*(f+\Delta f)\}}
  {\mathbb{E}\{|H(f)|^2\}}.
  \]
  相干带宽应先规定相关系数阈值，例如 0.5 或 0.9，再定义相关函数下降到该阈值的频率间隔。因此不同文献中的 `B_c` 数值不能无条件比较。
- 时间-频率相关函数：
  \[
  R_H(\Delta t,\Delta f)=
  \mathbb{E}\{H(t,f)H^*(t+\Delta t,f+\Delta f)\}.
  \]
  这要求同一实验中同时存在规则的时间和频率采样网格。
- 离散 Delay-Doppler 散射描述：
  \[
  S_i(\tau,\nu)=
  \sum_l |\alpha_{i,l}|^2
  \delta(\tau-\tau_{i,l})\delta(\nu-\nu_{i,l}).
  \]
  这是由当前 MPC 参数形成的离散功率点云；只有在足够的时间窗口、统计平均和局部平稳性成立时，才可把窗口平均结果解释为 scattering function。
- 相干时间可以由时间 ACF 的阈值定义，也可以在特定 Doppler 模型下用近似式，例如 `T_c\approx0.423/f_{D,max}`。这类常数依赖模型和阈值，当前数据最多支持模型化估计，不支持直接测量。

窄带分布拟合的比较对象应是 Snapshot 级包络 `R_i=|H_i(f_0)|`。Rayleigh、Rician 和 Nakagami 是关于这个标量包络的候选统计模型，而不是关于 15 条 MPC 的无条件路径级模型。

## 4. 大尺度变化与小尺度衰落的分离

Phase 3 已对 clean 的总多径功率建立了相对对数距离趋势。设 Phase 3 的拟合功率为 `P_LS,dB(d)`，则可定义 Snapshot 级总功率残差：

\[
X_i=P_{i,\mathrm{dB}}-P_{\mathrm{LS,dB}}(d_i).
\]

这可以用于描述大尺度趋势周围的功率波动，但它不等于严格意义上的纯小尺度衰落，因为 Snapshot 间隔较大、空间采样不规则，并且残差仍可能包含局部遮挡、测量环境变化和有限采样影响。

对于重建的窄带复信道，可以在明确假设后进行相对归一化：

\[
H_{i,\mathrm{norm}}(f)=
\frac{H_i(f)}{10^{P_{\mathrm{LS,dB}}(d_i)/20}}.
\]

如果研究相对 PDP，也可以在每个 Snapshot 内使用

\[
\widetilde P_i(\tau_l)=
\frac{|\alpha_{i,l}|^2}{\sum_k|\alpha_{i,k}|^2}.
\]

这会去除 Snapshot 总功率尺度，保留多径时延结构。两种归一化含义不同，不能混用：第一种是相对于 Phase 3 大尺度趋势的信道增益归一化，第二种是 Snapshot 内部的功率归一化。

特别注意：同一个 Snapshot 的 15 条 MPC 是一个信道实现的 15 个组成路径，不是 15 个独立的窄带衰落样本。所有 Rayleigh/Rician/Nakagami 样本应首先构造成每个 Snapshot 一个标量，例如某一频率上的 `H_i(f)`，而不是直接把 15×140 个 `alpha` 幅度混在一起拟合。

## 5. 各项分析的可行性判断

### 5.1 窄带小尺度特性

| 分析项目 | 所需数据 | 建议方法 | 可行性结论 |
|---|---|---|---|
| 信道包络与功率分布 | `alpha`、`tau`，以及选定的频率点 | 先构造每个 Snapshot 的 `H_i(f_0)`，再分析 `\|H_i\|` 和 `\|H_i\|^2` | **需要假设**。`alpha` 本身不是已测窄带包络样本；必须说明频率点和相位参考 |
| Rayleigh 拟合 | Snapshot 级复信道样本 | 对归一化 `\|H_i\|` 做 MLE、CDF/QQ 图和 GOF 检验 | **可做探索性拟合**，但样本只有 83/57，且空间相关；不能预先假设 Rayleigh |
| Rician 拟合 | Snapshot 级复信道样本、LOS/散射假设 | 拟合 Rician 参数并与 Rayleigh、Nakagami 用 AIC/BIC 和 GOF 比较 | **需要假设**；若没有明确 LOS 分量，K-factor 的物理解释有限 |
| Nakagami 拟合 | Snapshot 级包络功率 | 对每个 Snapshot 一个包络样本拟合 `m` 和 `\Omega` | **可做探索性拟合**；要报告置信区间和样本相关性 |
| Rician K-factor | 复信道样本或可靠 LOS 分解 | 若有 LOS 分解，`K=\|\mu\|^2/(2\sigma^2)`；否则只能做分布模型参数估计 | **有限可行**；不能使用 15 条 MPC 直接代替 15 个独立样本 |
| 空间 ACF | 按距离排序的 Snapshot 级 `H_i(f_0)` | 使用实际 `d` 间隔估计空间相关或半变异函数 | **可做探索性分析**；应称为空间相关，不应直接称为时间 ACF |
| 时间 ACF | 均匀且高采样率的复信道时间序列 | `R_H(\Delta t)=E[H(t)H^*(t+\Delta t)]` | **当前不足以可靠计算**；1--2 s 间隔无法解析 ±75 Hz Doppler 引起的快速变化 |
| Doppler 功率谱 | 高频连续复信道时间序列 | 由 ACF FFT 或直接时变信号 FFT 获得 PSD | **当前不足**。可以展示 `nu` 的 MPC 加权直方图，但不能称为 fading Doppler PSD |

### 5.2 宽带小尺度特性

| 分析项目 | 所需数据 | 建议方法 | 可行性结论 |
|---|---|---|---|
| 离散 PDP | `alpha`、`tau` | `P_i(\tau)=\sum_l\|\alpha_{i,l}\|^2\delta(\tau-\tau_{i,l})`；可按明确 bin 汇总 | **可以直接计算**，但这是 MPC-based measured PDP，不是原始采样波形重建的 PDP |
| 归一化 PDP | `alpha`、`tau` | 用 `\|alpha\|^2/P_i`，比较不同距离和场景的时延结构 | **可以直接计算**，适合 Phase 4 的第一步 |
| Delay-Doppler 点云 | `alpha`、`tau`、`nu` | 以 `(\|alpha\|^2, tau, nu)` 形成离散点记录 | **可以直接生成描述性结果**；每个 Snapshot 只有 15 点 |
| Delay-Doppler scattering function | 多次时间观测下的二维统计 | 对 Delay-Doppler 点云做窗口化/加权平均或核平滑 | **需要假设且可靠性有限**；真正的 scattering function 需要时间统计平稳条件 |
| 时间-频率 ACF | 规则的 `H(t,f)` 网格 | 计算二维相关函数并检查 WSSUS 结构 | **当前不足**；没有实测规则时间-频率网格 |
| 相干带宽 | PDP 或时延扩展；最好有实测频响 | 由 PDP 频响相关性计算；也可用 `B_c\approx1/(5\sigma_\tau)` 等经验近似 | **粗略可行**。Phase 2 的 RMS delay spread 可给近似量，但结果依赖相关系数定义；不能冒充直接频响测量 |
| 相干时间 | 时间序列或 Doppler PSD | 由 ACF 衰减或 Doppler spread 估计 | **当前不足以直接可靠计算**；用 `nu` 推算只能是模型估计 |
| 平稳性/非平稳性 | 足够密集的连续观测和多个窗口 | 比较不同距离窗口的功率、PDP、延迟和 Doppler 统计 | **可以做有限的窗口化探索**；不能严格证明时间 WSS 或非平稳性 |

## 6. 对 Doppler 数据的特别判断

`nu` 是每条 MPC 的 Doppler 频移估计，所以它可以支持以下直接或近似直接的 Snapshot 级描述：

\[
\bar\nu_i=\frac{\sum_l|\alpha_{i,l}|^2\nu_{i,l}}
{\sum_l|\alpha_{i,l}|^2},
\]

以及功率加权 Doppler spread：

\[
\sigma_{\nu,i}=\sqrt{
\frac{\sum_l|\alpha_{i,l}|^2(\nu_{i,l}-\bar\nu_i)^2}
{\sum_l|\alpha_{i,l}|^2}}.
\]

这两个量以及 `nu` 的功率加权分布可以作为 Phase 4 的描述性 Doppler 统计。但是它们不是由时间序列 FFT 得到的 Doppler PSD。

若使用教授表达式在局部时间 `u` 上重建

\[
h_i(u,\tau)=\sum_l\alpha_{i,l}e^{j2\pi\nu_{i,l}u}
\delta(\tau-\tau_{i,l}),
\]

则可以生成一段模型信号并计算其频谱。这个结果应单独标为 **model-reconstructed Doppler response**，并且必须说明时间网格、窗口长度、窗函数和 `alpha` 相位参考。它不能被报告为测量数据直接支持的 Doppler spectrum。

## 7. 统计分布拟合的正确边界

如果后续批准窄带分布拟合，建议采用以下层次：

1. 先选择明确的频率偏移 `f_0`，构造每个 Snapshot 一个 `H_i(f_0)`；
2. 使用 Phase 3 对数距离趋势或 Snapshot 总功率做归一化，并记录归一化方法；
3. 只把 clean Snapshot 作为样本，按场景分别拟合；
4. 对 Rayleigh、Rician、Nakagami 同时拟合，不预先指定赢家；
5. 使用经验 CDF、QQ 图、KS/AD 等拟合检验和 AIC/BIC 比较；
6. 报告样本数、空间相关的影响、参数置信区间和模型重建假设；
7. 不把每个 Snapshot 中的 15 条 MPC 当成 15 个独立包络样本。

Rician K-factor 尤其需要谨慎：若只从包络分布反推 K，它是“该假设下的统计参数”，不等于已经从测量数据中分离出物理 LOS 路径。若无法根据测量环境或 MPC 结构明确 LOS 分量，报告中应使用“effective K estimate”并说明不确定性。

## 8. MATLAB 实现思路（仅设计，不执行）

正式实现前建议保持以下数据边界：

1. 使用 `loadPhase2CleanDataset` 读取 clean Snapshot 表和 clean MPC 数据；
2. 使用同一 Snapshot 行中的 `alpha`、`delay_us`、`doppler_Hz`，保持 MPC 一一对应；
3. 将 `delay_us` 转成 `delay_s = delay_us * 1e-6`；
4. 构造离散 PDP 和归一化 PDP，不先删除弱 MPC；
5. 构造 `H_i(f)` 时明确使用基带频率偏移，并把结果标为重建量；
6. 对 Snapshot 级 `H_i` 做分布拟合，不能把 MPC 列展平后直接拟合；
7. 对 `snapshotTime_s` 使用实际时间间隔；不调用假设均匀采样的 FFT，除非先完成合适的非均匀采样处理并明确其局限；
8. 将直接测量统计、模型重建统计、排除事件统计分别输出，避免同一张图混在一起；
9. 每个输出保存 `DataOrigin` 或等价标记，例如 `measured_MPC_derived`、`model_reconstructed`、`approximation_from_RMS_delay_spread`。

建议的待实现模块名称如下，仅作为设计，不代表本阶段已经创建：

- `calculateSnapshotDopplerFeatures.m`：功率加权 Doppler 均值和 spread；
- `calculatePDPFeatures.m`：离散 PDP、归一化 PDP 和 PDP 汇总；
- `reconstructFrequencyResponse.m`：在明确基带频率网格下生成 `H_i(f)`；
- `fitEnvelopeDistributions.m`：Snapshot 级 Rayleigh/Rician/Nakagami 拟合；
- `validatePhase4SampleIndependence.m`：检查样本单位、空间间隔和有效样本数；
- `phase4_main.m`：在审查通过后统一运行。

## 9. 推荐实施顺序

### 第一阶段：直接测量派生量

1. 计算功率加权 Doppler 均值和 Doppler spread；
2. 生成每个 Snapshot 的离散 PDP 和归一化 PDP；
3. 绘制 PDP 随距离变化、归一化 PDP 的场景对比和 `nu` 加权分布。

这些结果只使用实际 MPC 参数，不需要假设 Rayleigh/Rician，也不需要构造连续时间信号。

### 第二阶段：受控的窄带重建

1. 先确认 `alpha` 的时间相位参考；
2. 选取基带参考频率或窄带频点；
3. 构造每个 Snapshot 一个 `H_i(f_0)`；
4. 对不同 `f_0` 和不同归一化方法做敏感性检查；
5. 仅在结果稳定时进行 Rayleigh/Rician/Nakagami 探索性拟合。

### 第三阶段：相关性与相干参数

1. 优先研究空间相关性，而不是直接声称时间 ACF；
2. 用 Phase 2 的 RMS delay spread 给出相干带宽的经验范围，并明确公式定义；
3. 暂不把稀疏 `nu` 直接转换为测量 Doppler PSD 或可靠相干时间；
4. 若确实需要模型重建，再单独输出重建结果和参数假设。

### 第四阶段：有限的平稳性研究

按距离窗口比较功率、归一化 PDP、时延和 Doppler 描述量，报告为“窗口统计差异”和“非平稳性线索”，不在当前数据上过度宣称严格的时间 WSS/WSSUS 结论。

## 10. 预计输出

在审查通过并进入实现后，建议输出以下文件：

### 表格

- `phase4_snapshot_doppler_features.csv`：Snapshot 级功率加权 Doppler 均值、spread 和数据来源标记；
- `phase4_pdp_snapshot_features.csv`：Snapshot 级离散 PDP、平均时延、RMS delay spread 和归一化 PDP 特征；
- `phase4_mpc_delay_doppler_records.csv`：MPC 级 `|alpha|^2`、`tau`、`nu` 记录，明确不是独立衰落样本；
- `phase4_envelope_distribution_summary.csv`：Rayleigh/Rician/Nakagami 的参数、GOF、AIC/BIC、样本数和假设；
- `phase4_coherence_approximation.csv`：按不同相关性定义给出的近似相干带宽，明确来源于 RMS delay spread；
- `phase4_feasibility_validation.csv`：样本有效性、时间间隔、空间间隔和数据来源核验。

### 图表

- 各场景 PDP 和归一化 PDP 图；
- PDP 随距离或 Snapshot 位置的热图；
- 延迟-多普勒 MPC 点云/功率散点图；
- 功率加权 Doppler 均值和 spread 随距离图；
- 窄带重建包络的经验 CDF、PDF、QQ 图及候选分布对比；
- 空间相关函数或半变异函数图，并标注非均匀距离滞后；
- 相干带宽经验估计图；
- 若批准模型重建，再单独输出重建的时间波形、频响和模型 Doppler 响应，不能与实测图混画。

## 11. 最终可行性结论

### 可以直接利用实际测量数据计算

- MPC-based 离散 PDP；
- Snapshot 内归一化 PDP；
- 平均时延和 RMS delay spread 的进一步分布/场景分析；
- 功率加权 Doppler 均值、Doppler spread 和 `nu` 的描述性分布；
- Delay-Doppler MPC 点云或加权记录；
- Snapshot 级总功率和时延结构的窗口统计。

### 需要明确假设后可以计算

- 基于 `alpha`、`tau` 构造的窄带复信道包络和功率；
- Rayleigh/Rician/Nakagami 的 Snapshot 级探索性拟合；
- effective Rician K-factor；
- 基于实际空间距离的空间 ACF；
- 基于 RMS delay spread 的近似相干带宽；
- 使用教授模型生成的局部时间响应、频率响应和模型 Doppler 响应。

### 当前数据不足以可靠计算

- 由实测连续复信道时间序列得到的时间 ACF；
- 真实测量 Doppler power spectrum；
- 真实时间-频率二维 ACF；
- 不依赖模型假设的相干时间；
- 具有充分时间统计支撑的完整 Delay-Doppler scattering function；
- 仅凭当前稀疏 Snapshot 严格证明时间平稳性或 WSSUS 性质。

因此，Phase 4 不应一开始就编写并运行所有项目名称对应的分析。最稳妥的入口是直接 MPC 派生量，再进行受控的窄带重建和分布拟合；时间 ACF 与 Doppler PSD 应在报告中作为数据限制明确记录，除非获得更高采样率的连续信道测量数据。
