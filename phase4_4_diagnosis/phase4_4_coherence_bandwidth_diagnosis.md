# Phase 4.4 Coherence Bandwidth 专项诊断

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
诊断范围：只复核 Phase 4.4，不进入 Phase 5，不修改 Phase 1–4.3 结果

## 1. 诊断目标与独立输入

本次诊断没有直接复用 Phase 4.4 已计算的相关函数。程序直接读取：

- `data/processed/phase2_clean_mpc_data.mat` 中的 clean `alpha` 和 `tau`；
- `results/tables/phase2_snapshot_features_clean.csv` 中的 Snapshot 元数据和已有 RMS Delay Spread；
- 原 Phase 4.4 Snapshot 表只用于独立重算完成后的结果一致性检查。

每个 Snapshot 单独使用 15 条 MPC，构造归一化功率权重：

\[
w_{i,l}=\frac{|\alpha_{i,l}|^2}{\sum_l|\alpha_{i,l}|^2}.
\]

随后独立计算：

\[
\rho_i(\Delta f)=\sum_l w_{i,l}
e^{-j2\pi\Delta f\tau_{i,l}},
\qquad \tau_{i,l}[s]=\tau_{i,l}[\mu s]\times10^{-6}.
\]

搜索网格为 0–50 MHz，共 5001 个点，步长 10 kHz。阈值作用于复数相关函数的模值 `|rho|`，判据仍为首次满足 `|rho|<=0.5`。

## 2. 第一部分：计算实现检查

| 检查项目 | Scenario I | Scenario II | 结论 |
|---|---:|---:|---|
| Clean Snapshot | 83 | 57 | 正确 |
| MPC/Snapshot | 15 | 15 | 正确 |
| 频率网格点数 | 5001 | 5001 | 正确 |
| 频率范围 | 0–50 MHz | 0–50 MHz | 完整覆盖设定范围 |
| 频率步长 | 10 kHz | 10 kHz | 正确 |
| 最大归一化功率和误差 | 5.55×10⁻¹⁶ | 4.44×10⁻¹⁶ | 正确 |
| 最大 `\|rho(0)-1\|` | 4.44×10⁻¹⁶ | 4.44×10⁻¹⁶ | 正确 |
| 总路径功率与 Phase 2 误差 | 3.81×10⁻²¹ | 5.03×10⁻²² | 正确使用 `\|alpha\|²` |
| Mean Delay 独立复算误差 | 4.89×10⁻¹⁵ μs | 4.89×10⁻¹⁵ μs | 正确分组和加权 |
| RMS Delay Spread 独立复算误差 | 5.00×10⁻¹⁶ μs | 5.00×10⁻¹⁶ μs | 正确 |
| 与原 Phase 4.4 Bc 结果一致 | 2/83 解析、81/83 未解析 | 0/57 解析、57/57 未解析 | 完全一致 |

因此没有发现以下实现错误：

1. Snapshot 分组错误；
2. `alpha` 与 `tau` 对应关系错误；
3. 把 `|alpha|` 当成路径功率；
4. 每个 Snapshot 未独立归一化；
5. μs 到 s 的转换错误；
6. Hz 或 `2π` 使用错误；
7. 用实部替代复数模值；
8. 把 `|rho|²` 当成 0.5 判据；
9. 首次阈值搜索逻辑错误；
10. 0–50 MHz 网格不完整。

## 3. 第二部分：PDP 功率集中度

定义：

- 最强 MPC 功率比例：`max_l(w_l)`；
- 最强两条 MPC 累计比例：排序后前两条 `w_l` 之和；
- 有效路径数：

\[
N_{\mathrm{eff}}=\frac{1}{\sum_l w_l^2}.
\]

| 指标 | Scenario I | Scenario II |
|---|---:|---:|
| 最强 MPC 比例中位数 | 0.96449 | 0.97660 |
| 最强 MPC 比例 Q1–Q3 | 0.94878–0.97330 | 0.96237–0.98691 |
| 最强两条累计比例中位数 | 0.97678 | 0.98874 |
| 有效路径数中位数 | 1.0747 | 1.0482 |
| 最强 MPC 比例 > 0.75 | 80/83 | 56/57 |
| 最强 MPC 比例 > 0.90 | 74/83 | 54/57 |

Scenario II 的功率比 Scenario I 更集中。绝大多数 Snapshot 实际上由一条主导 MPC 搭配较弱的剩余路径组成。该结果是 clean 测量数据中的 PDP 传播特征，不应因为严格 Bc 未解析就将其删除或标记为计算异常。

## 4. 主导路径为何会使 `|rho|` 难以低于 0.5

设最强路径功率比例为 `w_max`。由于其余路径权重之和为 `1-w_max`，由三角不等式：

\[
|\rho(\Delta f)|
\geq w_{\max}-(1-w_{\max})
=2w_{\max}-1.
\]

因此，只要：

\[
w_{\max}>0.75,
\]

就有：

\[
|\rho(\Delta f)|>0.5
\]

对所有频率间隔都成立，严格 Bc50 在该频率范围内不可能出现。

这可以直接解释：

- Scenario I：80/83 个 Snapshot 满足 `w_max>0.75`，因此至少 80 个无法达到 0.5；剩余 3 个中有 2 个达到阈值，最终为 2/83；
- Scenario II：56/57 个 Snapshot 满足 `w_max>0.75`，因此至少 56 个无法达到 0.5；剩余 1 个为 Snapshot 15，虽然最强路径比例只有 0.58116，但其实际最小 `|rho|` 仍为 0.63375，因此也没有达到阈值。

Scenario II 的整体未解析结果主要由功率集中度造成，不是程序错误。

## 5. 第三部分：频率相关函数形态

下表给出每个场景所有 Snapshot 在关键频率处的相关模值范围和中位数。`0–50 MHz 最小值`是在完整网格上逐 Snapshot 搜索得到的最小 `|rho|`，不是只检查几个固定频率点。

| 指标 | Scenario I | Scenario II |
|---|---:|---:|
| `\|rho(0)\|` | 1（全部） | 1（全部） |
| `\|rho(5 MHz)\|` 最小 / 中位数 | 0.4042 / 0.9614 | 0.6538 / 0.9712 |
| `\|rho(10 MHz)\|` 最小 / 中位数 | 0.5993 / 0.9653 | 0.8015 / 0.9823 |
| `\|rho(20 MHz)\|` 最小 / 中位数 | 0.5827 / 0.9643 | 0.8475 / 0.9778 |
| `\|rho(50 MHz)\|` 最小 / 中位数 | 0.4085 / 0.9615 | 0.8543 / 0.9783 |
| 完整 0–50 MHz 最小值的最小 / 中位数 | 0.2479 / 0.9407 | 0.6337 / 0.9574 |
| 首次 `\|rho\|<=0.5` | 2/83 | 0/57 |

Scenario II 的所有 Snapshot 在完整 0–50 MHz 网格上的最小相关模值都高于 0.5，最小值仍为 0.63375。因此，10 kHz 分辨率没有漏掉一个明显的 0.5 交点。扩大到 50 MHz 以外可能得到不同结果，但在本阶段规定的搜索范围内，未解析结论是可靠的。

### 代表性 Snapshot

诊断图按照 RMS Delay Spread 和最强路径比例选择不同类型的 Snapshot，并额外加入了所有已经成功越过阈值的样本。图中带 `*` 的 Scenario I 曲线是实际成功越过 0.5 的样本。

| 场景 | Snapshot | RMS Delay Spread | 最强 MPC 比例 | 0–50 MHz 最小 `\|rho\|` | Bc50 |
|---|---:|---:|---:|---:|---:|
| Scenario I | 56 | 0.12318 μs | 0.66337 | 0.49104 | 38.7457 MHz |
| Scenario I | 82 | 0.07683 μs | 0.60043 | 0.24792 | 3.1867 MHz |
| Scenario I | 64 | 0.02618 μs | 0.46152 | 0.82001 | 未解析 |
| Scenario II | 15 | 0.01159 μs | 0.58116 | 0.63375 | 未解析 |
| Scenario II | 13 | 0.04657 μs | 0.98084 | 0.96614 | 未解析 |
| Scenario II | 53 | 0.12087 μs | 0.91009 | 0.83808 | 未解析 |

Scenario I 的 Snapshot 64 说明“主导路径比例低于 0.75”只是达到阈值的必要机会，不是充分条件。它的 RMS Delay Spread 很小，所有 0–50 MHz 内的相关模值仍保持在 0.82001 以上。相反，Snapshot 56 和 82 的功率分布更分散、延迟结构更能产生相消，因此出现阈值交点。

## 6. 第四部分：RMS Delay Spread 近似公式核对

课程课件第 201–202 页（PDF 第 217–218 页）给出的逻辑是：

1. 频率相关函数是 PDP 的 Fourier 变换；
2. 当频域相关函数衰减到“近似为零”时，可以定义 Coherence Bandwidth；
3. 若 PDP 在某个时延尺度 `T` 之后近似为零，则 `B_c≈1/T`；
4. 取 `T` 为 RMS Delay Spread 时，得到一般形式：

\[
B_c\approx\frac{k}{\sigma_\tau},
\]

其中 `k` 取决于 PDP 形状以及 Coherence Bandwidth 的具体定义。

课件没有规定一个对所有 PDP 和所有阈值都通用的 `k=0.2`。因此，Phase 4.4 中的 `0.2/σ_τ` 应继续标记为工程参考近似，而不是课件规定的唯一公式，也不能期待它与“首次 `|rho|<=0.5`”的结果相等。

两者存在差异的原因有三点：

1. `σ_τ` 只保留 PDP 的二阶中心矩，不能唯一确定 PDP 的完整 Fourier 变换；不同的离散功率分布可以有相同 RMS Delay Spread 但不同的 `|rho(Δf)|`；
2. 严格 Bc50 取的是完整离散 PDP Fourier 变换的第一次阈值交点，受路径权重、路径间延迟差和相位相消影响；
3. 当一条路径拥有绝大多数功率时，相关函数模值存在由 `2w_max-1` 给出的高下界，即使 RMS Delay Spread 非零，也可能长期达不到 0.5。

因此，Scenario II 的 `σ_τ=0.04657 μs` 和 `B_c≈4.294 MHz` 并不意味着在 4.294 MHz 附近必须满足 `|rho|=0.5`。它只表达 RMS 时延尺度下的工程近似趋势。

## 7. 诊断结论

本次诊断结论为 **B + D 为主，C 为次要边界因素，A 被排除**：

- **A：不是 MATLAB 实现错误。** 独立复算通过所有单位、归一化、分组和数值一致性检查，并逐 Snapshot 重现了原有 2/83 和 0/57 结果。
- **B：实际 PDP 功率集中是主要原因。** Scenario II 的最强 MPC 比例中位数为 0.97660，56/57 个 Snapshot 的最强路径比例超过 0.75，数学上足以保证 `|rho|` 不低于 0.5。
- **C：当前搜索范围是报告边界，但不是本次未解析的主要原因。** 在 0–50 MHz、10 kHz 网格内，Scenario II 的最小相关模值仍为 0.63375。不能断言 50 MHz 之外永远不交叉，但不能把当前结果归咎于频率分辨率不足。
- **D：RMS Delay Spread 近似与严格 Bc50 的统计意义不同。** 课件给出的是 `k/σ_τ` 的一般近似，`k` 依赖 PDP 形状和带宽定义；`0.2` 不是课件规定的普适常数。
- **E：因此是多因素共同造成的，但主导证据是 B 和 D。**

最终应继续分别报告：

1. RMS Delay Spread 近似 Coherence Bandwidth：Scenario I 约 1.675 MHz，Scenario II 约 4.294 MHz；
2. 严格 `|rho|<=0.5` 的解析结果：Scenario I 2/83，Scenario II 0/57；
3. Scenario II 的严格未解析结果反映了 clean PDP 中明显的主导路径结构，而不是数据处理失败。

## 8. 输出文件与运行记录

- MATLAB 程序：`../src/phase4_4_coherence_bandwidth_diagnosis_main.m`；
- Snapshot 诊断表：`tables/phase4_4_coherence_bandwidth_diagnosis_snapshot_table.csv`；
- 验证记录：`tables/phase4_4_coherence_bandwidth_diagnosis_validation.csv`；
- 代表性样本清单：`tables/phase4_4_coherence_bandwidth_diagnosis_representatives.csv`；
- 代表性频率相关函数图：`figures/phase4_4_representative_frequency_correlation.png`；
- 场景诊断对比图：`figures/phase4_4_coherence_bandwidth_diagnosis_comparison.png`；
- 完整 MATLAB 诊断结果：`phase4_4_coherence_bandwidth_diagnosis.mat`。

MATLAB R2026b 最终运行通过，所有诊断输出均来自 clean dataset。Phase 5 继续暂停。
