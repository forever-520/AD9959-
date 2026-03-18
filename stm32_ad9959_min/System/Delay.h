/**
 ******************************************************************************
 * @file    Delay.h
 * @brief   延时函数头文件
 ******************************************************************************
 */

#ifndef __DELAY_H
#define __DELAY_H

#include <stdint.h>

/**
 * @brief  延时初始化函数
 * @param  None
 * @retval None
 * @note   兼容性函数，可以为空实现
 */
void Delay_Init(void);

/**
 * @brief  毫秒延时函数
 * @param  ms: 延时时间（单位：毫秒）
 * @retval None
 */
void Delay_ms(uint32_t ms);

/**
 * @brief  微秒延时函数
 * @param  us: 延时时间（单位：微秒）
 * @retval None
 */
void Delay_us(uint32_t us);

#endif
