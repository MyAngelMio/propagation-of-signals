# Group 5 · UAV 空对地无线信道统计建模

**已完成 Phase 0–5.3 的建模、验证和本地交付准备。** 使用 MATLAB R2026b Update 3 从两份原始测量重跑，11 张关键 CSV 与工作区逐字节一致。审查 02–16 已完成项目内处理，01 的绝对时延参考仍待教师确认。项目尚未正式提交课程。

组员入口：[完整复现](#full-run) · [只运行已有模型](#quick-check) · [研究报告与答辩问题](report/group5_final_report.md) · [复现记录](report/reproduction_13_16.md) · [模型接口](phase5_3_model_design.md)

## 尚待确认的问题

| 优先级 | 需要确认 | 当前处理 |
|---|---|---|
| P0 · 教师 | `tausm` 的同步零点、逐行补偿及 `dvecm` 的参考位置是什么？ | II 全部 57 行的平均时延小于水平距离除以光速。保留文件零点，不做绝对测距，不人为平移。见[核验及提问清单](report/issue_01_delay_reference.md)。 |
| P1 · 教师 | 复系数 α 的时间与载波相位参考、SAGE 有效带宽、±75 Hz 是否为估计器搜索边界？ | 以局部 u=0 解释 α，不添加载波相位，不跨行插相位，不裁剪边界路径。9 MHz 是帧配置；0–50 MHz 是模型求值范围。 |
| P1 · 小组 | 实际业务带宽、署名、报告语言、提交格式、测量数据共享范围 | 未指定业务带宽前只给出平坦/频率选择性衰落的条件判断。提交前核对教师最新要求。 |
| P2 · 组员 | 在另一台电脑重跑并记录版本和结果 | 请反馈提交号、MATLAB 版本、receipt.ok 和首个报错。仓库已有的 receipt 是作者记录，不代表本机已复现。 |

严格 Bc50 只在 I 的 #82、#56 有交点，其余 138 行保留 NaN。模型用完整的 140 行多径数据，不按 Bc50 筛样。0.2/στ 只是工程参考。K 是归一化包络拟合参数，不是几何 LOS 功率比例。

## 已完成的工作

| 阶段 | 成果 |
|---|---|
| 0–2 | [任务与数据核对](report/phase0_project_check.md)、MPC 配对、逐快照特征、异常事件归档与 [clean 数据](results/tables/phase2_snapshot_features_clean.csv) |
| 3 | [按水平距离拟合相对功率](report/phase3_large_scale_propagation.md)，两个场景的指数分别为 2.01946 和 1.96824 |
| 4.1–4.5 | PDP、包络拟合、Doppler 谱与模型 ACF、频率相关性、[带宽专项诊断](phase4_4_diagnosis/phase4_4_coherence_bandwidth_diagnosis.md)、[综合分析](phase4_5/phase4_5_small_scale_characterization_report.md) |
| 5.1–5.2 | [参数与单位契约](phase5_1_interface_specification.md)、[单个实测 Snapshot 的时频响应重建](model/reconstructChannel.m) |
| 5.3 | [统计生成器](model/generateStatisticalChannel.m)，两个场景各有 1000 次可追溯的抽样结果 |

两组均为 2.5 GHz 全向天线。I 为 25 m，84 行中排除原编号 17，保留 83 行。II 为 90 m，60 行中排除 16、22、45，保留 57 行。每行的 15 条复幅度、时延、频移始终一起抽取。原件在 [data/raw](data/raw)，[四个异常事件](results/tables/phase2_snapshot_features_excluded.csv)已获教授确认，不插值，不另删弱径。

**当前模型的用途**是按场景抽取多径结构，用目标水平距离调整相对功率。默认从全场景抽样，可选距离近邻模式。只支持场景实测距离范围。源时延和 Doppler 保持原值，尚不能据此预测指定位置的绝对到达时间或局部频移。1000 次抽样不会增加独立实测样本数量。

## 审查清单

[初始审查](report/project_audit_phase0_to_5_3.md)记录修订前的问题。当前进度以下表为准。详见[05–12 记录](report/review_05_to_12.md)和[13–16 记录](report/reproduction_13_16.md)。

### 优先处理

- [ ] **01 时延零点**　[本地核验已通过，待教师确认参考零点](report/issue_01_delay_reference.md)。II 的 57 行平均时延均小于水平距离除以光速。接口已标明文件参考，禁止用于绝对测距。
- [x] **02 距离条件**　[可选近邻抽样与留出验证](report/issue_02_distance_sampling.md)。默认保留场景级基线。近邻改善时延，Doppler 效果因场景和指标而异。
- [x] **03 带宽字段**　[140 行回读测试](src/phase4_4_bandwidth_test.m)通过。无量纲 0.2、Hz 和 MHz 分列，MAT 与 CSV 一致。系数依据仍见 08。
- [x] **04 带宽图漏点**　[逐点图](results/figures/phase4_4/coherence_bandwidth_distribution.png)保留两个交点，I 仅 2/83、II 0/57 解析。单场景图补画代表行，未解析值保持 NaN。

### 重要复核

- [x] **05 包络拟合**　保留全部 clean 样本。II 暂留出 #15 后 AIC 排序改变，K 仅为有效拟合参数。
- [x] **06 Doppler 和时间相关**　已分解两种权重下的方差和 ACF。II 全功率方差的 95.34% 来自位置间中心变化。
- [x] **07 历史数字**　已校正全量中位数和 20 dB 方向，补充全量与 clean 拟合对照。
- [x] **08 课程依据**　0.2 仅是项目参考。9 MHz 为帧配置，估计有效带宽、绝对相位参考和目标业务带宽未确认。
- [x] **09 清洗流程**　候选和批准名单分离，发布前核对原始 15 径、分区及验证状态。
- [x] **10 输入验证**　拒绝重复场景、非法编号与参数，负测试检查具体原因。
- [x] **11 生成器输入**　限制实数、向量、种子范围和正实倍率。
- [x] **12 生成器验证**　由生成 MPC 独立回算，检查错配、时频轴及非零时频复响应。

### 提交前整理

- [x] **13 统计口径**　分列均值、中位数、Q1、Q3、IQR；[审核选择](src/envelope_review.csv)与拟合结果冲突时停止。
- [x] **14 对比图**　保留 Rician 右尾；经验阶梯图、共同分箱与坐标、种子和源编号均已回读。
- [x] **15 文件组织**　单场景只保存本场景，加载时核对复合键，PDP 失败时报告具体检查项。
- [x] **16 本地交付**　新克隆加当前源码及两组 raw 独立复现，11 张表逐字节一致。提交前由组员核对署名、课程要求和远程版本。

## 组员本地接手

先在终端下载最新 main。已有旧副本或个人改动时，建议克隆到新目录，避免未跟踪的旧 MAT 被误用。

```bash
git clone --branch main https://github.com/MyAngelMio/propagation-of-signals.git
cd propagation-of-signals
git rev-parse --short HEAD
```

也可以在 GitHub 选择 Code → Download ZIP 后完整解压。打开新的 MATLAB 会话，将当前目录切换到含 `README.md`、`reproduce_group5.m`、`src`、`model`、`data` 的目录。**完整复现直接跳到[从原始数据重建](#full-run)，不必先解压结果或合并分片。** 以下快速检查仅供想直接使用已有模型的组员。

<a id="quick-check"></a>

### 路线 A：恢复现有结果并快速验证

在仓库根目录打开 MATLAB。两个大 CSV 用 ZIP 保存，Phase 4.4 合并 MAT 分为四段。首次运行以下命令恢复原文件，已有文件会跳过。若从修订 03 前的版本更新，请先将本地旧版合并 MAT 移至备份目录再恢复，避免沿用错误字段。无需 Git LFS。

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
    assert(numel(bytes)==52492552)
    fid = fopen(target,"wb");
    fwrite(fid,bytes,"uint8");
    fclose(fid);
end
addpath("src","model")
phase4_4_bandwidth_test
p = channelModelParameters();
check = phase5_1_validation_test(pwd);
assert(check.ok)
```

<a id="full-run"></a>

### 路线 B：从两份原始 MAT 完整重建（推荐）

以 MATLAB R2026b Update 3 测试，依赖检查只列出 MATLAB，不需要下载新测量或另装统计工具箱。在项目根目录运行以下命令，创建单独的复现目录，不使用旧 MAT、分片或已生成结果。保留完整 src（含审核 CSV）。不要把教师示例作为正式入口。

```matlab
repo = pwd;
assert(isfile('reproduce_group5.m') && isfile('src/envelope_review.csv'))
work = tempname;
mkdir(work);
copyfile('src',fullfile(work,'src'));
mkdir(work,'model');
copyfile('model/*.m',fullfile(work,'model'));
mkdir(work,'data');
copyfile('data/raw',fullfile(work,'data','raw'));
copyfile('reproduce_group5.m',work);
cd(work)
disp(work)
receipt = reproduce_group5();
assert(receipt.ok)
disp(receipt.checks)
disp(work)
cd(repo)
```

[入口](reproduce_group5.m)在已有 results 或 data/processed 时拒绝覆盖。手动运行各阶段主程序会覆盖该目录同名 MAT、CSV、PNG、FIG。复现约需数分钟；最终检查 results/reproduction_receipt.mat。各阶段顺序、种子和故障处理见[复现记录](report/reproduction_13_16.md)。以上不包含上传、修改原始数据或提交课程作业。

**成功判据**：新目录内 `receipt.ok` 为真，`receipt.checks.counts` 为 83、57，每行 15 径；Phase 5.2 检查 140 行；Phase 5.3 每场景生成 1000 次。新输出在 `work` 下的 `results`、`data/processed`、`phase4_4_diagnosis`、`phase4_5`、`phase5_2`、`phase5_3`，验证记录另存于 `model/phase5_1_validation_run.mat`。临时目录可能被系统清理，请及时复制需要保留的结果。

**故障排查**：若报 ExistingOutputs，请回到仓库根目录，重新执行整段路线 B 以创建新目录；若报 ReviewRequired，请核查拟合数据和[审核记录](src/envelope_review.csv)，不要手改标签绕过。若找不到函数，执行 `which main -all`，核查是否误用了旧项目路径。不要用原始测量以外的文件替换 raw，也不要改动四行排除名单。

**给接手的 GPT**　先读本页和审查报告，再按组员指定的编号逐项处理。每次记录修改文件、验证方法、误差和影响范围。保留原始 MAT、历史基线与四个排除事件。时延只从 μs 转秒一次，局部时间与测量时间戳分开。确定性重建直接用原 alpha，统计生成仅乘一次目标与源大尺度增益比的平方根。不要引入随机相位、额外阴影项或几何 LOS 假设。
