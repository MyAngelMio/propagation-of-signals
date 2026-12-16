# Phase 3：大尺度传播性质研究

## 1. 分析范围

本阶段使用 Phase 2 已经由教授确认并正式剔除异常 Snapshot 后的 clean dataset：

- Scenario I：25 m，高度，83 个 Snapshot；
- Scenario II：90 m，高度，57 个 Snapshot；
- 共 140 个 Snapshot；
- Scenario I Snapshot 17，以及 Scenario II Snapshot 16、22、45 不进入正常状态拟合，也不做插值或数值替换。

原始 MAT 文件、完整 Phase 2 特征表和 excluded dataset 均保留。Phase 3 的默认入口是 `src/loadPhase2CleanDataset.m`，因此不会误读完整表或异常事件表。

## 2. 功率量与模型定义

每个 Snapshot 的 Phase 2 总多径功率为

\[
P_i=\sum_l |\alpha_{i,l}|^2,
\qquad
P_{i,\mathrm{dB}}=10\log_{10}(P_i).
\]

由于当前测量文件没有提供发射功率、天线增益和系统绝对标定信息，本阶段不把 `P_i` 直接称为绝对接收功率，也不把拟合结果称为绝对 Path Loss。代码定义一个用于趋势建模的有效/相对路径损耗样量：

\[
L_{\mathrm{eff}}(d)=-P_{\mathrm{dB}}(d).
\]

它只保留相对功率随距离变化的尺度。采用距离参考值 `d_ref = 1 m` 的对数距离模型：

\[
L_{\mathrm{eff}}(d)=A_{\mathrm{eff}}+10n\log_{10}(d/d_{\mathrm{ref}})+X(d).
\]

其中 `n` 是相对传播趋势的路径损耗指数，`X(d)` 是拟合残差。因为 Snapshot 级功率还包含局部多径变化，本文将 `X(d)` 报告为 **shadow-fading proxy residual**，而不是在没有空间平滑或重复测量的情况下断言其为纯阴影衰落。

## 3. 计算与验证方法

`src/phase3_main.m` 对两个场景分别执行以下步骤：

1. 读取 clean Phase 2 特征表和 clean MPC 数据；
2. 检查每行均为 `IncludedInCleanDataset=true` 且 `PotentialOutlier=false`；
3. 用 `-TotalMultipathPower_dB` 构造有效路径损耗样量；
4. 以 `log10(d / 1 m)` 为自变量进行普通最小二乘拟合；
5. 保存预测值、残差、RMSE、MAE、残差标准差和 `R^2`；
6. 独立验证功率变换、残差重构、有限性、clean 标记和 MPC 数量。

模型拟合没有设置新的 MPC 功率阈值，也没有按照 Snapshot 之外的规则删除数据。

### 排除前后对照（复核 07）

以同一水平距离、1 m 参考和普通最小二乘拟合负相对功率 dB。残差列为样本标准差（分母 N−1）。全量只作历史对照，正式模型仍使用 clean 参数。

| 场景 | 行数 全量 → clean | 指数 n | 截距 dB | 残差标准差 dB |
|---|---:|---:|---:|---:|
| I | 84 → 83 | 2.11234 → 2.01946 | 25.78149 → 27.63555 | 3.48337 → 1.63184 |
| II | 60 → 57 | 1.91594 → 1.96824 | 27.73081 → 24.83808 | 7.75146 → 2.10537 |

异常事件对 II 的残差离散度影响尤其明显。两场景指数变化方向不同，不宜概括为剔除后斜率必然减小。见[复算程序](../src/review_statistics_05_07.m)。

## 4. 输出文件

主要结果位于项目的 `results/` 和 `data/processed/`：

- `results/tables/phase3_snapshot_large_scale_features.csv`：140 个 clean Snapshot 的模型输入、预测值和残差；
- `results/tables/phase3_large_scale_model_summary.csv`：两个场景的模型参数和拟合质量；
- `results/tables/phase3_validation_summary.csv`：输入与公式验证结果；
- `data/processed/phase3_all_large_scale.mat`：Phase 3 汇总 MAT 文件；
- `data/processed/phase3_large_scale_scenario_i__25_m.mat`；
- `data/processed/phase3_large_scale_scenario_ii__90_m.mat`；
- `results/figures/phase3/`：每个场景的相对功率—距离拟合图、残差图、残差直方图以及场景对比图。

## 5. 物理解释边界

本阶段可以回答：在排除已确认异常点后，两个测量场景的相对总多径功率是否随水平距离呈现对数距离趋势，以及该趋势周围的 Snapshot 级波动有多大。

本阶段不能单独证明：

- 截距是绝对 1 m 路径损耗；
- 残差标准差是纯粹的阴影衰落标准差；
- Scenario I 与 Scenario II 的差异只由 UAV 高度造成；
- 未校准的相对功率可以直接用于链路预算。

后续小尺度衰落、PDP/时延扩展和 Doppler 分析也应继续使用同一个 clean dataset；被排除的四个 Snapshot 作为独立异常事件保留，不恢复到正常状态样本中。
