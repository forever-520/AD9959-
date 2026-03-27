# DDS Test

## What This Is

这是一个基于 `EP4CE10F17C8` 与 Quartus 13.0 SP1 的 AD9959 最小控制工程，用来在 Cyclone IV E 板卡上稳定完成 AD9959 上电初始化、双通道输出与自动循环扫频验证。项目当前定位不是通用 DDS 平台，而是一个可反复编译、可上板验证、便于逐步扩展的硬件控制基线。

## Core Value

上电后稳定驱动 AD9959，让 `CH0` 和 `CH1` 以预设频率表可靠输出波形。

## Requirements

### Validated

- [x] FPGA 通过 `RESET / IO_UPDATE / CS / SCLK / SDIO0 / PDN` 最小控制链路驱动 AD9959 出波
- [x] 工程可在 `Quartus II 13.0 SP1` 下针对 `EP4CE10F17C8` 进行编译与约束管理

### Active

- [ ] 双通道 `CH0 + CH1` 自动循环输出预设频率表
- [ ] 保持最小接线方案，避免引入不必要的控制引脚复杂度
- [ ] 明确硬件上电与接线边界，减少“程序正常但硬件无响应”的排障时间

### Out of Scope

- 四路独立相位/频率/幅度控制 - 先把双通道最小闭环做稳，再扩展
- 上位机交互、串口配置或按键界面 - 当前阶段先聚焦板级稳定出波
- 通用可复用 DDS IP 封装 - 当前工程优先保证硬件验证效率

## Context

- 当前工程路径：`E:\fpga_class\quartus\dds_test`
- 目标器件：`EP4CE10F17C8`
- 工具链：`Quartus II 13.0 SP1`
- 顶层文件：[`src/dds.v`](E:/fpga_class/quartus/dds_test/src/dds.v)
- 当前实现采用单文件最小状态机，直接完成 AD9959 上电复位、寄存器写入与双通道扫频切换
- 目前已知硬件经验：
  - AD9959 的 `PDN` 必须稳定拉低
  - `SDIO3` 不应悬空，模块侧建议接地
  - `PS0~PS3` 需保持固定低电平模式
  - AD9959 没有和 FPGA 一起稳定上电时，容易出现看似程序问题的异常行为

## Constraints

- **Device**: 必须匹配 `EP4CE10F17C8` - 板上实际芯片已确定
- **Toolchain**: 必须兼容 `Quartus II 13.0 SP1` - 当前板卡与工程环境已固定
- **I/O**: 使用当前工程的 `2.5 V` I/O 配置 - 需要延续现有板级约束
- **Hardware Bring-up**: 先保留最小控制线 - 减少接线变量，优先验证时序与初始化链路
- **Verification**: 以实板波形为准 - 仿真只能辅助，不替代 AD9959 实测

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| 使用独立 `dds_test` 工程作为新基线 | 旧工程迁移历史较复杂，约束与逻辑多次改动后不利于继续定位问题 | `✓ Good` |
| 当前顶层保持单文件最小状态机 | 先降低变量数量，让硬件 bring-up 更直接 | `✓ Good` |
| 先做双通道不同频率同步循环 | 能同时验证通道切换与频率更新链路，又不至于一次扩到四路 | `— Pending` |
| 暂不引入相位/幅度控制 | 先保证频率链路与双通道稳定，避免调试面过大 | `✓ Good` |

---
*Last updated: 2026-03-27 after GSD project initialization*
