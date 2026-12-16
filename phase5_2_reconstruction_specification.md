# Phase 5.2：测量驱动的确定性信道重建规范

> [审查 01 补充](report/issue_01_delay_reference.md)　channel 和 diagnostics 均返回 delayReference。绝对零点未确认。同一 Snapshot 全部路径若平移 Δ 秒，H 乘以 exp(−j2πfΔ)，包络不变。不要按跨 Snapshot 绝对相位解释。

## 1. 阶段范围

Phase 5.2 使用 Phase 5.1 的 clean MPC 接口，对一个指定 clean Snapshot 的 15 条 MPC 进行确定性重建。

本阶段支持：

- 任意指定局部时间 `u`，单位 s；
- 任意指定基带频率偏移 `f`，单位 Hz；
- 输出离散多径冲激响应表示；
- 输出复数频率响应、包络和线性功率；
- 对全部 140 个 clean Snapshot 执行基础公式验证。

本阶段不支持、也没有实现：

- 随机信道生成；
- Snapshot 之间的相位插值或相位拼接；
- Phase 3 大尺度增益再次应用；
- alpha 单位功率归一化；
- Rician K-factor 调整；
- 随机相位或随机路径生成。

## 2. 数学模型

对一个指定 Snapshot 的 15 条 MPC：

\[
a_l(u)=\alpha_l e^{j2\pi\nu_lu},
\]

\[
H(u,f)=\sum_{l=1}^{15}\alpha_l
e^{j2\pi\nu_lu}e^{-j2\pi f\tau_l}.
\]

其中：

- `alpha_l`：clean MAT 数据中的复数线性路径增益；
- `tau_l`：`tau_s`，单位 s；
- `nu_l`：`nu_Hz`，单位 Hz；
- `u`：相对于当前 Snapshot 的局部时间，单位 s；
- `f`：相对于参考载波的基带频率偏移，单位 Hz。

`f` 不是 2.5 GHz 的绝对载波频率。程序不额外添加载波相位，也不对 alpha 做相位补偿。

特殊情况：

\[
H(0,0)=\sum_l\alpha_l,
\]

这与 Phase 4.2 的窄带响应定义完全一致。

## 3. MATLAB 接口

### 3.1 `reconstructChannel`

文件：`model/reconstructChannel.m`

调用方式：

```matlab
[channel, diagnostics] = reconstructChannel( ...
    scenarioData, cleanSnapshotRow, localTime_s, frequencyOffset_Hz, options);
```

示例：

```matlab
projectRoot = "C:\path\to\Group5_UAV_Channel_Model";
addpath(fullfile(projectRoot, "model"));

data = loadCleanMPCData("Scenario I", projectRoot);
[channel, diagnostics] = reconstructChannel( ...
    data, 42, [-5e-3; 0; 5e-3], linspace(-5e6, 5e6, 401));
```

Snapshot 选择使用 clean dataset 行号 `cleanSnapshotRow`。输出同时保存 `originalSnapshotIndex`，因此不会混淆 clean 行号和原始 Snapshot 编号。

### 3.2 输入约束

函数会检查：

- 场景数据包含 `alpha`、`tau_s`、`nu_Hz`；
- `numMPC=15`；
- Snapshot 行号在 clean 数据范围内；
- 局部时间和频率偏移为有限实数；
- alpha、时延和 Doppler 均不存在 NaN/Inf；
- 时延为非负秒数。

以下 options 会被明确拒绝，以防止误用测量驱动接口：

```matlab
options.applyLargeScaleGain = true; % rejected
options.normalizeAlpha = true;      % rejected
options.addRandomPhase = true;      % rejected
```

默认情况下三者均为 false。

## 4. 输出数据结构

### 4.1 `channel`

| 字段 | 尺寸 | 单位/类型 | 含义 |
|---|---|---|---|
| `scenarioId` | 标量字符串 | 无量纲 | 场景 ID |
| `cleanSnapshotRow` | 标量 | count | clean 数据中的行号 |
| `originalSnapshotIndex` | 标量 | count | 原始数据 Snapshot 编号 |
| `distance_m` | 标量 | m | 当前 Snapshot 水平距离 |
| `measurementTime_s` | 标量 | s | 测量时间戳，仅作元数据 |
| `localTime_s` | T×1 | s | 模型局部时间网格 |
| `frequencyOffset_Hz` | 1×F | Hz | 基带频率偏移网格 |
| `pathDelay_s` | 1×15 | s | 15 条路径时延 |
| `pathDelay_us` | 1×15 | μs | 时延显示副本 |
| `doppler_Hz` | 1×15 | Hz | 15 条路径 Doppler |
| `alpha` | 1×15 | 复数线性幅度 | 原始测量 alpha |
| `pathGains` | T×15 | 复数线性幅度 | `a_l(u)` |
| `pathPower_linear` | T×15 | 线性功率 | `abs(pathGains).^2` |
| `frequencyResponse` | T×F | 复数 | `H(u,f)` |
| `envelope` | T×F | 线性幅度 | `abs(H)` |
| `power_linear` | T×F | 线性功率 | `abs(H).^2` |
| `impulseResponse` | 结构体 | 离散表示 | 路径增益和路径时延，不构造 Dirac 数组 |

矩阵维度约定为：

- `pathGains`：时间点数 × 15；
- `frequencyResponse`：时间点数 × 频率点数。

### 4.2 `diagnostics`

诊断结构体记录：

- `dataOrigin = "clean measured MPC data"`；
- 重建类型为 `measurement_driven_deterministic`；
- clean 行号和原始 Snapshot 编号；
- 未应用大尺度增益；
- 未进行归一化；
- 未添加随机相位；
- 未进行载波相位补偿；
- 未假设 Snapshot 间连续绝对相位；
- 局部时间、频率和时延单位；
- 正负号 Doppler/频率相位约定；
- 离散 MPC 冲激响应表示方式。

## 5. 冲激响应表示

连续表达式为：

\[
h(u,\tau)=\sum_l a_l(u)\delta(\tau-\tau_l).
\]

由于 Dirac delta 不是普通数值数组，程序不构造连续的 delta 函数采样矩阵，而是保存：

```matlab
channel.impulseResponse.pathGains
channel.impulseResponse.pathDelay_s
channel.impulseResponse.pathPower_linear
```

这三组数据共同表示离散多径冲激响应。PDP 图使用离散路径时延和路径功率的 stem 图，不对路径进行数值替换。

## 6. 大尺度功率规则

本阶段是测量驱动重建，直接使用 clean 数据中的原始 alpha。原始 alpha 已包含测量中的距离相关功率尺度，因此：

\[
H_{\mathrm{measured\text{-}driven}}(u,f)
=\sum_l\alpha_l e^{j2\pi\nu_lu}e^{-j2\pi f\tau_l}.
\]

本阶段禁止额外乘以：

\[
\sqrt{G_{\mathrm{LS}}(d)}.
\]

Phase 3 的大尺度增益只在后续统计信道生成模式中用于给已经归一化的小尺度系数恢复距离相关功率尺度。它不应再乘到本阶段的原始测量 alpha 上。

## 7. 相位和时间解释

程序采用 Phase 4.3 已有的正 Doppler 相位：

\[
e^{+j2\pi\nu_lu}.
\]

频率响应使用：

\[
e^{-j2\pi f\tau_l}.
\]

`localTime_s` 是围绕当前 Snapshot 的模型局部时间变量。MAT 数据的 `measurementTime_s` 只作为测量元数据，不被当作连续时间采样序列。输出的局部时间曲线是由已测 MPC 参数评价得到的模型重建结果，不是连续时间实测信道序列。

不同 Snapshot 独立选择和重建，不在 Snapshot 之间插值或拼接绝对相位。

## 8. 主程序和输出

文件：`model/phase5_2_main.m`

主程序执行：

1. 读取 Phase 5.1 参数和两个 clean 场景；
2. 对全部 140 个 clean Snapshot 计算 `H(0,0)`；
3. 对两个代表性 Snapshot 执行零/非零时间和零/非零频率独立验证；
4. 生成代表性离散 PDP；
5. 生成多个局部时间下的原始幅度频率响应；
6. 生成 `f=0` 下的模型局部时间包络曲线；
7. 保存结果和验证文件。

输出目录：

```text
phase5_2/figures/
phase5_2/results/
```

## 9. 阶段边界

Phase 5.2 的输出可以用于：

- 检查某个真实测量 Snapshot 在任意指定 `u,f` 下的复数响应；
- 观察单个 Snapshot 内 MPC 的时间相位和频率相位作用；
- 作为后续统计生成器的确定性参考。

不能将其描述为：

- 跨 Snapshot 连续实测信道；
- 已完成的随机信道模型；
- 绝对校准信道增益；
- 对未测量路径的统计生成结果。
