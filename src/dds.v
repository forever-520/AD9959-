`timescale 1ns / 1ps

// AD9959 双通道最小控制顶层
// 当前目标只有两个：
// 1. 上电后稳定完成 AD9959 的最小初始化
// 2. 让 CH0 / CH1 按预设频率表同步循环切换
//
// 设计上故意保持为“单文件 + 单状态机”，原因是：
// - 实板联调阶段变量越少越好
// - 先保证可靠出波，再考虑抽象和复用
// - 一旦时序或接线异常，示波器上更容易逐阶段对应到代码行为
module dds (
    input  wire sys_clk,

    output reg  ad9959_master_reset,
    output reg  ad9959_io_update,
    output reg  ad9959_cs_n,
    output reg  ad9959_sclk,
    output reg  ad9959_sdio0,
    output wire ad9959_pwr_dwn_ctl
);

    // 下面这些参数全部按 50 MHz 系统时钟估算。
    // 当前值优先考虑“稳定能工作”，不是极限速度。
    localparam integer RESET_STAGE_CYCLES   = 50_000;
    localparam integer POST_RESET_CYCLES    = 50_000;
    localparam integer FRAME_GAP_CYCLES     = 32;
    localparam integer STEP_INTERVAL_CYCLES = 50_000_000;
    localparam integer IO_UPDATE_LOW_CYCLES = 50;
    localparam integer IO_UPDATE_HIGH_CYCLES = 100;
    localparam integer SCLK_HALF_DIV        = 16;

    // 状态机阶段说明：
    // ST_PWRUP_WAIT   : 上电后先等待一段时间，避免模块刚上电就开始操作
    // ST_RESET_HIGH   : 拉高 AD9959 RESET
    // ST_RESET_LOW    : 释放 RESET
    // ST_POST_WAIT    : 复位后再等待，给内部电路和参考时钟一点稳定时间
    // ST_LOAD_FRAME   : 装载一帧 SPI 数据
    // ST_SHIFT_FRAME  : 串行移出当前帧
    // ST_FRAME_GAP    : 两帧之间留一个小空隙
    // ST_IO_UPDATE_LO : 先保证 IO_UPDATE 处于低电平
    // ST_IO_UPDATE_HI : 给一个明确的高脉冲，让前面的寄存器写入生效
    // ST_STEP_WAIT    : 当前频点保持一段时间，再切到下一档
    localparam [3:0] ST_PWRUP_WAIT   = 4'd0;
    localparam [3:0] ST_RESET_HIGH   = 4'd1;
    localparam [3:0] ST_RESET_LOW    = 4'd2;
    localparam [3:0] ST_POST_WAIT    = 4'd3;
    localparam [3:0] ST_LOAD_FRAME   = 4'd4;
    localparam [3:0] ST_SHIFT_FRAME  = 4'd5;
    localparam [3:0] ST_FRAME_GAP    = 4'd6;
    localparam [3:0] ST_IO_UPDATE_LO = 4'd7;
    localparam [3:0] ST_IO_UPDATE_HI = 4'd8;
    localparam [3:0] ST_STEP_WAIT    = 4'd9;

    reg [3:0]  state;
    reg [2:0]  seq_step;
    reg [1:0]  freq_idx;
    reg        seq_is_init;

    reg [31:0] wait_cnt;
    reg [39:0] shifter;
    reg [5:0]  bits_left;
    reg [7:0]  div_cnt;

    // frame_r / frame_bits_r / frame_last_r 描述“当前待发送的一帧”
    // 这里提前在组合逻辑里准备好，时序逻辑只管按阶段发送。
    reg [39:0] frame_r;
    reg [5:0]  frame_bits_r;
    reg        frame_last_r;

    // PDN 固定拉低，保证 AD9959 始终处于正常工作态。
    assign ad9959_pwr_dwn_ctl = 1'b0;

    // 频率档位循环：0 -> 1 -> 2 -> 3 -> 0
    function [1:0] next_freq_idx;
        input [1:0] cur;
        begin
            case (cur)
                2'd0: next_freq_idx = 2'd1;
                2'd1: next_freq_idx = 2'd2;
                2'd2: next_freq_idx = 2'd3;
                default: next_freq_idx = 2'd0;
            endcase
        end
    endfunction

    // CH0 的频率表：
    // 1 MHz -> 5 MHz -> 10 MHz -> 20 MHz
    function [31:0] ftw_ch0;
        input [1:0] idx;
        begin
            case (idx)
                2'd0: ftw_ch0 = 32'h0083_126F; // 1 MHz
                2'd1: ftw_ch0 = 32'h028F_5C29; // 5 MHz
                2'd2: ftw_ch0 = 32'h051E_B852; // 10 MHz
                default: ftw_ch0 = 32'h0A3D_70A4; // 20 MHz
            endcase
        end
    endfunction

    // CH1 的频率表：
    // 2 MHz -> 6 MHz -> 12 MHz -> 24 MHz
    function [31:0] ftw_ch1;
        input [1:0] idx;
        begin
            case (idx)
                2'd0: ftw_ch1 = 32'h0106_24DD; // 2 MHz
                2'd1: ftw_ch1 = 32'h0312_6E98; // 6 MHz
                2'd2: ftw_ch1 = 32'h0624_DD2F; // 12 MHz
                default: ftw_ch1 = 32'h0C49_BA5E; // 24 MHz
            endcase
        end
    endfunction

    // 统一描述一帧 SPI 事务。
    // data_in  : 最高位先发的完整帧数据
    // bits_in  : 这一帧总共需要发送多少位
    // last_in  : 这一帧是否是本轮序列的最后一帧
    task set_frame;
        input [39:0] data_in;
        input [5:0]  bits_in;
        input        last_in;
        begin
            frame_r      = data_in;
            frame_bits_r = bits_in;
            frame_last_r = last_in;
        end
    endtask

    // 组合逻辑根据“当前是初始化阶段还是运行阶段”决定下一帧要发什么。
    // 初始化阶段会先配置 CH0，再配置 CH1，确保上电后两路都被显式写过一遍。
    // 运行阶段只重写与切频相关的最小寄存器集合，减少不必要扰动。
    always @(*) begin
        if (seq_is_init) begin
            case (seq_step)
                3'd0: set_frame({8'h00, 8'h10, 24'h00_0000}, 6'd16, 1'b0); // CSR CH0
                3'd1: set_frame({8'h01, 24'hD0_00_00, 8'h00}, 6'd32, 1'b0); // FR1
                3'd2: set_frame({8'h03, 24'h00_23_35, 8'h00}, 6'd32, 1'b0); // CFR CH0
                3'd3: set_frame({8'h04, ftw_ch0(freq_idx)},      6'd40, 1'b0); // CFTW0 CH0
                3'd4: set_frame({8'h00, 8'h20, 24'h00_0000}, 6'd16, 1'b0); // CSR CH1
                3'd5: set_frame({8'h03, 24'h00_23_35, 8'h00}, 6'd32, 1'b0); // CFR CH1
                3'd6: set_frame({8'h04, ftw_ch1(freq_idx)},      6'd40, 1'b1); // CFTW0 CH1
                default: set_frame(40'd0, 6'd0, 1'b1);
            endcase
        end else begin
            case (seq_step)
                3'd0: set_frame({8'h00, 8'h10, 24'h00_0000}, 6'd16, 1'b0); // CSR CH0
                3'd1: set_frame({8'h03, 24'h00_23_35, 8'h00}, 6'd32, 1'b0); // CFR CH0
                3'd2: set_frame({8'h04, ftw_ch0(freq_idx)},      6'd40, 1'b0); // CFTW0 CH0
                3'd3: set_frame({8'h00, 8'h20, 24'h00_0000}, 6'd16, 1'b0); // CSR CH1
                3'd4: set_frame({8'h03, 24'h00_23_35, 8'h00}, 6'd32, 1'b0); // CFR CH1
                3'd5: set_frame({8'h04, ftw_ch1(freq_idx)},      6'd40, 1'b1); // CFTW0 CH1
                default: set_frame(40'd0, 6'd0, 1'b1);
            endcase
        end
    end

    initial begin
        // 初始值全部设成安全空闲态：
        // CS 拉高、SCLK 低、SDIO0 低、RESET 低、IO_UPDATE 低
        state               = ST_PWRUP_WAIT;
        seq_step            = 3'd0;
        freq_idx            = 2'd0;
        seq_is_init         = 1'b1;
        wait_cnt            = 32'd0;
        shifter             = 40'd0;
        bits_left           = 6'd0;
        div_cnt             = 8'd0;
        frame_r             = 40'd0;
        frame_bits_r        = 6'd0;
        frame_last_r        = 1'b0;
        ad9959_master_reset = 1'b0;
        ad9959_io_update    = 1'b0;
        ad9959_cs_n         = 1'b1;
        ad9959_sclk         = 1'b0;
        ad9959_sdio0        = 1'b0;
    end

    always @(posedge sys_clk) begin
        case (state)
            ST_PWRUP_WAIT: begin
                ad9959_master_reset <= 1'b0;
                ad9959_io_update    <= 1'b0;
                ad9959_cs_n         <= 1'b1;
                ad9959_sclk         <= 1'b0;
                ad9959_sdio0        <= 1'b0;
                if (wait_cnt == RESET_STAGE_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    state    <= ST_RESET_HIGH;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_RESET_HIGH: begin
                ad9959_master_reset <= 1'b1;
                ad9959_cs_n         <= 1'b1;
                ad9959_sclk         <= 1'b0;
                ad9959_sdio0        <= 1'b0;
                if (wait_cnt == RESET_STAGE_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    state    <= ST_RESET_LOW;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_RESET_LOW: begin
                ad9959_master_reset <= 1'b0;
                if (wait_cnt == RESET_STAGE_CYCLES - 1) begin
                    wait_cnt    <= 32'd0;
                    seq_step    <= 3'd0;
                    seq_is_init <= 1'b1;
                    freq_idx    <= 2'd0;
                    state       <= ST_POST_WAIT;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_POST_WAIT: begin
                ad9959_cs_n      <= 1'b1;
                ad9959_sclk      <= 1'b0;
                ad9959_sdio0     <= 1'b0;
                ad9959_io_update <= 1'b0;
                if (wait_cnt == POST_RESET_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    state    <= ST_LOAD_FRAME;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_LOAD_FRAME: begin
                // 每次进入发送前，先把本帧完整装进 shifter。
                shifter          <= frame_r;
                bits_left        <= frame_bits_r;
                div_cnt          <= 8'd0;
                ad9959_cs_n      <= 1'b0;
                ad9959_sclk      <= 1'b0;
                // 这里先把 SDIO0 清零，真正的有效数据在后续移位阶段逐位推出。
                ad9959_sdio0     <= 1'b0;
                ad9959_io_update <= 1'b0;
                state            <= ST_SHIFT_FRAME;
            end

            ST_SHIFT_FRAME: begin
                if (div_cnt == SCLK_HALF_DIV - 1) begin
                    div_cnt <= 8'd0;
                    if (!ad9959_sclk) begin
                        // 上升沿阶段：给 AD9959 一个采样边沿
                        ad9959_sclk <= 1'b1;
                    end else begin
                        // 下降沿阶段：准备下一位数据
                        ad9959_sclk <= 1'b0;
                        if (bits_left == 6'd1) begin
                            // 当前帧最后一位发完，释放 CS，转到帧间隙
                            bits_left    <= 6'd0;
                            ad9959_cs_n  <= 1'b1;
                            ad9959_sdio0 <= 1'b0;
                            wait_cnt     <= 32'd0;
                            state        <= ST_FRAME_GAP;
                        end else begin
                            // 左移一位，下一拍继续发送 shifter[38]
                            bits_left    <= bits_left - 1'b1;
                            shifter      <= {shifter[38:0], 1'b0};
                            ad9959_sdio0 <= shifter[38];
                        end
                    end
                end else begin
                    div_cnt <= div_cnt + 1'b1;
                end
            end

            ST_FRAME_GAP: begin
                // 帧与帧之间留一点空白，减少边界条件引起的异常。
                ad9959_cs_n      <= 1'b1;
                ad9959_sclk      <= 1'b0;
                ad9959_sdio0     <= 1'b0;
                ad9959_io_update <= 1'b0;
                if (wait_cnt == FRAME_GAP_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    if (frame_last_r) begin
                        // 一轮所有寄存器都写完后，再统一打 IO_UPDATE 脉冲
                        state <= ST_IO_UPDATE_LO;
                    end else begin
                        seq_step <= seq_step + 1'b1;
                        state    <= ST_LOAD_FRAME;
                    end
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_IO_UPDATE_LO: begin
                ad9959_io_update <= 1'b0;
                if (wait_cnt == IO_UPDATE_LOW_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    state    <= ST_IO_UPDATE_HI;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_IO_UPDATE_HI: begin
                ad9959_io_update <= 1'b1;
                if (wait_cnt == IO_UPDATE_HIGH_CYCLES - 1) begin
                    wait_cnt <= 32'd0;
                    state    <= ST_STEP_WAIT;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_STEP_WAIT: begin
                // 当前频点保持一段时间，然后整体切到下一档。
                // 两路是“同步换档”，但每路用自己的频率表。
                ad9959_io_update <= 1'b0;
                ad9959_cs_n      <= 1'b1;
                ad9959_sclk      <= 1'b0;
                ad9959_sdio0     <= 1'b0;
                if (wait_cnt == STEP_INTERVAL_CYCLES - 1) begin
                    wait_cnt    <= 32'd0;
                    seq_step    <= 3'd0;
                    seq_is_init <= 1'b0;
                    freq_idx    <= next_freq_idx(freq_idx);
                    state       <= ST_LOAD_FRAME;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            default: begin
                state <= ST_PWRUP_WAIT;
            end
        endcase
    end

endmodule
