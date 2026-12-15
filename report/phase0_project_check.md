# Phase 0 项目检查报告

检查日期：2026-12-09  
MATLAB：本机 MATLAB R2026b  
项目：Group 5 — UAV 无线信道统计建模

## 1. 检查范围

本阶段检查了：

- 当前工作目录和已建立的 Group 5 项目目录；
- 老师提供的 MATLAB 数据访问示例；
- Group 5 的两个原始 MAT 文件；
- 课程 Theory Slides、Practice Slides 中与项目相关的理论和要求；
- assignment 中 Group 5 的数据分配；
- 后续 MATLAB 程序的组织方案。

原始测量文件只读检查，没有修改原始文件内容。

## 2. Group 5 数据分配

根据 assignment：

| 场景 | 文件 | UAV 高度 | 频率 | 天线 |
|---|---|---:|---:|---|
| Scenario I | `Omnidir_ScnI_freq2500_height25m_pindv0.mat` | 25 m | 2.5 GHz | Omnidirectional |
| Scenario II | `Omnidir_ScnII_freq2500_height90m_pindv0.mat` | 90 m | 2.5 GHz | Omnidirectional |

两个文件已归档到：

```text
data/raw/Scenario_I/
data/raw/Scenario_II/
```

## 3. 当前目录检查

当前项目目录为：

```text
Group5_UAV_Channel_Model/
├── data/
│   ├── raw/Scenario_I/
│   ├── raw/Scenario_II/
│   └── processed/
├── src/
├── results/
│   ├── figures/
│   └── tables/
├── report/
├── README.md
└── PropagationOfWirelessSignals--CommunicationsProject-MeasurementsAsignmentProposal.txt
```

已保留的参考代码：

```text
src/uavDataAccess_ExamplePropagationOfWirelessSignals.m
```

## 4. MATLAB 示例代码检查结果

示例代码通过以下变量访问数据：

```matlab
load('Omnidir_ScnII_freq2500_height15m_pindv0')

M     = clusteringAnalysisResults.N;
d     = clusteringAnalysisResults.dvecm;
t     = clusteringAnalysisResults.tsm;
alpha = clusteringAnalysisResults.asm;
tau   = clusteringAnalysisResults.tausm;
nu    = clusteringAnalysisResults.vsm;
```

代码和课件给出的物理含义为：

| MATLAB 变量 | 含义 | 单位/类型 |
|---|---|---|
| `N` | 每个 Snapshot 内的 MPC 数量 | 无量纲，标量；本项目为 15 |
| `dvecm` | UAV 与基站的水平距离投影 | m，实数 |
| `tsm` | 测量时间 | s，实数 |
| `asm` | MPC 复数幅度系数 | 自然单位，复数 |
| `tausm` | MPC 时延 | μs，实数；进行 SI 计算时需转换为 s |
| `vsm` | MPC Doppler frequency | Hz，实数 |

示例代码特别说明：每个 Snapshot 有 `M` 个 MPC，`d`、`t`、`alpha`、`tau`、`nu` 的元素必须保持一一对应，不能分别独立排序。

## 5. MAT 文件结构和维度

两个文件均为 MATLAB 5.0 MAT-file，原始文件中包含多个结构体结果，其中本项目主要使用 `clusteringAnalysisResults`。两个文件的核心结构字段一致：

```text
groups
distances
dvecm
tausm
asm
vsm
tsm
filestr
rootpath
useSageEstimates
goAndReturn
ff
N
```

原始 MAT 文件还包含 `caseConstants`、`scenarioConstants`、若干分析参数/常量结构、`generalizedTrajectoriesAnalysisResults`、`statisticalAnalysisResults` 和 `trajectoriesAnalysisResults` 等变量。当前阶段不直接依赖这些附加结果结构。

### 5.1 Scenario I — 25 m

| 项目 | 检查结果 |
|---|---:|
| `N` | 15 MPC/Snapshot |
| Snapshot 数量 `I` | 84 |
| 总记录数 `I × N` | 1260 |
| `dvecm` | `1×1260 double` |
| `tsm` | `1×1260 double` |
| `asm` | `1×1260 double`，复数 |
| `tausm` | `1×1260 double` |
| `vsm` | `1×1260 double` |
| 距离范围 | 22.7693–515.298 m |
| 时间范围 | 97.6651–184.665 s |
| 时延范围 | 0–5.5528 μs |
| Doppler 范围 | −72.8281–74.9999 Hz |
| NaN/Inf | 所有核心变量均为 0 |

### 5.2 Scenario II — 90 m

| 项目 | 检查结果 |
|---|---:|
| `N` | 15 MPC/Snapshot |
| Snapshot 数量 `I` | 60 |
| 总记录数 `I × N` | 900 |
| `dvecm` | `1×900 double` |
| `tsm` | `1×900 double` |
| `asm` | `1×900 double`，复数 |
| `tausm` | `1×900 double` |
| `vsm` | `1×900 double` |
| 距离范围 | 62.1476–395.584 m |
| 时间范围 | 0.665126–61.6651 s |
| 时延范围 | 0.0752406–5.01157 μs |
| Doppler 范围 | −74.9999–74.9541 Hz |
| NaN/Inf | 所有核心变量均为 0 |

## 6. 重组方式验证

根据原始数据排列，正确重组方式是：

```matlab
I = numel(dvecm) / N;

d     = reshape(dvecm, I, N);
t     = reshape(tsm,   I, N);
alpha = reshape(asm,   I, N);
tau   = reshape(tausm, I, N);
nu    = reshape(vsm,   I, N);
```

重组后：

- 每一行代表一个 Snapshot；
- 每一列代表一个 MPC 序号；
- 同一行内的 `d` 完全一致；
- 同一行内的 `t` 完全一致；
- `alpha`、`tau`、`nu` 保持与对应 MPC 的原始配对关系。

验证结果：

| 数据集 | `reshape(I,N)` 行内距离最大范围 | 行内时间最大范围 |
|---|---:|---:|
| Scenario I | 0 | 0 |
| Scenario II | 0 | 0 |

反向使用 `reshape(N,I)` 会破坏 Snapshot 边界，因此后续程序不得采用该方向。

## 7. 时间采样检查

以正确 reshape 后的第一列作为 Snapshot 时间序列检查：

- Scenario I：84 个不同 Snapshot 时间，时间间隔为 1–2 s，中位数为 1 s；
- Scenario II：60 个不同 Snapshot 时间，时间间隔为 1–2 s，中位数为 1 s。

因此，后续 Doppler 分析不能未经检查就把 Snapshot 序列直接当成严格均匀采样信号进行 FFT。应先记录时间间隔，必要时采用非均匀采样方法、分段处理或明确说明近似假设。

## 8. 课程 PPT 中的相关理论和项目要求

### 8.1 项目目标

Theory Slides 的 Communications System Project 部分说明，目标是基于实际 UAV 空对地测量结果建立低空 UAV A2G 信道的统计模型。每位学生获得两次飞行数据，最终需要提交：

- 得到的统计信道模型；
- 模型建立过程和决策依据；
- 模型参数；
- 结果图和结论；
- 可复现的代码及其他使用的资源。

主要位置：Theory Slides PDF 第 232–255 页附近，印刷页码约 216–237。

### 8.2 数据采集背景

课件说明：测量包含两个场景、多个 UAV 水平飞行高度、全向/定向天线和多个载波频率。本项目文件名中的 `freq2500` 对应课件指定的 2.5 GHz 结果，全向天线数据对应 `Omnidir`。

课件还说明，`dvecm` 是水平距离，不能自动等同于包含高度差的三维真实距离；因此本项目第一阶段使用文件提供的水平距离进行分析，报告中应明确这一点。

### 8.3 MPC 与 Snapshot

课件给出的 Snapshot 信道模型为：

\[
h_i(t,\tau)=\sum_{l=1}^{M}\alpha_{i,l}e^{j2\pi\nu_{i,l}t}\delta(\tau-\tau_{i,l})
\]

其中 `M` 为一个 Snapshot 的 MPC 数量，`alpha` 为复数幅度，`nu` 为 Doppler frequency，`tau` 为时延。这个定义是后续功率、PDP、delay spread 和 Doppler 统计量的基础。

主要位置：Theory Slides 第 251 页附近，印刷页码约 233。

### 8.4 大尺度传播

Practice Slides 的 Path Loss 部分给出：

- 需要以距离为横轴分析接收功率/相对功率；
- 自由空间和一般幂律路径损耗模型可用于建立距离—功率关系；
- 若缺少发射功率、天线增益和系统标定信息，不能把相对信道功率直接称为绝对 Path Loss。

主要位置：Practice Slides PDF 第 13–16 页附近，印刷页码约 11–14。

### 8.5 小尺度衰落

Theory Slides 的统计多径部分介绍 Rayleigh、Rician 和 Nakagami 等候选分布。Rician `K` 因子表示 LoS 分量功率与非 LoS 多径功率之比。后续拟合时必须先明确用于拟合的信道增益定义，不能把所有 MPC 的 `abs(alpha)` 简单混合后直接宣称为衰落包络。

### 8.6 时延统计

Practice Slides 给出的 Power Delay Profile 使用 MPC 功率作为权重：

\[
P(\tau)=\sum_l |\alpha_l|^2\delta(\tau-\tau_l)
\]

平均时延和 RMS Delay Spread 使用功率加权计算。对当前数据，应先将 `tausm` 从 μs 转换为 s，再进行 SI 单位计算；绘图时可保留 μs，但坐标轴必须标注单位。

主要位置：Practice Slides PDF 第 65 页附近，印刷页码约 37。

### 8.7 Doppler 统计

课件说明 Doppler 与运动速度、波长和到达方向有关，Doppler spread 是信道时间变化的重要统计量。由于本项目 Snapshot 时间间隔存在 1–2 s 的不规则性，后续不能不加说明地把数据直接进行规则采样 FFT，并把结果解释为真实 Doppler spectrum。

主要位置：Theory Slides 第 104–105、152–158、191–192 页附近；Practice Slides 第 89–99 页附近，印刷页码约 50–51。

### 8.8 课件建议的项目流程

课件建议顺序与本项目计划一致：

1. 复习相关理论；
2. 研究所提供数据的格式；
3. 检查并处理测量数据中的异常元素；
4. 根据理论选择合适的信道模型和参数；
5. 分析数据并估计参数；
6. 复核结果并解释其物理意义；
7. 准备报告和完整文档。

主要位置：Theory Slides 第 255 页附近，印刷页码约 237。

## 9. 后续 MATLAB 代码结构

Phase 1 建议采用以下结构：

```text
Group5_UAV_Channel_Model/
├── data/
│   ├── raw/                       % 原始 MAT，只读
│   ├── processed/                 % 重组数据、质量报告
│   └── README.md
├── src/
│   ├── main.m
│   ├── loadScenarioData.m         % 读取指定 MAT 和元数据
│   ├── reshapeMPCData.m           % 按 I×N 重组并保持字段对应
│   ├── validateScenarioData.m     % 长度、缺失值、Snapshot 一致性
│   ├── calculateChannelMetrics.m  % 功率、平均时延、RMS delay
│   ├── analyzePathLoss.m
│   ├── analyzeFading.m
│   ├── analyzeDelay.m
│   ├── analyzeDoppler.m
│   ├── compareScenarios.m
│   └── saveResults.m
├── results/
│   ├── figures/
│   └── tables/
└── report/
```

建议 `main.m` 只负责配置、调用和保存结果；具体计算放在独立函数中，避免在脚本中重复处理两个场景。

## 10. Phase 0 结论

Phase 0 已完成。当前数据结构明确，两个 MAT 文件均可由 MATLAB R2026b 正常读取，核心变量完整，尺寸与 assignment/项目计划一致，未发现 NaN 或 Inf。

已确认的关键实现约束：

1. Group 5 使用 Scenario I–25 m 和 Scenario II–90 m；
2. `N=15`，Snapshot 数量分别为 84 和 60；
3. 所有 MPC 参数必须使用同一个 `reshape(I,N)` 保持配对；
4. `dvecm` 是水平距离，不能未经说明改称三维距离；
5. `tausm` 的原始单位是 μs，SI 计算前需转换为 s；
6. `abs(alpha).^2` 可以作为相对多径功率，但绝对 Path Loss 需要额外标定信息；
7. 时间序列存在 1–2 s 间隔，Doppler FFT 需要额外处理或明确近似假设；
8. Phase 1 应先实现通用加载和质量检查，再进入统计建模。

