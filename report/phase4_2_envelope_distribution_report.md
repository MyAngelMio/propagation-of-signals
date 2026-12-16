# Phase 4.2：窄带信道包络与衰落分布分析

运行环境：MATLAB R2026b  
数据范围：Phase 2 clean dataset  
分析对象：每个 Snapshot 的一个窄带复数信道样本  
本阶段状态：已完成，等待审查

## 1. 分析范围与数据边界

本阶段只分析窄带信道包络及其统计分布，不进行 ACF、Doppler PSD、相干时间或相干带宽分析。所有正式统计均使用已经排除教师确认异常 Snapshot 的 clean dataset：

| Scenario | UAV 高度 | Clean Snapshot | MPC/Snapshot | MPC 总记录 |
|---|---:|---:|---:|---:|
| Scenario I | 25 m | 83 | 15 | 1245 |
| Scenario II | 90 m | 57 | 15 | 855 |
| 合计 | -- | 140 | 15 | 2100 |

同一 Snapshot 内的 15 条 MPC 只用于构造一个复数信道响应，不被当作 15 个独立包络样本。原始 MAT 文件和 Phase 1–4.1 输出没有修改。

## 2. Snapshot 级窄带信道重建

在局部参考时间 (u=0)、基带频率偏移 (f=0) 下，使用实测复数 MPC 系数直接相干叠加：

\[
H_i=\sum_{l=1}^{15}\alpha_{i,l}.
\]

由此得到：

\[
R_i=|H_i|,
\qquad
P_{\mathrm{NB},i}=|H_i|^2.
\]

这里的窄带功率是先对复数幅度进行相干叠加，再取模平方。因此它与 Phase 2/4.1 使用的非相干路径功率

\[
\sum_l|\alpha_{i,l}|^2
\]

不是同一个量。不同 MPC 的相位可能产生增强或抵消，不能用路径功率之和代替 (P_{\mathrm{NB},i})。本阶段没有引入额外载波相位补偿，也没有把不同 Snapshot 的绝对复数相位连续性当作已知事实。

## 3. 大尺度归一化

Phase 3 的大尺度模型是基于相对/有效功率尺度建立的。对每个距离 (d_i)，代码先计算 Phase 3 的有效损耗表示：

\[
L_{\mathrm{LS,dB}}(d_i)=a+b\log_{10}(d_i/d_0),
\]

再转换为相对功率：

\[
\widehat P_{\mathrm{LS}}(d_i)=10^{-L_{\mathrm{LS,dB}}(d_i)/10}.
\]

归一化包络定义为：

\[
r_i=\frac{R_i}{\sqrt{\widehat P_{\mathrm{LS}}(d_i)}}.
\]

输出同时保留 (H_i)、原始包络 (R_i)、原始窄带功率、Phase 3 有效损耗、相对功率和 (r_i)。这里的 (r_i) 不是绝对测量信道增益；该处理只是利用 Phase 3 相对功率模型去除距离趋势的近似方法，不等价于严格的局部空间平均，也不提供绝对功率校准。

## 4. 分布拟合方法

对两个 Scenario 分别拟合以下三种包络分布，未合并样本。

### 4.1 Rayleigh

\[
f_R(r)=\frac{r}{\sigma^2}\exp\left(-\frac{r^2}{2\sigma^2}\right),
\qquad
\widehat\sigma=\sqrt{\frac{1}{2n}\sum_i r_i^2}.
\]

### 4.2 Rician

使用参数 σ 和确定性分量幅度 (s)：

\[
f_R(r)=\frac{r}{\sigma^2}
\exp\left(-\frac{r^2+s^2}{2\sigma^2}\right)
I_0\left(\frac{rs}{\sigma^2}\right).
\]

参数通过数值最大似然估计。Rician K-factor 报告为线性比值：

\[
K=\frac{s^2}{2\sigma^2}.
\]

### 4.3 Nakagami-m

\[
f_R(r)=\frac{2m^m}{\Gamma(m)\Omega^m}r^{2m-1}
\exp\left(-\frac{mr^2}{\Omega}\right),
\qquad r\ge 0.
\]

其中 Ω 使用二阶矩估计，(m) 通过最大似然方程数值求解。

### 4.4 模型比较

每个拟合保存对数似然、AIC、BIC 和 KS 统计量。KS p 值使用 300 次参数自助法校准：每一次模拟都重新生成同样大小的样本并重新估计参数，避免直接使用“参数已知”时的标准 KS p 值。AIC/BIC 越小越好；KS 统计量越小越好，而自助法 p 值较小表示数据与该分布的差异较难由该模型解释。分布选择不依赖单一指标。

## 5. 拟合结果

### 5.1 Scenario I

| Distribution | 参数 | AIC | BIC | KS | Bootstrap KS p |
|---|---|---:|---:|---:|---:|
| Rayleigh | σ = 0.7642 | 76.103 | 78.522 | 0.2944 | 0.0033 |
| Rician | σ = 0.2478，s = 1.0223，K = 8.5114 | **5.635** | **10.473** | **0.0735** | **0.3754** |
| Nakagami-m | m = 4.1950，Ω = 1.1679 | 14.637 | 19.475 | 0.1031 | 0.0233 |

Scenario I 中，Rician 在 AIC、BIC、KS 统计量和参数自助法 KS p 值上均优于另外两种分布。Rayleigh 和 Nakagami-m 的校准 p 值均低于 0.05，而 Rician 没有被数据拒绝。当前结果支持 Scenario I 的归一化包络更接近 Rician，而不是 Rayleigh 或 Nakagami-m。

### 5.2 Scenario II

| Distribution | 参数 | AIC | BIC | KS | Bootstrap KS p |
|---|---|---:|---:|---:|---:|
| Rayleigh | σ = 0.7435 | 54.911 | 56.954 | 0.3123 | 0.0033 |
| Rician | σ = 0.2843，s = 0.9716，K = 5.8381 | **21.530** | **25.616** | **0.0851** | **0.4020** |
| Nakagami-m | m = 2.4899，Ω = 1.1057 | 35.824 | 39.910 | 0.1447 | 0.0133 |

Scenario II 也表现出相同的排序：Rician 的 AIC/BIC 最小、KS 统计量最小且自助法 p 值最高；Rayleigh 和 Nakagami-m 的校准 p 值均低于 0.05。因此在当前 clean 数据范围内，Scenario II 的结果同样支持 Rician 包络模型。其估计 K-factor 为 5.8381，低于 Scenario I 的 8.5114，表示 Scenario II 中确定性分量相对散射分量的估计优势较弱。

上述结论是对当前两个有限、空间采样稀疏数据集的统计支持，不应解释为对所有距离、所有飞行状态或真实连续信道过程的普遍证明。

### 5.1 最低包络影响度（复核 05）

固定 Phase 3 的归一化，仅在内存中暂留出每场景最小的一个 r，按原 MLE 重拟合。ΔAIC = AIC(Nakagami-m) − AIC(Rician)，正数偏向 Rician。两者均有两个参数，因此同批样本的 BIC 差与 AIC 差相同。

| 场景 | 暂留出原编号 / r | 样本量 | K（线性） | ΔAIC |
|---|---|---|---|---|
| I | #64 / 0.168221 | 83 → 82 | 8.5114 → 10.4164 | +9.003 → +0.948 |
| II | #15 / 0.034626 | 57 → 56 | 5.8381 → 7.8205 | +14.294 → −2.018 |

I 的优势缩小，II 的排序翻转。按极值选行只用于诊断影响，不能据此剔除或改选正式模型。相干相消可令包络接近零，即使总路径功率正常；u=f=0 时 Doppler 不进入相干和。两行均保留。仅在当前完整 clean 样本和归一化下，Rician 在三种候选中最佳。K 是归一化窄带包络的有效拟合参数，不能识别几何 LOS 占比或证明 K 跨距离不变。

## 6. 图表观察

- 原始包络随距离的图保留了相干叠加后的 Snapshot 级结果，因此其中既包含大尺度距离变化，也包含小尺度起伏。
- 归一化后，两个 Scenario 的经验直方图和经验 CDF 都明显偏离 Rayleigh 曲线；Rician 曲线整体更接近经验 CDF。
- Scenario I 的 Rician 拟合较集中，K-factor 较高；Scenario II 的 Rician K-factor 较低，且样本数更少，拟合不确定性应更谨慎解释。
- 直方图的形状会受分箱数影响，因此主要结论以 MLE、AIC/BIC、KS 统计量和参数自助法结果共同判断。

## 7. 验证结果

两个 Scenario 均通过以下检查：

- clean 标记和 `PotentialOutlier` 检查通过；
- 每个 Snapshot 均包含 15 条 MPC；
- 每个 Snapshot 的 (H_i=\sum_l\alpha_{i,l}) 与独立循环计算一致，最大误差为 0；
- (P_{\mathrm{NB},i}=|H_i|^2) 与包络平方一致，最大误差为 0；
- 原始包络、窄带功率、归一化包络及拟合结果均为有限值；
- 140 个归一化包络样本均为正；
- 六个分布拟合均收敛，300 次自助法 p 值均处于 [0, 1]；
- 验证表中两个 Scenario 的 `ValidationPassed` 均为 1。

## 8. 结果限制

1. 样本数量为 83 和 57，足以进行初步分布比较，但不足以给出很窄的参数置信区间。
2. Snapshot 沿飞行轨迹采样，样本可能存在空间相关性；因此不能简单把所有样本视为完全独立的随机抽样。
3. 归一化依赖 Phase 3 的相对大尺度功率模型，而 (H_i) 是相干和，Phase 3 模型则来自 Snapshot 的路径总功率趋势。两者的物理量并不完全相同，归一化结果应视为模型辅助的相对包络。
4. 当前只在 (u=0)、(f=0) 处重建一个窄带响应样本，没有利用不同时间的相位连续性，也没有由 Snapshot 序列计算 ACF 或 Doppler PSD。
5. 由于没有额外的绝对校准和噪声底信息，不能把归一化包络称为绝对接收信号幅度，也不能把本阶段结果用于绝对路径损耗估计。
6. 参数由同一数据集估计，自助法校准降低了标准 KS p 值失真的风险，但 300 次重复仍属于有限精度的近似。

## 9. 输出文件

### MATLAB 程序

- [`src/phase4_2_main.m`](../src/phase4_2_main.m)：Phase 4.2 主程序、Snapshot 重建、验证和图表生成。
- [`src/fitEnvelopeDistributions.m`](../src/fitEnvelopeDistributions.m)：Rayleigh、Rician、Nakagami-m 的 MLE、AIC/BIC、KS 和参数自助法校准。

### 数据与表格

- [`data/processed/phase4_2_envelope_distributions.mat`](../data/processed/phase4_2_envelope_distributions.mat)：两个 Scenario 的合并结果。
- [`results/tables/phase4_2_snapshot_channel_envelopes.csv`](../results/tables/phase4_2_snapshot_channel_envelopes.csv)：140 行 Snapshot 级复数响应、包络、功率和归一化结果。
- [`results/tables/phase4_2_distribution_fit_summary.csv`](../results/tables/phase4_2_distribution_fit_summary.csv)：六个拟合结果及评价指标。
- [`results/tables/phase4_2_validation_summary.csv`](../results/tables/phase4_2_validation_summary.csv)：完整验证记录。

### 图表

所有图表位于 [`results/figures/phase4_2`](../results/figures/phase4_2/)：

- 两个 Scenario 的原始包络—距离图；
- 两个 Scenario 的归一化包络直方图与三种理论 PDF；
- 两个 Scenario 的经验 CDF 与三种理论 CDF；
- 两个 Scenario 的归一化包络对比图。

## 10. 本阶段结论与后续边界

在当前 clean 数据和当前归一化假设下，两个 Scenario 的 Snapshot 级窄带包络均更支持 Rician 分布；估计 K-factor 分别为 8.5114 和 5.8381。Rayleigh 与 Nakagami-m 在两个 Scenario 中都受到较小的参数自助法 KS p 值支持，因而不作为当前主模型。

该结论只完成 Phase 4.2 的包络分布分析。ACF、Doppler 功率谱、相干特性、宽带时延—多普勒分析和更完整的统计信道模型留待后续阶段，未在本阶段提前实现或用模型生成结果替代实测结果。
