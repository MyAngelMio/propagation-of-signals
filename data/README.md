# 数据说明

## Group 5 数据映射

| 文件 | 场景 | 高度 | 频率 | 天线 |
|---|---|---:|---:|---|
| `raw/Scenario_I/Omnidir_ScnI_freq2500_height25m_pindv0.mat` | Scenario I | 25 m | 2500 MHz | Omnidirectional |
| `raw/Scenario_II/Omnidir_ScnII_freq2500_height90m_pindv0.mat` | Scenario II | 90 m | 2500 MHz | Omnidirectional |

## 数据结构及已执行的检查

MAT 文件中的主要变量来自 `clusteringAnalysisResults`：

- `N`：每个 Snapshot 的 MPC 数量；
- `dvecm`：水平距离，单位 m；
- `tsm`：测量时间，单位 s；
- `asm`：复数幅度系数，自然单位；
- `tausm`：多径时延，单位 μs；
- `vsm`：Doppler 频率，单位 Hz。

按原始距离和测量时间稳定分组，逐径核对五列配对。两场景分别 84/60 行，每行 15 径；教授确认的异常原编号为 I #17，II #16、22、45。clean 数据 83/57 行。时延保留文件零点，模型接口只转换一次到秒。

单场景 `processed/phase2_features_scenario_*.mat` 的 cleanMPCData 和 excludedMPCData 各是一个结构体，含 scenarioId 和 flightHeight_m，不再是累计 cell。集中 MAT 仍是两场景 cell 集合。请用 loadPhase2CleanDataset 或 loadCleanMPCData 加载，匹配场景、原编号、水平距离及测量时间，勿直接假定首格所属场景。历史无标签文件通过特征表的复合键唯一匹配。

原始文件请只读保留。生成结果与复现方式见[根目录说明](../README.md)。

