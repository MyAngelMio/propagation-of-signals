# Phase 5.1 MATLAB 运行验证报告

## 1. 验证范围

本报告记录 Phase 5.1 新增接口的实际 MATLAB R2026b 运行结果。验证只读取已有数据，并执行参数结构、clean MPC 数据、单位转换和输入合法性检查。

未执行：

- 新的传播特性计算；
- 统计参数重新拟合；
- 确定性信道重建；
- 随机信道生成；
- Phase 1–4.5 结果修改。

## 2. 运行入口

```matlab
projectRoot = string(pwd);
addpath(fullfile(projectRoot, "model"));
report = phase5_1_validation_test(projectRoot);
save(fullfile(projectRoot,'model','phase5_1_validation_run.mat'),'report');
```

实际运行版本：MATLAB R2026b。

## 3. 实际读取的输入文件

| 文件 | 读取内容 |
|---|---|
| `data/processed/phase2_clean_features.mat` | `cleanFeatureTable` |
| `data/processed/phase2_clean_mpc_data.mat` | `cleanMPCData`、clean dataset 元数据 |
| `data/processed/phase3_all_large_scale.mat` | `models`、`referenceDistance_m` |
| `data/processed/phase4_2_envelope_distributions.mat` | `allFitSummary` |
| `data/processed/phase4_3_doppler_temporal_correlation.mat` | `allSummary`、Doppler 参数 |
| `data/processed/phase4_4_frequency_correlation_coherence_bandwidth.mat` | `allSummary`、频率网格参数 |
| `phase4_5/phase4_5_integrated_results.mat` | Phase 4.5 参数一致性核对 |

原始测量文件的来源路径也从 clean MPC 结构体的 `sourceFile` 字段保留并检查存在性。

## 4. 数据加载结果

| 检查项 | Scenario I | Scenario II |
|---|---:|---:|
| UAV 高度 | 25 m | 90 m |
| Clean Snapshot 数量 | 83 | 57 |
| MPC/Snapshot | 15 | 15 |
| alpha 尺寸 | 83×15 | 57×15 |
| alpha 数据类型 | 复数 double | 复数 double |
| distance 尺寸 | 83×15 | 57×15 |
| time 尺寸 | 83×15 | 57×15 |
| tau 原始字段 | 83×15，μs | 57×15，μs |
| tau 标准字段 | 83×15，s | 57×15，s |
| nu 标准字段 | 83×15，Hz | 57×15，Hz |

数据加载接口通过 Snapshot 编号和行数匹配 clean feature table 与 `cleanMPCData` cell，没有仅凭 cell 顺序静默配对。

## 5. 单位和对应关系检查

### 5.1 时延转换

接口执行：

```matlab
tau_s = tau_us .* 1e-6;
```

实际最大转换误差：

| 场景 | `max(abs(tau_s - tau_us*1e-6))` |
|---|---:|
| Scenario I | 0 s |
| Scenario II | 0 s |

### 5.2 MPC 对应关系

验证确认：

- 每个 Snapshot 保留 15 条 MPC；
- `alpha`、`tau_us/tau_s`、`nu_Hz` 的矩阵尺寸完全一致；
- 没有对三类 MPC 向量分别排序；
- Snapshot 编号严格递增；
- Snapshot 内的距离和测量时间一致；
- 同一 Snapshot 的 MPC 没有被拆散为独立随机样本。

### 5.3 参数一致性

接口读取并交叉核对：

- Phase 3 场景高度、Snapshot 数量和距离范围；
- Phase 4.2 Rician K-factor；
- Phase 4.3 Doppler 统计口径；
- Phase 4.4 严格 Bc50 的已解析/未解析数量；
- Phase 4.5 汇总表中的场景参数。

没有发现 Phase 4.5 汇总值与对应 Phase 4 原始结果表不一致的情况。

## 6. 输入验证结果

`validateModelInputs` 正向检查结果：

| 检查 | 结果 |
|---|---|
| 场景参数记录匹配 | 通过 |
| Snapshot 数量匹配 | 通过 |
| MPC 数量为 15 | 通过 |
| alpha 为有限复数 | 通过 |
| 距离为有限正数 | 通过 |
| 时间、Doppler 为有限实数 | 通过 |
| tau 非负且单位明确 | 通过 |
| tau μs 到 s 转换 | 通过 |
| Snapshot 内距离/时间一致 | 通过 |
| Phase 3 参考距离合法 | 通过 |
| Rician K-factor 为正且有限 | 通过 |

负向测试（复核 10）：从完整有效的两场景输入出发，每次只改一个字段或替换一个场景记录，核对预期错误原因。覆盖 NaN 时延、数据及参数场景重复、非有限编号、编号与特征表错位、斜率、截距和距离范围。见[回归记录](report/review_05_to_12.md)。

MATLAB 运行输出摘要：

```text
Phase 5.1 validation passed.
Scenario I: 83 Snapshots x 15 MPC; tau conversion max error 0 s; alpha complex=1.
Scenario II: 57 Snapshots x 15 MPC; tau conversion max error 0 s; alpha complex=1.
Specific negative checks passed: 9.
```

## 7. 数据契约结论

Phase 5 后续实现可以使用以下标准输入：

```text
parameters = channelModelParameters(projectRoot)
data = loadCleanMPCData(scenarioId, projectRoot)
validation = validateModelInputs(parameters, data)
```

其中：

- `data.alpha` 是测量保留的复数路径系数；
- `data.tau_s` 是后续计算唯一使用的时延字段；
- `data.nu_Hz` 是 Doppler 字段；
- 15 条 MPC 必须作为一个 Snapshot 整体保留；
- Scenario I、Scenario II 的参数必须分别读取；
- Phase 3 的 `G_LS(d)` 只能在生成归一化统计信道时乘用一次；
- 不能把 Phase 4.2 的 `H=sum(alpha)` 当作任意频率响应；
- 不能把 Rician K-factor 描述为几何 LOS 比例；
- 不能把未解析的严格 Bc50 用近似 Bc50 填补。

## 8. 结论与阶段边界

Phase 5.1 的参数接口、clean 数据加载和输入验证已经通过 MATLAB R2026b 实际运行验证，满足进入后续 Phase 5.2 的数据契约条件。

本阶段没有创建 `reconstructChannel`、`generateStatisticalChannel` 或 `validateChannelModel` 的实现，也没有开始最终信道生成器开发。
