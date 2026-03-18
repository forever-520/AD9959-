#include "Timer.h"
#include "Delay.h"
#include "AD9959.h"

int main(void)
{
    uint32_t freq = 500000;

    Timer_Init();
    Delay_Init();

    AD9959_Init();

    AD9959_EnableChannel(CH0);
    AD9959_Setwavefrequency(1000000);

    AD9959_EnableChannel(CH1);
    AD9959_Setwavefrequency(5000000);

    AD9959_EnableChannel(CH2);
    AD9959_Setwavefrequency(10000000);

    AD9959_EnableChannel(CH3);
    AD9959_Setwavefrequency(5000000);

    while (1)
    {
        Delay_ms(2000);
        freq += 500000;
        if (freq > 10000000)
            freq = 500000;
        AD9959_EnableChannel(CH0);
        AD9959_Setwavefrequency(freq);
    }
}
