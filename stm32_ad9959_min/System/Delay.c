/**
 ******************************************************************************
 * @file    Delay.c
 * @brief   延时函数实现
 * @note    基于SysTick的精确延时
 ******************************************************************************
 */

#include "Delay.h"
#include "Timer.h"  // 使用GetTick()函数

/**
 * @brief  延时初始化函数
 * @param  None
 * @retval None
 * @note   兼容性函数，实际初始化由Timer_Init()完成
 */
void Delay_Init(void)
{
    // 空函数，兼容旧代码
    // 实际的SysTick初始化在Timer_Init()中完成
}

/**
 * @brief  毫秒延时函数
 * @param  ms: 延时时间（单位：毫秒）
 * @retval None
 * @note   基于SysTick计数器的精确延时
 */
void Delay_ms(uint32_t ms)
{
    uint32_t start = GetTick();
    
    // 等待指定时间
    while((GetTick() - start) < ms);
}

/**
 * @brief  微秒延时函数
 * @param  us: 延时时间（单位：微秒）
 * @retval None
 * @note   基于72MHz系统时钟的软件延时
 */
void Delay_us(uint32_t us)
{
    volatile uint32_t i;

    // 72MHz系统时钟，每次循环约1us
    while(us--)
    {
        i = 9;  // 根据72MHz时钟调整
        while(i--);
    }
}
