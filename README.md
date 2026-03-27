# AD9959 DDS 信号发生器

这个仓库同时整理了两条 AD9959 控制实现线：

- `STM32` 最小驱动版本，适合快速起波、寄存器配置与单片机侧验证
- `FPGA / Altera / Quartus` 版本，适合板级时序控制、双通道同步切频与后续多通道扩展

`main` 分支作为总入口，保留 STM32 版本代码与项目说明。
FPGA 版本放在独立分支中，避免两套工程结构和构建产物互相干扰。

## 分支说明

| 分支 | 内容 |
|------|------|
| `main` | 仓库入口说明 + `stm32_ad9959_min/` STM32 最小驱动 |
| `codex/fpga-altera` | FPGA / Altera / Quartus AD9959 工程 |

## 项目结构

`main` 分支当前包含：

```text
stm32_ad9959_min/   STM32F103C8T6 最小驱动（硬件 SPI2）
README.md           仓库总说明，包含 STM32 与 FPGA 两条实现线
```

如果要查看 FPGA 版本，请切换到：

```bash
git checkout codex/fpga-altera
```

## STM32 版本

### 硬件

- MCU: `STM32F103C8T6` (`72 MHz`, 标准库)
- DDS: `AD9959` 模块（`25 MHz` 参考时钟，`20` 倍频到 `500 MHz`）
- 通信: 硬件 `SPI2`（`1Line_Tx`, `2.25 MHz`）

### 引脚分配

| 信号 | 引脚 | 说明 |
|------|------|------|
| `CS` | `PB12` | 片选 |
| `SCLK` | `PB13` | SPI 时钟 |
| `SDIO0` | `PB15` | SPI 数据 |
| `IO_UPDATE` | `PB14` | 寄存器锁存 |
| `RESET` | `PB8` | 硬件复位 |
| `PDN` | `PB9` | 掉电控制 |
| `SDIO3` | `GND` | 默认单线 SPI 模式下必须接地 |

### 重要说明

`SDIO3` 在默认单线 SPI 模式下作为 `SYNC_I/O` 功能。若悬空，噪声可能产生随机上升沿，导致 SPI 写入被中断，所以必须接地。

### 功能

- 4 通道独立频率输出
- 幅度控制
- 相位控制
- 动态调频

### 快速开始

```c
AD9959_Init();
AD9959_EnableChannel(CH0);
AD9959_Setwavefrequency(1000000);  // CH0 输出 1 MHz
```

## FPGA / Altera 版本

FPGA 版本位于 `codex/fpga-altera` 分支，当前是基于 `Quartus II 13.0 SP1` 的 `EP4CE10F17C8` 工程，面向 AD9959 的最小 bring-up 与双通道同步循环输出验证。

### 当前特性

- 基于 `Cyclone IV E / EP4CE10F17C8`
- 最小控制链路：`RESET / IO_UPDATE / CS / SCLK / SDIO0 / PDN`
- 已实现双通道同步循环切频基线
- 适合继续扩展频率表参数化、相位/幅度控制和多通道功能

### FPGA 版本查看方式

```bash
git checkout codex/fpga-altera
```

切换后可查看 Quartus 工程、约束文件和 RTL 源码。
