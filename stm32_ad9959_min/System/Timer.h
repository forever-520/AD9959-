/**
 ******************************************************************************
 * @file    Timer.h
 * @brief   定时器管理模块头文件
 * @note    提供1ms系统节拍功能
 ******************************************************************************
 */

#ifndef __TIMER_H
#define __TIMER_H

#include <stdint.h>

/**
 * @brief  初始化SysTick定时器
 * @param  None
 * @retval None
 * @note   配置SysTick产生1ms周期的中断
 */
void Timer_Init(void);

/**
 * @brief  获取系统运行时间
 * @param  None
 * @retval 系统启动后经过的毫秒数(ms)
 * @note   32位计数器，约49.7天后溢出
 */
uint32_t GetTick(void);

#endif
