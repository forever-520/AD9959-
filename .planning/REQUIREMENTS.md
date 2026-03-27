# Requirements: DDS Test

**Defined:** 2026-03-27
**Core Value:** 上电后稳定驱动 AD9959，让 `CH0` 和 `CH1` 以预设频率表可靠输出波形

## v1 Requirements

### Hardware Bring-up

- [ ] **DDS-01**: 工程可在 `Quartus II 13.0 SP1` 中针对 `EP4CE10F17C8` 成功编译
- [ ] **DDS-02**: FPGA 通过 `RESET / IO_UPDATE / CS / SCLK / SDIO0 / PDN` 最小控制链路初始化 AD9959
- [ ] **DDS-03**: 模块侧接线约束明确，`PDN / SDIO3 / PS0~PS3` 的硬件要求可复现

### Dual-Channel Output

- [ ] **DDS-04**: `CH0` 输出频率按 `1 / 5 / 10 / 20 MHz` 自动循环
- [ ] **DDS-05**: `CH1` 输出频率按 `2 / 6 / 12 / 24 MHz` 自动循环
- [ ] **DDS-06**: `CH0` 与 `CH1` 使用同一节拍同步切换频点

### Stability

- [ ] **DDS-07**: 上电后无需手动重配寄存器即可稳定进入自动循环状态
- [ ] **DDS-08**: 项目保留清晰的 git 基线与 GSD 文档，便于后续继续扩展与回退

## v2 Requirements

### Advanced Control

- **DDS-09**: 支持单独配置通道相位
- **DDS-10**: 支持单独配置通道幅度
- **DDS-11**: 扩展到四路独立控制
- **DDS-12**: 支持更换频率表或节拍参数而不改主状态机结构

## Out of Scope

| Feature | Reason |
|---------|--------|
| 串口/按键实时改参 | 当前目标是稳定硬件 bring-up，不先引入交互面 |
| PC 上位机控制 | 会把重点从板级验证转移到协议与软件链路 |
| 任意复杂扫频算法 | 先用固定频率表验证双通道链路 |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| DDS-01 | Phase 1 | Pending |
| DDS-02 | Phase 1 | Pending |
| DDS-03 | Phase 1 | Pending |
| DDS-04 | Phase 1 | Pending |
| DDS-05 | Phase 1 | Pending |
| DDS-06 | Phase 1 | Pending |
| DDS-07 | Phase 1 | Pending |
| DDS-08 | Phase 1 | Pending |

**Coverage:**
- v1 requirements: 8 total
- Mapped to phases: 8
- Unmapped: 0 ✓

---
*Requirements defined: 2026-03-27*
*Last updated: 2026-03-27 after GSD project initialization*
