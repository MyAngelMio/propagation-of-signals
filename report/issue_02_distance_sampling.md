# 02 目标距离与多径结构

## 诊断与取舍

第一版满足场景级 Bootstrap 要求。缺口在于把它用于位置预测时，全场景抽样概率与目标距离无关。同一个种子在不同目标距离下抽到相同行。幅度乘以公共正实数后，归一化路径功率不变，因而功率加权时延、Doppler 的均值和扩展均不变。

[原审查 02](project_audit_phase0_to_5_3.md) 中，距离与文件平均时延的相关系数为 0.9998 和 0.9994。近到远三组的平均 Doppler 中位数在 I 为 50.97、51.43、49.78 Hz，在 II 为 −33.16、−42.66、−43.67 Hz。距离能帮助挑选时延结构，但频移还取决于运动速度和路径方向。两次飞行不足以隔离这些因素。

1. **全场景抽样**保留为默认模式，适合复现原结果和比较场景总体分布。
2. **距离近邻抽样**适合研究实测路线附近的条件分布。按水平距离差绝对值选最近 K 行，同距按 clean 行号排序，等概率有放回抽取整行。K 是用户选择的样本数，与 Rician K 无关。候选集随距离分段变化，不保证平滑或连续轨迹。
3. **几何重定位**暂不采用。把 (d−dᵢ)/c 加到所有路径不能还原各径实际路程，也不改变 RMS 扩展。[零点尚未确认](issue_01_delay_reference.md)，速度矢量与逐径方向也未建立，不能凭距离修正 Doppler。

两种模式都只乘一次 √(G目标/G源)，不重配路径。近邻模式只改变被抽到的概率，不修改选中行的时延、频移和测量时间。候选行越少，重复率越高；K=1 时没有抽样多样性。相邻距离仍可能对应不同环境。

## 调用

在项目根目录运行。以下 K=8 用于示例，不代表最优值。

```matlab
addpath model
p = channelModelParameters(pwd);
q = struct('targetDistance_m',215,'numRealizations',1000, ...
    'localTime_s',0,'frequencyOffset_Hz',0,'randomSeed',42);
base = generateStatisticalChannel(p,"Scenario II",q);
q.samplingMode = "nearest";
q.neighborCount = 8;
[g,info] = generateStatisticalChannel(p,"Scenario II",q);
disp(info.maxCandidateGap_m)
disp(g.sourceMinusTarget_m(1:5))
```

目标距离范围以 clean 的 snapshotDistance_m 最小和最大值为准。Phase 3 参数端点存在小数舍入，例如 I 的下界 22.7693177294999 m 曾导致实际下界 22.769317729499893 m 被拒。调用端要取边界时请直接读取 clean 列。info.candidateCleanRows 给出候选行。distanceConditionsSampling 表示是否缩小抽样池，targetDistanceAdjustsDelay 和 targetDistanceAdjustsDoppler 均为 false，表示没有直接改写路径。

## 连续距离段留出验证

MATLAB R2026b Update 3。按水平距离排序，以 ceil(7×排名/N) 分为七段。轮流整段移除第 2–6 段之一，仅从其余六段取样，首尾不作测试以避免外推。I、II 分别评估 60、40 个目标。仅验证选样分布，不评估功率模型。四项均与公共功率缩放无关。

对每个留出值 y 和等权候选值 X，精确计算 CRPS = E|X−y| − ½E|X−X′|，其中 X′ 为同分布独立抽样。报告逐目标平均，越低越好，只能在同场景同列比较。未使用模拟次数增加样本量。

| 场景 / 候选 | 文件平均时延 μs | RMS 时延扩展 μs | 平均 Doppler Hz | Doppler 扩展 Hz |
|---|---:|---:|---:|---:|
| I 全训练集 | 0.306553 | 0.031881 | 0.908928 | 1.066204 |
| I 4 | 0.081404 | 0.026097 | 0.952886 | 0.947615 |
| I 8 | 0.089184 | 0.024503 | 1.007829 | 0.895564 |
| I 12 | 0.091176 | 0.022156 | 1.182313 | 0.851362 |
| II 全训练集 | 0.169558 | 0.013246 | 2.645944 | 0.715533 |
| II 4 | 0.047825 | 0.012385 | 1.996138 | 0.927933 |
| II 8 | 0.050198 | 0.010913 | 1.948587 | 0.719010 |
| II 12 | 0.052647 | 0.010590 | 1.661528 | 0.675465 |

两场景的时延指标都改善。I 的平均 Doppler 三种近邻设置均退步，扩展均改善。II 的平均 Doppler 均改善，但扩展仅 K=12 改善。若希望 II 四项兼顾，可先试 12；I 研究平均 Doppler 时保留全场景基线。不要分别抽取不同池的时延和频移。比较使用同一条路线，不能视作独立飞行验证。

## 回归记录

运行 [phase5_distance_sampling_test](../model/phase5_distance_sampling_test.m) 和 [phase5_delay_reference_test](../model/phase5_delay_reference_test.m) 均通过。两场景默认种子的 1000 行序列与原抽样规则一致。K=8 时在最短、中位、最远距离分别生成 1000 次并重复，逐行核对来源和配对，按每个被抽中行检查 Phase 5.2 复响应缩放。三处最大候选距离差 I 为 47.704、22.391、25.067 m，II 为 27.928、22.503、46.740 m。边缘邻域较宽，不宜解释为精确位置。K=1 同距功率比为 1，越界 1 μm 和非法邻居数均被拒绝。历史输出未重写。
