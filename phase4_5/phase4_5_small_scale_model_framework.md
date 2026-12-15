# Phase 4.5：小尺度统计信道模型框架

## 1. 基本形式

采用测量驱动的离散多径形式：

\[
h(t,\tau)=\sum_{l=1}^{L}a_l(t)\delta(\tau-\tau_l).
\]

本项目中，每个 Snapshot 有 15 条 MPC。`L=15` 是当前测量数据的结构，不应直接解释为所有 UAV A2G 信道都固定有 15 条路径。

## 2. 参数化方式

### 多径时延

使用测量得到的 `tau_l` 和功率权重构造离散 PDP。Scenario I 的 RMS Delay Spread 中位数为 `0.11943 μs`，Scenario II 为 `0.04657 μs`。这些结果支持 Scenario I 具有更明显的时延扩展和更强的频率选择性倾向。

### 路径增益幅度

当前两个场景的 Snapshot 级归一化窄带包络均优先支持 Rician 分布：

- Scenario I：`K=8.5114`，即 `9.30 dB`；
- Scenario II：`K=5.8381`，即 `7.66 dB`。

K-factor 描述拟合模型中的确定性分量与散射分量功率比。它不能单独证明确定性分量是几何 LOS 路径，也不能在没有额外假设时解释为绝对接收功率参数。

### Doppler 与时间变化

路径随局部时间变化的统计可由测量 MPC Doppler 参数描述。Scenario I 的 Doppler 能量主要在约 `+50 Hz`，Scenario II 主要在约 `-40 Hz`。模型化 ACF 使用：

\[
\rho_i(\Delta t)=
\frac{\sum_l |\alpha_{i,l}|^2e^{j2\pi\nu_{i,l}\Delta t}}
{\sum_l |\alpha_{i,l}|^2}.
\]

该 ACF 采用非相关散射假设，是由 MPC 参数推导的模型结果，不是连续时间实测 ACF。不同 Snapshot 的绝对复数相位连续性未被假设为已知。

### 频率选择性

可用 RMS Delay Spread 给出工程近似：

\[
B_c\approx\frac{0.2}{\sigma_\tau}.
\]

得到的近似中位数为 Scenario I `1.675 MHz`、Scenario II `4.294 MHz`。严格的 `|rho(Delta f)|<=0.5` 首次交点只在 Scenario I 的 2/83 个 Snapshot 中解析成功，在 Scenario II 的 57 个 Snapshot 中均未解析，因此不能把严格 Bc50 作为两个场景的稳定单一参数。

## 3. 模型使用边界

- 当实际通信带宽 `B << Bc` 时，可以采用 Flat Fading 近似；
- 当 `B >> Bc` 时，应考虑 Frequency-Selective Fading；
- 当前未提供实际通信带宽，因此不能对测量信道做无条件分类；
- 不应预先假设 Rician、Rayleigh、Nakagami 参数与时延、Doppler 独立；
- 不应把 Snapshot 的测量时间戳当作足够密集的连续信道采样；
- 不应把模型化 ACF 或频率相关函数称为直接实测相关函数；
- 没有绝对功率校准时，模型功率参数保持相对尺度。

## 4. 尚未支持的部分

当前结果不支持完整的联合概率模型、完整随机信道生成器或对所有距离和所有飞行条件的外推。Coherence Time 也暂不指定数值，因为课件第 205–206 页的定义是 ACF “近似非零”的范围，而本项目尚未预先规定唯一的 ACF 阈值，且没有连续时间复信道序列用于独立验证。

因此，当前框架适合作为最终统计信道模型的参数来源和结构约束；在正式生成器中，还需要明确参数联合建模、空间/时间相关性和适用带宽范围。
