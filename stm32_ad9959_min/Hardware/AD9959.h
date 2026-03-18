#ifndef __AD9959_H
#define __AD9959_H

#include <stdint.h>
#include "stm32f10x.h"

/* 引脚定义 */
#define AD9959_CS_PORT      GPIOB
#define AD9959_CS_PIN       GPIO_Pin_12
#define AD9959_SCLK_PORT    GPIOB
#define AD9959_SCLK_PIN     GPIO_Pin_13
#define AD9959_SDIO0_PORT   GPIOB
#define AD9959_SDIO0_PIN    GPIO_Pin_15
#define AD9959_UPDATE_PORT  GPIOB
#define AD9959_UPDATE_PIN   GPIO_Pin_14
#define AD9959_RST_PORT     GPIOB
#define AD9959_RST_PIN      GPIO_Pin_8
#define AD9959_PDN_PORT     GPIOB
#define AD9959_PDN_PIN      GPIO_Pin_9

#define CH0 0x10
#define CH1 0x20
#define CH2 0x40
#define CH3 0x80

void AD9959_Init(void);
void IO_Update(void);
void AD9959_EnableChannel(uint8_t ch);
void AD9959_Setwavefrequency(uint32_t f);

#endif
