# Phase 5 Preflight Audit

审计范围：Phase 4.2 窄带信道包络与分布拟合、Phase 4.1 Doppler 描述性统计、Phase 4.3 Doppler Spectrum 与模型化时间相关性。

审计目的：在不修改 Phase 1–4.5 原始结果、不开始最终信道生成器开发的前提下，确认已有实现是否可以作为 Phase 5 的输入。

审计日期：2026-12-11

## 1. 总体结论

| 阶段 | 审计结论 | 说明 |
|---|---|---|
| Phase 4.2 | 通过（限定范围内） | 当前程序正确实现了 `u=0、f=0` 时的 Snapshot 级相干叠加、包络提取和分布拟合。它不是任意频率响应重建器。 |
| Phase 4.1 | 通过 | MPC 功率、Mean Doppler 和 RMS Doppler Spread 的计算口径一致；±75 Hz 仅作为未确认的候选边界记录。 |
| Phase 4.3 | 通过（模型化结果） | Doppler Spectrum 和 ACF 的实现与非相关散射模型一致；ACF 不是连续时间实测 ACF。 |
| Phase 5 进入条件 | 条件允许 | 可以进入 Phase 5 的正式设计和实现，但生成器必须显式区分 `f=0` 包络结果与任意频率的模型重建结果，并保留现有假设说明。 |

没有发现需要回溯修改 Phase 4.2、4.1 或 4.3 历史输出的计算错误。

## 2. Phase 4.2 核验

### 2.1 Snapshot 级复数窄带响应构造

`src/phase4_2_main.m` 中的核心计算为：

```matlab
H = sum(data.alpha, 2);
envelope = abs(H);
narrowbandPower = envelope.^2;
```

这表示对同一 Snapshot 的 15 条 MPC 先进行复数相干叠加，再计算模值和功率。因而：

\[
H_i=\sum_{l=1}^{15}\alpha_{i,l},\qquad
R_i=|H_i|,\qquad
P_{\mathrm{NB},i}=|H_i|^2.
\]

该实现没有错误地使用 `sum(abs(alpha).^2)` 代替窄带信道功率，也没有把同一 Snapshot 内的 15 条 MPC 当作 15 个包络样本。输出中 Scenario I 为 83 个包络样本，Scenario II 为 57 个包络样本，满足“一 Snapshot 一样本”。

### 2.2 频率偏移和时延相位项

当前 Phase 4.2 明确采用局部参考时间 `u=0` 和基带频率偏移 `f0=0`。一般频率响应形式为：

\[
H_i(f_0)=\sum_l \alpha_{i,l}
e^{-j2\pi f_0\tau_{i,l}}.
\]

在 `f0=0` 时，指数项恒为 1，因此程序中的 `H=sum(alpha,2)` 与上述一般式完全一致。

核验结论：

- 当前程序的 `f0` 等价于 0 Hz；
- 程序没有实现任意 `f0` 的频率响应扫描；
- 对本阶段声明的“`u=0、f=0` 窄带包络”目标，这不是实现错误；
- 如果 Phase 5 需要生成任意中心频率或带宽内频率响应，则必须在新的生成器中显式加入 `exp(-j*2*pi*f0*tau)`，不能把当前 `H=sum(alpha)` 当作一般频率响应。

### 2.3 alpha 的复数幅度、相位和相位参考

程序直接使用 MAT 数据中的复数 `alpha`，没有取绝对值、没有丢弃虚部，也没有额外加入载波相位补偿。因此 MPC 的幅度和相位均保留在相干求和中。

当前相位处理的实际含义是：

- 接受测量文件提供的 alpha 相位参考；
- 在局部时间 `u=0` 下计算相干和；
- 没有假设不同 Snapshot 之间存在可用于连续时间重建的绝对相位连续性；
- 没有额外进行跨 Snapshot 相位对齐。

这与 Phase 4.2 报告中的限定一致。未验证的部分是测量系统是否为所有 Snapshot 提供了统一且可比较的绝对相位参考。该问题不影响当前“每个 Snapshot 独立提取一个包络”的结果，但会限制 Phase 5 中连续时间复信道的解释。

### 2.4 大尺度归一化

程序使用 Phase 3 的相对功率模型：

\[
P_{\mathrm{LS}}(d)=10^{-L_{\mathrm{eff}}(d)/10},
\qquad
r_i=\frac{R_i}{\sqrt{P_{\mathrm{LS}}(d_i)}}.
\]

审查确认：

- dB 到线性功率的转换使用了 `10^(P_dB/10)`；
- 包络使用平方根功率进行归一化；
- 原始 `H`、原始包络 `R`、原始窄带功率 `|H|^2` 和归一化包络均被保留；
- 这不是每个 Snapshot 的单位方差归一化；
- 这不是绝对功率标定，也不是严格的局部空间平均功率。

因此，后续分布拟合对象是“经 Phase 3 相对大尺度功率模型归一化的 Snapshot 包络”，而不是绝对测量信道增益。

### 2.5 三种分布拟合方法

`fitEnvelopeDistributions.m` 对每个场景使用同一组归一化包络样本分别拟合：

- Rayleigh：使用 `sigma=sqrt(mean(x.^2)/2)` 的 MLE；
- Rician：对正参数进行对数参数化，并使用多组初值的数值 MLE；
- Nakagami-m：使用二阶矩和 MLE 方程估计 `m`，同时估计 `omega`。

三种分布都使用同一场景、同一 Snapshot 级样本集合进行比较，并计算 log-likelihood、AIC、BIC 和 KS 统计量。KS 的参数估计效应通过 300 次参数自助法进行校准，而不是直接把带估计参数的标准 KS p 值当作无条件有效。

需要保留的技术限制：Rician CDF 当前通过有限数值网格积分近似得到，且 bootstrap 次数为 300。它们属于数值精度和不确定度限制，不构成已发现的定义错误。

### 2.6 K-factor 的正确解释

程序使用：

\[
K=\frac{s^2}{2\sigma^2},
\]

其中 `s` 是 Rician 模型的确定性分量参数，`sigma` 是散射分量尺度。

该 K-factor 是当前“相干叠加后、经 Phase 3 相对模型归一化的 Snapshot 包络”上的有效统计拟合参数。它可以描述拟合模型中的确定性分量相对于弥散分量的强弱，但不等于：

- 已从几何数据识别出的 LOS 路径功率比例；
- 某一条 MPC 的功率占比；
- 已证实存在 LOS 的证据。

因此，Phase 4.2 报告中的 Scenario I `K=8.5114`（约 9.30 dB）和 Scenario II `K=5.8381`（约 7.66 dB）可以作为有效 Rician 统计参数进入后续模型讨论，但不能直接命名为几何 LOS K-factor。

## 3. Phase 4.1 核验

Phase 4.1 对每个 Snapshot 使用：

\[
P_{i,l}=|\alpha_{i,l}|^2,
\]

\[
\bar{\nu}_i=\frac{\sum_lP_{i,l}\nu_{i,l}}{\sum_lP_{i,l}},
\qquad
\sigma_{\nu,i}=\sqrt{\frac{\sum_lP_{i,l}(\nu_{i,l}-\bar{\nu}_i)^2}{\sum_lP_{i,l}}}.
\]

程序、Phase 4.1 Snapshot 表和 Phase 4.3 交叉验证使用同一口径。结果属于 Snapshot 内 15 条 MPC 的功率加权统计，不是把 15 条 MPC 当作独立 Snapshot。

### 3.1 ±75 Hz 候选记录

Phase 4.1 没有因为接近 ±75 Hz 而删除 MPC。当前 clean 数据中的候选为：

| Scenario | 候选 MPC 数量（距 ±75 Hz 不超过 0.5 Hz） | 最大绝对 Doppler | 候选功率占比 | 边界状态 |
|---|---:|---:|---:|---|
| Scenario I | 1 | 74.999932 Hz | 4.0561×10^-5 | 未确认搜索边界 |
| Scenario II | 2 | 74.999932 Hz | 1.1347×10^-4 | 未确认搜索边界 |

相同的 `74.999932 Hz` 数值使“搜索边界”成为合理的待确认事项，但现有文件不能证明估计器确实使用了 ±75 Hz 硬截断。报告和表格正确地将其标记为候选，而不是事实。

边界屏蔽敏感性结果显示影响较小：

- Scenario I：全 MPC RMS Spread 从 4.060785 Hz 变为 4.057586 Hz；
- Scenario II：全 MPC RMS Spread 从 10.048551 Hz 变为 10.038182 Hz；
- Snapshot 级最大均值变化分别约为 0.3855 Hz 和 0.3210 Hz；
- Snapshot 级最大 Spread 变化分别约为 0.4415 Hz 和 0.8600 Hz。

因此，当前记录方式适合 Phase 5：保留这些 MPC，单独记录边界候选，并将估计器搜索范围列为未验证假设。

## 4. Phase 4.3 核验

### 4.1 Doppler Spectrum

Phase 4.3 使用：

\[
S_i(\nu)=\sum_lP_{i,l}\delta(\nu-\nu_{i,l}),
\qquad P_{i,l}=|\alpha_{i,l}|^2.
\]

这是由测量 MPC 参数直接派生的离散功率谱。程序以 2 Hz 直方图分箱（显示范围 -80 至 80 Hz）绘图，并分别计算：

1. Snapshot 先归一化、再等权平均：描述典型 Snapshot 的频率能量分布；
2. 所有 MPC 统一按原始路径功率加权：描述整个数据集的能量分布，高功率 Snapshot 影响更大。

两者没有被混为同一统计量。已有结果中 Scenario II 的 Snapshot 等权 RMS Spread 为 1.9557 Hz，而全 MPC 功率加权 RMS Spread 为 10.0486 Hz，正体现了“典型 Snapshot 形态”和“全数据能量形态”的差异。

### 4.2 ACF

程序使用非相关散射假设下的模型关系：

\[
R_i(\Delta t)=\sum_lP_{i,l}e^{j2\pi\nu_{i,l}\Delta t},
\qquad
\rho_i(\Delta t)=\frac{R_i(\Delta t)}{\sum_lP_{i,l}}.
\]

审查确认：

- ACF 使用 MPC 功率作为权重；
- ACF 的零延迟值经过归一化后为 1；
- 输出了实部、虚部和模值；
- 同时保存 Snapshot 等权和全 MPC 功率加权结果；
- 使用的 `Δt` 是模型中的局部时间间隔，不是 MAT 文件中的 Snapshot 测量时间戳；
- 程序没有使用 1–2 秒间隔的 Snapshot 时间戳去估计几十 Hz 的连续时间 Doppler 频谱。

因此，Phase 4.3 的 ACF 是“由实测 MPC Doppler 参数推导的模型化时间相关函数”，不是从连续时间实测复信道序列直接估计出的经验 ACF。这个限定必须在 Phase 5 中继续保留。

## 5. 尚未验证的假设及对 Phase 5 的影响

### 5.1 alpha 的绝对相位参考

程序正确保留并使用了 alpha 的复数相位，但现有审计材料没有证明不同 Snapshot 的相位参考可以拼接成连续时间复信道。影响是：Phase 5 可以使用 Snapshot 级统计或按模型生成相位过程，但不能把 Phase 4.2 的 Snapshot 之间相位差直接当成实测时间演化。

### 5.2 任意频率响应

Phase 4.2 仅验证了 `f0=0`。Phase 5 如果需要 `H(f,t)`，必须把 MPC 时延相位项显式写入生成器，并明确标记为模型重建。不能从当前 `H=sum(alpha)` 输出反推任意频率的实测响应。

### 5.3 大尺度归一化

Phase 3 模型提供的是相对功率趋势。它适合本项目当前的相对包络统计，但不能支撑绝对接收功率、绝对路径损耗或绝对信道增益的命名。

### 5.4 独立性与平稳性

Snapshot 数量有限且空间采样稀疏，相邻 Snapshot 可能相关。现有 AIC/BIC/KS 和 bootstrap 结果不应被解释为在大量独立样本下得到的精确总体参数。两个场景也不能简化为只改变飞行高度的受控实验。

### 5.5 Doppler 估计边界

±75 Hz 的候选边界尚未从原始估计器说明或元数据中确认。Phase 5 不应把 ±75 Hz 当成物理 Doppler 上限；应继续保留边界候选标记和敏感性结果。

## 6. 对 Phase 5 的最小必要要求

本次没有发现需要修改 Phase 1–4.5 输出的错误。进入 Phase 5 时只需在新生成器设计中落实以下约束：

1. 将 `f0` 或频率网格作为显式输入，使用 `exp(-j2*pi*f0*tau)` 进行频率响应重建；`f0=0` 仅作为 Phase 4.2 的特例。
2. 将 Phase 4.2 的 Rician K-factor 标记为“有效统计拟合参数”，不标记为几何 LOS 功率比例。
3. 将模型生成的时间相关性与 Phase 4.3 的模型化 ACF 分开标注，不称为连续时间实测 ACF。
4. 对相位参考、参数独立性、Doppler 边界和大尺度归一化假设提供配置或报告字段。
5. 保留 clean dataset 的 83/57 Snapshot 口径，以及已有异常 Snapshot 排除规则。

这些是 Phase 5 的设计门槛，不要求回写或重算已有 Phase 4 结果。

## 7. 最终建议

建议结论为：**条件允许进入 Phase 5 正式实现**。

条件是 Phase 5 的第一版实现必须先完成参数接口和“实测派生参数 / 模型生成结果”的数据来源标记，再实现随机信道生成。当前 Phase 4.2 结果可以作为 `u=0、f=0` 的窄带包络统计输入；Phase 4.1 和 4.3 可以作为 Doppler 参数和模型化时间相关性的输入，但不能扩大解释为已经获得了连续时间、跨 Snapshot 相干的实测信道序列。

本次审计未修改任何 Phase 1–4.5 文件，也未开始编写最终信道生成器。
