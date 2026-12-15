# Phase 5.2 确定性信道重建验证报告

## 1. 运行信息

MATLAB R2026b 实际运行：通过。

主程序：

```matlab
projectRoot = "C:\Users\Administrator\Documents\无线信号传播原理和实践\Group5_UAV_Channel_Model";
addpath(fullfile(projectRoot, "model"));
results = phase5_2_main(projectRoot);
```

本阶段只使用 clean MPC 数据，没有修改 Phase 1–4.5 或 Phase 5.1 的任何文件。

## 2. 输入数据

| 场景 | UAV 高度 | Clean Snapshot | MPC/Snapshot |
|---|---:|---:|---:|
| Scenario I | 25 m | 83 | 15 |
| Scenario II | 90 m | 57 | 15 |

总计 140 个 clean Snapshot，2100 条 MPC。alpha、tau、nu 的行内对应关系保持不变。

## 3. 零时间、零频率验证

验证公式：

\[
H(0,0)=\sum_{l=1}^{15}\alpha_l.
\]

对全部 140 个 clean Snapshot 执行了基础测试：

| 场景 | Snapshot 数量 | 最大绝对误差 |
|---|---:|---:|
| Scenario I | 83 | 2.24×10^-19 |
| Scenario II | 57 | 2.24×10^-19 |

误差处于双精度浮点舍入量级，验证通过。

## 4. 完整时间-频率公式验证

对两个代表性 Snapshot，分别验证以下四种情况：

1. `u=0, f=0`；
2. `u=0, f=1.25 MHz`；
3. `u=2.5 ms, f=0`；
4. `u=2.5 ms, f=1.25 MHz`。

独立逐条路径计算：

\[
H_{\mathrm{ind}}(u,f)=
\sum_l\alpha_l e^{j2\pi\nu_lu}e^{-j2\pi f\tau_l},
\]

再与 `reconstructChannel` 输出比较。两场景、四种组合的最大绝对误差为：

\[
2.1750\times10^{-19}.
\]

这确认了：

- Doppler 时间相位使用正号；
- 时延频率相位使用负号；
- alpha 的复数相位没有被丢弃；
- 时间和频率相位在同一复数路径增益上共同作用。

## 5. 输出矩阵和数据完整性

验证确认：

- `pathGains` 尺寸为：时间点数 × 15；
- `frequencyResponse` 尺寸为：时间点数 × 频率点数；
- 两个场景均可正常重建；
- 输出没有 NaN/Inf；
- `abs(H).^2` 非负且有限；
- 同一 Snapshot 的 15 条 MPC 未被拆散或重新配对；
- 不同 Snapshot 独立选择，不发生相位混合；
- 未应用 Phase 3 大尺度增益；
- 未进行 alpha 归一化；
- 未添加随机相位。

## 6. 代表性 Snapshot

主程序选择距离最接近场景中位距离的 Snapshot：

| 场景 | Clean 行号 | 原始 Snapshot 编号 |
|---|---:|---:|
| Scenario I | 42 | 43 |
| Scenario II | 29 | 31 |

图表使用一致的定义：

- 离散 PDP：时延 μs，纵轴为原始线性路径功率；
- 频率响应：频率偏移 -5 至 5 MHz，共 401 点，纵轴为原始 `|H(u,f)|`；局部时间为 -5、0、5 ms；
- 局部时间包络：`f=0`，局部时间 -20 至 20 ms，共 801 点。

## 7. 图表和结果文件

图表：

- [phase5_2_representative_discrete_pdp.png](phase5_2/figures/phase5_2_representative_discrete_pdp.png)
- [phase5_2_frequency_response_magnitude.png](phase5_2/figures/phase5_2_frequency_response_magnitude.png)
- [phase5_2_local_time_envelope.png](phase5_2/figures/phase5_2_local_time_envelope.png)

结果：

- [phase5_2_zero_time_zero_frequency.csv](phase5_2/results/phase5_2_zero_time_zero_frequency.csv)
- [phase5_2_representative_responses.mat](phase5_2/results/phase5_2_representative_responses.mat)
- [phase5_2_validation.mat](phase5_2/results/phase5_2_validation.mat)

## 8. 物理解释边界

局部时间曲线和频率响应曲线是由一个真实测量 Snapshot 的 MPC 参数代入模型后得到的确定性重建结果。它们说明：

- Doppler 参数如何控制局部时间相位演化；
- MPC 时延如何产生频率相关的相位旋转；
- 多径相干叠加如何影响 `H`、包络和功率。

它们不说明：

- 不同 Snapshot 之间存在连续绝对相位；
- 已经获得连续时间实测信道序列；
- 未测量路径可以由本阶段自动生成；
- 已完成统计信道生成器。

## 9. 验收结论

Phase 5.2 验收通过。给定任意一个真实 clean Snapshot，以及任意有限的局部时间和基带频率偏移网格，`reconstructChannel` 能够按指定模型计算复数信道响应，并正确输出离散多径路径增益、时延、包络和功率。

本阶段已暂停，等待审查后再进入统计信道生成相关工作。
