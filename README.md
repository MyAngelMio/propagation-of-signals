# Group 5 · UAV 空对地无线信道统计建模

**进度截至 Phase 5.3。** 已在 MATLAB R2026b 运行确定性重建和第一版完整 Snapshot 重采样生成器。审查已完成，下面 16 项仍待逐项验收。建议先读[完整审查报告](report/project_audit_phase0_to_5_3.md)，再看[模型设计](phase5_3_model_design.md)和[验证记录](phase5_3_validation_report.md)。

## 已完成的工作

| 阶段 | 成果 |
|---|---|
| 0–2 | [任务与数据核对](report/phase0_project_check.md)、MPC 配对、逐快照特征、异常事件归档与 [clean 数据](results/tables/phase2_snapshot_features_clean.csv) |
| 3 | [按水平距离拟合相对功率](report/phase3_large_scale_propagation.md)，两个场景的指数分别为 2.01946 和 1.96824 |
| 4.1–4.5 | PDP、包络拟合、Doppler 谱与模型 ACF、频率相关性、[带宽专项诊断](phase4_4_diagnosis/phase4_4_coherence_bandwidth_diagnosis.md)、[综合分析](phase4_5/phase4_5_small_scale_characterization_report.md) |
| 5.1–5.2 | [参数与单位契约](phase5_1_interface_specification.md)、[单个实测 Snapshot 的时频响应重建](model/reconstructChannel.m) |
| 5.3 | [统计生成器](model/generateStatisticalChannel.m)，两个场景各有 1000 次可追溯的抽样结果 |

两组均为 2.5 GHz 全向天线。I 为 25 m，84 行中排除原编号 17，保留 83 行。II 为 90 m，60 行中排除 16、22、45，保留 57 行。每行的 15 条复幅度、时延、频移始终一起抽取。原件在 [data/raw](data/raw)，[四个异常事件](results/tables/phase2_snapshot_features_excluded.csv)已获教授确认，不插值，不另删弱径。

**当前模型的用途**是按场景抽取多径结构，用目标水平距离调整相对功率。只支持场景实测距离范围。源时延和 Doppler 保持原值，尚不能据此预测指定位置的绝对到达时间或局部频移。1000 次抽样不会增加独立实测样本数量。

## 剩余工作与优先级

编号对应审查报告，以下均未关闭。先讨论 01、02，等待教师说明期间可以并行处理 03、04。

### 优先处理

- [ ] **01 时延零点**　II 的 57 行平均时延均小于水平距离除以光速。核实同步参考，确认前仅解释文件参考下的时延。
- [ ] **02 距离条件**　明确第一版只调整功率。若组内要求位置预测，再决定如何保留距离关联并用留出距离段验证。
- [ ] **03 带宽字段**　逐行表的 RuleOfThumb_k 错填 Hz，涉及 140 行。分开无量纲 0.2、Hz 和 MHz，核对 MAT 与 CSV。
- [ ] **04 带宽图漏点**　恢复 3.1867 和 38.7457 MHz 两个交点，标明 I 仅 2/83、II 0/57 解析，补画真正的代表曲线。未解析值保持 NaN。

### 重要复核

- [ ] **05 包络拟合**　完整数据支持 Rician，但 II 留出最低包络时 AIC 排序改变。补充敏感性说明，保留原样本。K 仅是有效拟合参数。
- [ ] **06 Doppler 和时间相关**　区分行内扩展、位置间中心变化、等权与全功率平均。II 全功率方差约 95.3% 来自位置间均值变化。
- [ ] **07 历史数字**　校正 Phase 2 全量中位数和 20 dB 比较方向，补 Phase 3 排除前后拟合对照。
- [ ] **08 课程依据**　核实 0.2 的依据、相位参考、测量与业务带宽。课件的 9 MHz 帧配置不能直接当作估计器有效带宽。
- [ ] **09 清洗流程**　分开候选标志与批准名单，验证失败时停止输出。
- [ ] **10 输入验证**　拒绝重复场景和 NaN 编号。负测试只改变一个字段，检查具体失败原因。
- [ ] **11 生成器输入**　拒绝复数距离和非法种子，确保缩放系数为正实数。
- [ ] **12 生成器验证**　从生成的 MPC 独立回算统计量，覆盖错配、非零时间和频偏，避免仅按编号查回原值。

### 提交前整理

- [ ] **13 统计口径**　统一均值、中位数、四分位算法，避免把最佳分布写死。
- [ ] **14 对比图**　纠正 Rician CDF 右端强制归一化，经验 CDF 用阶梯图，统一坐标和分箱。
- [ ] **15 文件组织**　消除单场景 MAT 中混入其他场景的 cell，核对场景标识，修正验证失败分支。
- [ ] **16 最终交付**　从新克隆副本完成端到端复现，核对报告数字和图表，整理最终研究报告、参数、代码、资源及答辩依据。

## 组员本地接手

在仓库根目录打开 MATLAB。两个大 CSV 用 ZIP 保存，Phase 4.4 合并 MAT 分为四段。首次运行以下命令恢复原文件，已有文件会跳过。无需 Git LFS。

```matlab
for name = ["phase4_3_snapshot_model_acf","phase4_4_snapshot_frequency_correlation"]
    stem = fullfile("results","tables",name);
    if ~isfile(stem+".csv"), unzip(stem+".zip",fileparts(stem)); end
end
target = fullfile("data","processed","phase4_4_frequency_correlation_coherence_bandwidth.mat");
if ~isfile(target)
    bytes = uint8([]);
    for j = 0:3
        fid = fopen(target+compose(".part%02d",j),"rb");
        assert(fid>=0)
        bytes = [bytes; fread(fid,Inf,"*uint8")];
        fclose(fid);
    end
    assert(numel(bytes)==52495214)
    fid = fopen(target,"wb");
    fwrite(fid,bytes,"uint8");
    fclose(fid);
end
addpath("src","model")
p = channelModelParameters();
check = phase5_1_validation_test(pwd);
assert(check.ok)
```

旧报告中的本机路径仅供追溯。若要从原始数据重跑，在单独副本中按顺序运行以下入口，主程序会覆盖同名结果。教师示例默认使用其他高度，正式入口是 src/main.m。

```matlab
addpath("src","model")
main
phase2_main
phase3_main
phase4_1_main
phase4_2_main
phase4_3_main
phase4_4_main
phase4_4_coherence_bandwidth_diagnosis_main
phase4_5_main
check = phase5_1_validation_test(pwd);
phase5_2_main
results = phase5_3_main(pwd);
assert(results.validation.ok)
```

**给接手的 GPT**　先读本页和审查报告，再按组员指定的编号逐项处理。每次记录修改文件、验证方法、误差和影响范围。保留原始 MAT、历史基线与四个排除事件。时延只从 μs 转秒一次，局部时间与测量时间戳分开。确定性重建直接用原 alpha，统计生成仅乘一次目标与源大尺度增益比的平方根。不要引入随机相位、额外阴影项或几何 LOS 假设。
