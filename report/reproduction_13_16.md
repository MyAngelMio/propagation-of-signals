# 审查 13–16｜复现与验收

运行环境 Windows，MATLAB 26.2.0.3476561（R2026b Update 3）。2026-12-16 本地复现记录从 10:25:31 至 10:27:11，约 100 秒。MATLAB 的 requiredFilesAndProducts 静态分析只列出 MATLAB。无需联网拟合或下载数据。运行入口见 [README](../README.md)，结果见[总报告](group5_final_report.md)。

## 13 统计口径

Phase 4.4、4.5、5.3 共用 [sampleQuantile](../src/sampleQuantile.m)。将有限观测升序排列，位置为 1+(N−1)p，两相邻值线性插值。IQR 是 Q3−Q1，不是区间本身。严格 Bc50 只在有交点的子集中汇总，不为未解析行填值。

| 核对项 | I | II |
|---|---:|---:|
| 行内 RMS Doppler 均值 / 中位数 Hz | 3.50834 / 3.05901 | 1.95568 / 1.62197 |
| 行内 RMS Doppler 的 Q1 / Q3 Hz | 2.39150 / 4.26118 | 1.20280 / 2.45185 |
| 实测 RMS 时延扩展 IQR μs，旧 → 新 | 0.094517 → 0.093702 | 0.040235 → 0.039282 |
| 功率距离比测试，更新后的理论值 | 0.1429701 | 0.1737284 |

功率比测试用距离 Q1、Q3，两端距离也随插值约定变化。两组实际功率比与新理论值最大差 1.95×10⁻¹⁶ 以内。审核标签来自 [envelope_review.csv](../src/envelope_review.csv)，程序核对候选、样本数、收敛和 AIC/BIC/KS/自助法排名。故意改变胜者的 AIC 后会报 ReviewRequired，禁止自动沿用旧结论。若分析样本或准则变动，先重新审阅 Phase 4.2。

## 14 图表

[CDF](../phase5_3/figures/phase5_3_normalized_envelope_cdf.png)按相同横坐标合并经验概率跳跃。对共同绘图区间右端到无穷独立积分，尾概率分别为 0.00026664、0.00076323；与绘制曲线的剩余概率差均小于 1e−7。旧审查使用不同横轴终点，尾概率不能直接对照。[时延](../phase5_3/figures/phase5_3_rms_delay_spread_distribution.png)与 [Doppler](../phase5_3/figures/phase5_3_doppler_spread_distribution.png)均在同一指标内跨场景共用 20 个箱，各直方图总概率为 1。各对图回读比较了坐标限与刻度。

分布验证用样本中位距离 281.139 / 215.302 m，各 1000 次，种子 20261211 / 20261212。局部时间图使用距离区间中点 269.034 / 228.866 m，种子 20261251 / 20261252，每条曲线标注源编号。Phase 4.2 每场景 300 次参数自助，基础种子 20261211 加场景序号 1、2，再加 1000 倍候选序号 1、2、3。

## 15 文件身份

已将项目内 Phase 2 单场景文件迁移为两个独立结构体，集中 MAT 仍为两场景 cell。迁移前在仓库外生成历史备份。原始及 clean 行不变。回归测试检查清洗及排除行、颠倒场景顺序、单独破坏编号/距离/时间，以及 PDP 验证失败时是否报告 MaxNormalizedPDPsumError。旧文件中的混装 cell 不再作为单场景输入。

## 16 端到端

新建本地 Git 克隆，提交基线 3f0fc61 仅含初始 README，另外复制本轮未提交的 src、model 下的 .m、两份 data/raw MAT 和 reproduce_group5.m。未复制旧的分析 MAT、分片、结果表或图。此验收覆盖当前源码，**不表示 GitHub 远程已同步**。远程发布后仍需在组员机器按 README 再验一次。

1. [入口](../reproduce_group5.m)执行 main → phase2_main → phase3_main → phase4_1_main 至 phase4_4_main → 带宽诊断及回读 → phase4_5_main。
2. phase5_1_validation_test 的 report 自动保存到 model/phase5_1_validation_run.mat，然后运行 phase5_2_main、phase5_3_main。阶段主程序会在副本中写出 CSV、MAT 和图像。
3. [13–15 回读检查](../src/review_exports_13_15.m)、[09–12 验证](../model/review_regression_09_12.m)、时延和距离测试全部通过后才保存[复现凭据](../results/reproduction_receipt.mat)。如失败，保留首个错误，在新空目录重试，不混用半成品。05–07 影响度复算可单独执行 review_statistics_05_07，不改正式基线。
4. 复现与工作区 11 张关键 CSV 的 SHA-256 全部相同：Phase 2 clean，Phase 3 模型汇总，4.1 逐行特征，4.2 拟合，4.3 Doppler 汇总，4.4 逐行带宽，4.5 参数及场景两表，5.2 零点响应，5.3 统计及验证两表。MAT 和 FIG 可能包含时间、路径或图形元数据，通过读回字段和曲线验证，不要求字节相同。

提交前请核实成员署名、课程提交格式和测量数据共享范围。原始时延零点及估计带宽仍待教师说明。未替小组提交或发布。
