#include "AD9959.h"
#include "Delay.h"

#define AD9959_SPI         SPI2
#define AD9959_SPI_CLK     RCC_APB1Periph_SPI2

#define CS_1()      GPIO_SetBits(AD9959_CS_PORT, AD9959_CS_PIN)
#define CS_0()      GPIO_ResetBits(AD9959_CS_PORT, AD9959_CS_PIN)
#define UPDATE_1()  GPIO_SetBits(AD9959_UPDATE_PORT, AD9959_UPDATE_PIN)
#define UPDATE_0()  GPIO_ResetBits(AD9959_UPDATE_PORT, AD9959_UPDATE_PIN)
#define RESET_1()   GPIO_SetBits(AD9959_RST_PORT, AD9959_RST_PIN)
#define RESET_0()   GPIO_ResetBits(AD9959_RST_PORT, AD9959_RST_PIN)
#define PDN_0()     GPIO_ResetBits(AD9959_PDN_PORT, AD9959_PDN_PIN)

static double ACC_FRE_FACTOR = 8.59;

static void AD9959_GPIO_Config(void)
{
    GPIO_InitTypeDef gpio;

    RCC_APB2PeriphClockCmd(RCC_APB2Periph_GPIOB, ENABLE);

    gpio.GPIO_Speed = GPIO_Speed_50MHz;
    gpio.GPIO_Mode = GPIO_Mode_AF_PP;
    gpio.GPIO_Pin = AD9959_SCLK_PIN | AD9959_SDIO0_PIN;
    GPIO_Init(GPIOB, &gpio);

    gpio.GPIO_Mode = GPIO_Mode_Out_PP;
    gpio.GPIO_Pin = AD9959_CS_PIN | AD9959_UPDATE_PIN | AD9959_RST_PIN | AD9959_PDN_PIN;
    GPIO_Init(GPIOB, &gpio);

    CS_1();
    UPDATE_0();
    RESET_0();
    PDN_0();
}

static void AD9959_SPI_Config(void)
{
    SPI_InitTypeDef spi;

    RCC_APB1PeriphClockCmd(AD9959_SPI_CLK, ENABLE);
    SPI_I2S_DeInit(AD9959_SPI);

    spi.SPI_Direction = SPI_Direction_1Line_Tx;
    spi.SPI_Mode = SPI_Mode_Master;
    spi.SPI_DataSize = SPI_DataSize_8b;
    spi.SPI_CPOL = SPI_CPOL_Low;
    spi.SPI_CPHA = SPI_CPHA_1Edge;
    spi.SPI_NSS = SPI_NSS_Soft;
    spi.SPI_BaudRatePrescaler = SPI_BaudRatePrescaler_16;
    spi.SPI_FirstBit = SPI_FirstBit_MSB;
    spi.SPI_CRCPolynomial = 7;
    SPI_Init(AD9959_SPI, &spi);

    SPI_NSSInternalSoftwareConfig(AD9959_SPI, SPI_NSSInternalSoft_Set);
    SPI_Cmd(AD9959_SPI, ENABLE);
}

static void AD9959_WriteByte(uint8_t value)
{
    while (SPI_I2S_GetFlagStatus(AD9959_SPI, SPI_I2S_FLAG_TXE) == RESET);
    SPI_I2S_SendData(AD9959_SPI, value);
    while (SPI_I2S_GetFlagStatus(AD9959_SPI, SPI_I2S_FLAG_BSY) == SET);
}

static void AD9959_WriteRegister(uint8_t addr, uint8_t *data, uint8_t len)
{
    uint8_t i;
    CS_0();
    AD9959_WriteByte(addr);
    for (i = 0; i < len; i++)
        AD9959_WriteByte(data[i]);
    CS_1();
}

void IO_Update(void)
{
    UPDATE_0();
    Delay_us(1);
    UPDATE_1();
    Delay_us(2);
    UPDATE_0();
}

void AD9959_Init(void)
{
    AD9959_GPIO_Config();
    AD9959_SPI_Config();

    RESET_0();
    Delay_ms(1);
    RESET_1();
    Delay_ms(1);
    RESET_0();
    Delay_ms(1);
}

void AD9959_EnableChannel(uint8_t ch)
{
    AD9959_WriteRegister(0x00, &ch, 1);
}

void AD9959_Setwavefrequency(uint32_t f)
{
    uint8_t CFTW0[4];
    uint8_t CFR[3] = {0x00, 0x23, 0x35};
    uint8_t FR1[3] = {0xD0, 0x00, 0x00};
    uint32_t Temp;

    Temp = (uint32_t)(f * ACC_FRE_FACTOR);
    CFTW0[3] = (uint8_t)Temp;
    CFTW0[2] = (uint8_t)(Temp >> 8);
    CFTW0[1] = (uint8_t)(Temp >> 16);
    CFTW0[0] = (uint8_t)(Temp >> 24);

    AD9959_WriteRegister(0x01, FR1, 3);
    AD9959_WriteRegister(0x03, CFR, 3);
    AD9959_WriteRegister(0x04, CFTW0, 4);
    IO_Update();
}
