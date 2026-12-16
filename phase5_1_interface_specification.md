# Phase 5.1：最终统计信道模型参数接口与数据契约

> [审查 01 补充](report/issue_01_delay_reference.md)　parameters 和 data 新增 delayReference。tau_s 保留源 Snapshot 的 tausm 零点，仅转换单位。绝对校准未确认，不支持几何测距。

## 1. 目的与范围

本阶段统一最终信道模型所需的场景参数、Snapshot 级测量数据、单位、数据来源和模型假设。

本阶段只完成：

- 读取已有 clean dataset 和 Phase 3–4.5 正式结果；
- 将原始 `tau` 从 μs 转换为内部标准单位 s；
- 建立 Scenario I、Scenario II 分离的参数结构；
- 验证维度、类型、单位和 alpha/tau/nu 的对应关系；
- 为后续信道重建和统计生成器定义函数接口。

本阶段不实现信道重建、随机信道生成、ACF 生成或新的传播特性分析。

## 2. 已核验的实际数据结构

### 2.1 原始 MAT 文件

两个原始文件均为 MATLAB MAT-file，主要数据位于：

```matlab
clusteringAnalysisResults
```

实际字段为：

| 原始字段 | 类型/尺寸 | 含义 | 单位 |
|---|---|---|---|
| `N` | `double`, `1×1` | 每个 Snapshot 的 MPC 数量 | 无量纲，实际为 15 |
| `dvecm` | `double`, 行向量 | 展平的水平距离 | m |
| `tsm` | `double`, 行向量 | 展平的测量时间 | s |
| `asm` | 复数 `double`, 行向量 | 展平的 MPC 复数幅度系数 | 复数线性幅度 |
| `tausm` | `double`, 行向量 | 展平的 MPC 时延 | μs |
| `vsm` | `double`, 行向量 | 展平的 MPC Doppler 频移 | Hz |
| `ff` | `double`, `1×1` | 原始文件元数据中的频率值 | GHz 元数据字段 |

实际尺寸：

| 原始场景 | 原始 Snapshot | `N` | 展平记录数 |
|---|---:|---:|---:|
| Scenario I，25 m | 84 | 15 | 1260 |
| Scenario II，90 m | 60 | 15 | 900 |

Phase 2 已排除 4 个经确认的异常 Snapshot；Phase 5 只加载 clean MAT 数据，不重新从原始向量筛选样本。

### 2.2 Clean MAT 数据

`data/processed/phase2_clean_mpc_data.mat` 中的 `cleanMPCData` 是 2×1 cell，每个 cell 是一个场景的结构体。实际字段包括：

```text
sourceFile
numSnapshots
numMPC
distance_m
time_s
alpha
delay_us
doppler_Hz
snapshotDistance_m
snapshotTime_s
originalSnapshotIndex
```

尺寸为：

| 场景 | Snapshot×MPC | alpha 类型 | 时延原始单位 |
|---|---|---|---|
| Scenario I | 83×15 | 复数 double | μs |
| Scenario II | 57×15 | 复数 double | μs |

本阶段的新接口将 `delay_us` 复制为审计字段 `tau_us`，并只在加载边界执行一次：

\[
\tau_{s}=\tau_{\mu s}\times10^{-6}.
\]

后续模型计算统一使用 `tau_s`，避免在不同函数中重复转换。

## 3. Phase 5.1 MATLAB 接口

新增目录：

```text
Group5_UAV_Channel_Model/model/
```

### 3.1 `channelModelParameters`

调用：

```matlab
projectRoot = "C:\path\to\Group5_UAV_Channel_Model";
parameters = channelModelParameters(projectRoot);
```

功能：

- 读取 Phase 3 大尺度模型；
- 读取 Phase 4.2 Rician 拟合结果；
- 读取 Phase 4.3 Doppler 统计结果；
- 读取 Phase 4.4 频率相关性和 Coherence Bandwidth 结果；
- 保留 Phase 4.5 的一致性汇总作为交叉核对；
- 生成两个独立的 `parameters.scenarios` 记录。

该函数不重新拟合任何参数。

### 3.2 `loadCleanMPCData`

调用：

```matlab
dataI  = loadCleanMPCData("Scenario I", projectRoot);
dataII = loadCleanMPCData("Scenario II", projectRoot);
```

参数顺序为：

```matlab
loadCleanMPCData(scenarioId, projectRoot)
```

`projectRoot` 可以省略，默认取 `model/` 的上一级项目目录。

返回结构中的核心字段：

| 字段 | 尺寸 | 内部单位/类型 | 说明 |
|---|---|---|---|
| `scenarioId` | 标量字符串 | 无量纲 | Scenario I 或 Scenario II |
| `numSnapshots` | 标量 | count | 83 或 57 |
| `numMPC` | 标量 | count | 15 |
| `snapshotIndex` | I×1 | double | 原始 Snapshot 编号 |
| `distance_m` | I×15 | double | 保留每条 MPC 的距离字段 |
| `time_s` | I×15 | double | 保留每条 MPC 的时间字段 |
| `alpha` | I×15 | 复数 double | 保留完整复数幅度和相位 |
| `tau_us` | I×15 | double | 原始时延，审计保留，不作为内部计算字段 |
| `tau_s` | I×15 | double | 唯一标准时延字段 |
| `nu_Hz` | I×15 | double | 标准 Doppler 字段 |
| `doppler_Hz` | I×15 | double | 兼容已有项目命名，内容与 `nu_Hz`一致 |
| `featureRows` | I×17 table | MATLAB table | 对应 clean Snapshot 特征 |

同一 Snapshot 的 15 条 MPC 仍位于同一行；alpha、tau 和 nu 的列对应关系不改变。接口不会把 MPC 拆成跨 Snapshot 的独立样本，也不会重新排序三组向量。

### 3.3 `validateModelInputs`

调用：

```matlab
validation = validateModelInputs(parameters, {dataI, dataII});
assert(validation.ok);
```

验证内容：

- 场景参数与数据场景 ID 匹配；
- Snapshot 数量和 MPC 数量匹配；
- 所有核心矩阵尺寸为 `[numSnapshots, numMPC]`；
- `alpha` 为有限复数；
- `distance_m` 为有限正实数；
- `time_s`、`tau_s`、`nu_Hz` 为有限实数；
- `tau_s == tau_us*1e-6`；
- Snapshot 编号递增且无重复；
- 同一 Snapshot 内 MPC 的距离和测量时间一致；
- Rician K-factor 和大尺度参考距离合法；
- 每个 Snapshot 的 MPC 数量仍为 15。

函数返回：

```text
validation.ok
validation.errors
validation.warnings
validation.checks
```

### 3.4 `phase5_1_validation_test`

该函数执行两个场景的正向检查，并额外执行一个负向测试：将一个 `tau_s` 设为 NaN，验证输入检查器能够拒绝非法数据。

```matlab
report = phase5_1_validation_test(projectRoot);
```

它不修改任何 Phase 1–4.5 文件。

## 4. 统一数据结构和来源分类

所有参数记录遵循以下来源分类：

| 分类 | 含义 | 示例 |
|---|---|---|
| A | 直接来自保留的测量数据 | alpha、tau、nu、距离、测量时间、Snapshot/MPC 分组 |
| B | 根据测量数据计算的统计参数 | Mean Delay、RMS Delay Spread、Doppler 均值/扩展、Rician MLE K |
| C | 根据理论关系或已有模型推导的参数 | PDP 推导的频率相关函数、模型化 ACF、`0.2/σ_tau` 近似带宽 |
| D | 为随机生成实现而加入的假设 | 参数独立性、跨 Snapshot 相位连续性、随机路径生成规则 |

分类 D 的内容不允许在报告中描述为实测结果。

## 5. 场景参数接口

`parameters.scenarios(k)` 对每个场景分别包含：

### 5.1 基本场景字段

```text
scenarioId
flightHeight_m
cleanSnapshotCount
mpcPerSnapshot
distanceRange_m
sourceFiles
```

实际值：

| 参数 | Scenario I | Scenario II |
|---|---:|---:|
| UAV 高度 | 25 m | 90 m |
| Clean Snapshot | 83 | 57 |
| MPC/Snapshot | 15 | 15 |
| 水平距离范围 | 22.7693–515.298 m | 62.1476–395.584 m |

### 5.2 大尺度参数 `largeScale`

读取自 `phase3_all_large_scale.mat` 的实际模型字段：

| 参数 | Scenario I | Scenario II | 单位 |
|---|---:|---:|---|
| `referenceDistance_m` | 1 | 1 | m |
| `interceptEffectiveLoss_dB` | 27.6355 | 24.8381 | dB，相对/有效模型参数 |
| `slope_dB_per_decade` | 20.1946 | 19.6824 | dB/decade |
| `pathLossExponent_n` | 2.01946 | 1.96824 | 无量纲 |
| `shadowFadingProxyStd_dB` | 由 Phase 3 模型字段读取 | 由 Phase 3 模型字段读取 | dB |

大尺度增益定义为：

\[
L_{\mathrm{eff}}(d)=L_0+s\log_{10}(d/d_{\mathrm{ref}}),
\]

\[
G_{\mathrm{LS}}(d)=10^{-L_{\mathrm{eff}}(d)/10}.
\]

该增益是相对/有效线性功率趋势，不是绝对接收功率标定，也不是已经确认的绝对 Path Loss。

### 5.3 包络参数 `envelope`

Rician 拟合结果从 Phase 4.2 的 `allFitSummary` 中按场景和 `Distribution="Rician"` 读取：

| 参数 | Scenario I | Scenario II | 单位/说明 |
|---|---:|---:|---|
| 最佳分布 | Rician | Rician | 拟合比较结果 |
| `ricianK` | 8.5114 | 5.8381 | 线性有效拟合参数 |
| `ricianK_dB` | 9.30 | 7.66 | `10log10(K)` |
| `ricianSigma` | 0.24778 | 0.28434 | 归一化包络模型参数 |
| `ricianS` | 1.0223 | 0.97161 | 归一化包络模型参数 |

K-factor 定义为：

\[
K=\frac{s^2}{2\sigma^2}.
\]

它是 Phase 4.2 当前归一化窄带包络的有效统计拟合参数，不是几何 LOS 功率比例，不是某一条 MPC 的功率占比，也不能单独证明存在 LOS。

### 5.4 时延参数 `delay`

| 参数 | Scenario I | Scenario II | 单位 |
|---|---:|---:|---|
| RMS Delay Spread Q1 | 0.062757 | 0.032946 | μs |
| RMS Delay Spread 中位数 | 0.11943 | 0.046575 | μs |
| RMS Delay Spread Q3 | 0.15646 | 0.072228 | μs |

这些是 Snapshot 级 MPC 功率加权统计的 Q1/中位数/Q3，不是把 MPC 当成独立 Snapshot 样本。

### 5.5 Doppler 参数 `doppler`

| 参数 | Scenario I | Scenario II | 单位/口径 |
|---|---:|---:|---|
| Snapshot 等权 Mean Doppler | 49.1458 | -38.7313 | Hz，先按 Snapshot 计算再等权平均 |
| Snapshot 等权 RMS Spread 均值 | 3.5083 | 1.9557 | Hz，Snapshot 内 15 条 MPC 的功率加权 Spread 再等权 |
| 全 MPC 功率加权 Mean Doppler | 49.3752 | -32.6847 | Hz，高功率 Snapshot 权重更大 |
| 全 MPC 功率加权 RMS Spread | 4.0608 | 10.0486 | Hz，全 clean MPC 合并后的功率加权 Spread |

这两种 Spread 不能混为同一个物理量。Doppler 频谱是离散 MPC 线谱或其 2 Hz 直方图显示，不是由稀疏 Snapshot 时间戳做 FFT 得到的连续实测频谱。

`doppler.boundaryCandidate_Hz=75`，但其 `boundaryStatus` 明确为“候选估计器边界，未确认是物理上限”。

### 5.6 频率相关性参数 `frequencyCorrelation`

| 参数 | Scenario I | Scenario II | 单位/说明 |
|---|---:|---:|---|
| 严格 `\|rho\|<=0.5` 成功数 | 2/83 | 0/57 | 保留未解析样本 |
| 严格结果中位数 | 20.966 | NaN | MHz，仅对成功解析样本汇总 |
| RMS 近似 `Bc≈0.2/σ_tau` 中位数 | 1.6747 | 4.2942 | MHz，理论/工程近似 |
| 频率网格分辨率 | 10,000 | 10,000 | Hz |
| 搜索上限 | 50,000,000 | 50,000,000 | Hz |

严格 Bc50 未解析的结果必须继续保持为未解析/NaN，不能用近似值填补。严格相关函数是由 PDP 和非相关散射假设推导的模型量，不是直接扫频测得的频率相关函数。

## 6. 信道数学模型和增益使用规则

最终模型的目标形式为：

\[
h(u,\tau;d)=\sqrt{G_{\mathrm{LS}}(d)}
\sum_{l=1}^{L}a_l(u)\delta(\tau-\tau_l),
\]

\[
a_l(u)=\alpha_l e^{j2\pi\nu_lu},
\]

\[
H(u,f;d)=\sqrt{G_{\mathrm{LS}}(d)}
\sum_{l=1}^{L}\alpha_l
e^{j2\pi\nu_lu}e^{-j2\pi f\tau_l}.
\]

其中：

- `u` 是模型局部时间，单位 s；
- `f` 是频率偏移，单位 Hz；
- `tau_l` 必须使用 `tau_s`，单位 s；
- `nu_l` 使用 `nu_Hz`，单位 Hz；
- `alpha_l` 是复数线性幅度系数；
- `G_LS(d)` 是相对/有效线性功率增益。

### 6.1 防止大尺度功率重复计算

必须区分两种输入模式：

1. **测量驱动模式**：Phase 2 clean 数据中的原始 alpha 已经包含测量中的距离依赖尺度。直接重建测量 Snapshot 时，不再额外乘一次 `sqrt(G_LS(d))`。
2. **统计生成模式**：若后续先生成了经过大尺度归一化的单位尺度小尺度系数，则在生成最终信道时只乘一次 `sqrt(G_LS(d))`。

因此，Phase 4.2 的 `H=sum(alpha)` 不能与 Phase 3 增益盲目相乘。它只是 `u=0、f=0` 下的特殊情况：

\[
H(0,0)=\sum_l\alpha_l.
\]

任意频率响应必须保留：

\[
e^{-j2\pi f\tau_l}.
\]

## 7. 数据依赖和参数依赖关系

每条 MPC 的 `alpha`、`tau_s` 和 `nu_Hz` 属于同一个测量路径记录，不能独立打乱或跨 Snapshot 随机拼接。

参数依赖关系如下：

```text
clean Snapshot/MPC data
    ├── |alpha|^2 + tau_s  -> PDP / Mean Delay / RMS Delay Spread
    ├── |alpha|^2 + nu_Hz  -> Doppler Spectrum / Mean Doppler / Spread
    ├── alpha + u=0,f=0    -> Phase 4.2 narrowband envelope
    └── tau_s + frequency  -> model-derived frequency correlation

Phase 3 relative power fit -> G_LS(d), used once in synthetic normalized generation
Phase 4.2 envelope fit     -> effective Rician K, not geometric LOS ratio
```

当前数据不支持假设所有 MPC 参数相互独立，也不支持直接估计完整的 alpha–tau–nu 联合概率分布。

## 8. 模型假设边界

以下约束属于正式数据契约：

1. 两个场景分别维护参数，不合并成一个无场景模型。
2. 一个 Snapshot 的 15 条 MPC 是一个整体，不是 15 个独立衰落样本。
3. 不假设不同 Snapshot 之间存在连续绝对复数相位。
4. Phase 4.3 ACF 使用非相关散射假设，属于模型化 ACF。
5. ±75 Hz 只是待确认的估计边界候选，不是物理 Doppler 上限。
6. 严格 Bc50 未解析值保持未解析，不用 RMS 近似值补齐。
7. Phase 3 是相对/有效功率模型，不是绝对 Path Loss 标定。
8. Rician K 是有效统计拟合参数，不是几何 LOS 功率比例。
9. 未知的参数独立性、联合分布和跨场景可迁移性不得在生成器中默认假定。

## 9. 后续接口（本阶段只定义，不实现）

### `reconstructChannel`

建议接口：

```matlab
[channel, diagnostics] = reconstructChannel( ...
    scenarioData, localTime_s, frequencyOffset_Hz, options)
```

用途：对已有一个或多个 Snapshot 的测量 MPC 进行确定性重建。必须保留 alpha/tau/nu 的行内对应关系，并明确这是测量驱动重建结果。

### `generateStatisticalChannel`

建议接口：

```matlab
[channel, generationInfo] = generateStatisticalChannel( ...
    parameters, scenarioId, request)
```

用途：使用一个指定场景的参数记录生成统计信道。`request` 至少应明确距离、局部时间网格、频率网格和随机种子。该函数不得把 Scenario I、Scenario II 参数混用。

### `validateChannelModel`

建议接口：

```matlab
validation = validateChannelModel( ...
    parameters, channelOutput, referenceData, options)
```

用途：比较生成结果与已有 clean 数据派生的统计量。验证时必须区分：

- 实测 MPC 派生结果；
- 模型重建结果；
- 统计生成结果。

上述三个函数本阶段没有创建。

## 10. 本阶段交付的文件

```text
model/channelModelParameters.m
model/loadCleanMPCData.m
model/validateModelInputs.m
model/phase5_1_validation_test.m
model/phase5_1_validation_run.mat
phase5_1_interface_specification.md
phase5_1_validation_report.md
```

原始 MAT、Phase 1–4.5 历史结果和已有分析程序均未被修改。
