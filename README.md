# AD9959 DDS 信号发生器

STM32 / FPGA 双平台控制 AD9959 四通道 DDS 模块。

## 项目结构

```
stm32_ad9959_min/   STM32F103C8T6 最小驱动（硬件SPI2）
fpga/               FPGA 控制版（待添加）
```

## STM32 版本

### 硬件
- MCU: STM32F103C8T6 (72MHz, 标准库)
- DDS: AD9959 模块 (25MHz参考时钟, 20倍频=500MHz)
- 通信: 硬件 SPI2 (1Line_Tx, 2.25MHz)

### 引脚分配

| 信号 | 引脚 | 说明 |
|------|------|------|
| CS | PB12 | 片选 |
| SCLK | PB13 | SPI时钟 |
| SDIO0 | PB15 | SPI数据 |
| IO_UPDATE | PB14 | 寄存器锁存 |
| RESET | PB8 | 硬件复位 |
| PDN | PB9 | 掉电控制 |
| **SDIO3** | **接GND** | **必须接地！** |

### 重要：SDIO3 必须接地

AD9959 的 SDIO3 在默认单线 SPI 模式下作为 SYNC_I/O 功能。浮空时噪声会产生随机上升沿，导致 SPI 写入被中断。**不接地会导致通信随机失败。**

### 功能
- 4通道独立频率输出 (最高约200MHz)
- 幅度控制 (0~1023)
- 相位控制 (0~16383, 对应0°~360°)
- 动态调频

### 快速开始

```c
AD9959_Init();
AD9959_EnableChannel(CH0);
AD9959_Setwavefrequency(1000000);  // CH0 输出 1MHz
```
