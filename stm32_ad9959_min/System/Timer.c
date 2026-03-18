/**
 ******************************************************************************
 * @file    Timer.c
 * @brief   定时器管理模块实现
 * @note    提供1ms系统节拍功能
 ******************************************************************************
 */

#include "Timer.h"
#include "stm32f10x.h"

// 系统运行时间计数器（毫秒），由SysTick中断每1ms递增
static volatile uint32_t systick_counter = 0;

/**
 * @brief  初始化SysTick定时器
 * @note   配置SysTick产生1ms周期的中断
 *         系统时钟：72MHz
 *         分频系数：72000
 *         中断频率：72MHz / 72000 = 1000Hz（1ms周期）
 */
void Timer_Init(void)
{
    // SysTick时钟源选择：AHB时钟（72MHz）
    SysTick_CLKSourceConfig(SysTick_CLKSource_HCLK);

    // 配置SysTick重装载值：72000-1（产生1ms中断）
    // 计算公式：重装载值 = (时钟频率 / 中断频率) - 1
    // 72MHz / 1000Hz - 1 = 72000 - 1 = 71999
    SysTick->LOAD = 72000 - 1;

    // 清空当前计数值
    SysTick->VAL = 0;

    // 使能SysTick中断
    SysTick->CTRL |= SysTick_CTRL_TICKINT_Msk;

    // 启动SysTick定时器
    SysTick->CTRL |= SysTick_CTRL_ENABLE_Msk;
}

/**
 * @brief  SysTick中断服务函数
 * @note   每1ms触发一次，递增系统时间计数器
 *         此函数需要在stm32f10x_it.c中声明
 */
void SysTick_Handler(void)
{
    systick_counter++;  // 系统时间递增1ms
}

/**
 * @brief  获取系统运行时间
 * @return 系统启动后经过的毫秒数
 * @note   返回值为32位，约49.7天后溢出重新从0开始
 */
uint32_t GetTick(void)
{
    return systick_counter;
}
