# 数据说明

## Group 5 数据映射

| 文件 | 场景 | 高度 | 频率 | 天线 |
|---|---|---:|---:|---|
| `raw/Scenario_I/Omnidir_ScnI_freq2500_height25m_pindv0.mat` | Scenario I | 25 m | 2500 MHz | Omnidirectional |
| `raw/Scenario_II/Omnidir_ScnII_freq2500_height90m_pindv0.mat` | Scenario II | 90 m | 2500 MHz | Omnidirectional |

## 计划中的结构检查

MAT 文件中的主要变量来自 `clusteringAnalysisResults`：

- `N`：每个 Snapshot 的 MPC 数量；
- `dvecm`：水平距离，单位 m；
- `tsm`：测量时间，单位 s；
- `asm`：复数幅度系数，自然单位；
- `tausm`：多径时延，单位 μs；
- `vsm`：Doppler 频率，单位 Hz。

后续重组时必须保持每个元素在 `dvecm`、`tsm`、`asm`、`tausm` 和 `vsm` 之间的对应关系，并按照 `N` 验证 Snapshot 与 MPC 的边界。

