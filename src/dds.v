`timescale 1ns / 1ps

module dds (
    input  wire sys_clk,

    output reg  ad9959_master_reset,
    output reg  ad9959_io_update,
    output reg  ad9959_cs_n,
    output reg  ad9959_sclk,
    output reg  ad9959_sdio0,
    output wire ad9959_pwr_dwn_ctl
);

    localparam integer CLK_HZ              = 50_000_000;
    localparam integer RESET_STAGE_CYCLES  = 50_000;
    localparam integer POST_RESET_CYCLES   = 50_000;
    localparam integer IO_UPDATE_LOW_CYCLES  = 50;
    localparam integer IO_UPDATE_HIGH_CYCLES = 100;
    localparam integer SCLK_HALF_DIV       = 16;

    localparam [3:0] ST_PWRUP_WAIT   = 4'd0;
    localparam [3:0] ST_RESET_HIGH   = 4'd1;
    localparam [3:0] ST_RESET_LOW    = 4'd2;
    localparam [3:0] ST_POST_WAIT    = 4'd3;
    localparam [3:0] ST_LOAD_FRAME   = 4'd4;
    localparam [3:0] ST_SHIFT_FRAME  = 4'd5;
    localparam [3:0] ST_FRAME_GAP    = 4'd6;
    localparam [3:0] ST_IO_UPDATE_LO = 4'd7;
    localparam [3:0] ST_IO_UPDATE_HI = 4'd8;
    localparam [3:0] ST_DONE         = 4'd9;

    localparam [2:0] CMD_CSR   = 3'd0;
    localparam [2:0] CMD_FR1   = 3'd1;
    localparam [2:0] CMD_CFR   = 3'd2;
    localparam [2:0] CMD_CFTW0 = 3'd3;

    reg [3:0] state;
    reg [2:0] cmd_index;
    reg [31:0] wait_cnt;
    reg [39:0] shifter;
    reg [5:0] bits_left;
    reg [7:0] div_cnt;

    assign ad9959_pwr_dwn_ctl = 1'b0;

    function [39:0] frame_data;
        input [2:0] cmd_sel;
        begin
            case (cmd_sel)
                CMD_CSR:   frame_data = {8'h00, 8'h10, 24'h00_0000};
                CMD_FR1:   frame_data = {8'h01, 24'hD0_00_00, 8'h00};
                CMD_CFR:   frame_data = {8'h03, 24'h00_23_35, 8'h00};
                CMD_CFTW0: frame_data = {8'h04, 32'h00_83_12_6F};
                default:   frame_data = 40'd0;
            endcase
        end
    endfunction

    function [5:0] frame_bits;
        input [2:0] cmd_sel;
        begin
            case (cmd_sel)
                CMD_CSR:   frame_bits = 6'd16;
                CMD_FR1:   frame_bits = 6'd32;
                CMD_CFR:   frame_bits = 6'd32;
                CMD_CFTW0: frame_bits = 6'd40;
                default:   frame_bits = 6'd0;
            endcase
        end
    endfunction

    function frame_first_bit;
        input [2:0] cmd_sel;
        begin
            case (cmd_sel)
                CMD_CSR:   frame_first_bit = 1'b0;
                CMD_FR1:   frame_first_bit = 1'b0;
                CMD_CFR:   frame_first_bit = 1'b0;
                CMD_CFTW0: frame_first_bit = 1'b0;
                default:   frame_first_bit = 1'b0;
            endcase
        end
    endfunction

    initial begin
        state               = ST_PWRUP_WAIT;
        cmd_index           = CMD_CSR;
        wait_cnt            = 32'd0;
        shifter             = 40'd0;
        bits_left           = 6'd0;
        div_cnt             = 8'd0;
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
                    wait_cnt  <= 32'd0;
                    cmd_index <= CMD_CSR;
                    state     <= ST_POST_WAIT;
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
                shifter         <= frame_data(cmd_index);
                bits_left       <= frame_bits(cmd_index);
                div_cnt         <= 8'd0;
                ad9959_cs_n     <= 1'b0;
                ad9959_sclk     <= 1'b0;
                ad9959_sdio0    <= frame_first_bit(cmd_index);
                ad9959_io_update <= 1'b0;
                state           <= ST_SHIFT_FRAME;
            end

            ST_SHIFT_FRAME: begin
                if (div_cnt == SCLK_HALF_DIV - 1) begin
                    div_cnt <= 8'd0;
                    if (!ad9959_sclk) begin
                        ad9959_sclk <= 1'b1;
                    end else begin
                        ad9959_sclk <= 1'b0;
                        if (bits_left == 6'd1) begin
                            bits_left    <= 6'd0;
                            ad9959_cs_n  <= 1'b1;
                            ad9959_sdio0 <= 1'b0;
                            wait_cnt     <= 32'd0;
                            state        <= ST_FRAME_GAP;
                        end else begin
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
                ad9959_cs_n      <= 1'b1;
                ad9959_sclk      <= 1'b0;
                ad9959_sdio0     <= 1'b0;
                ad9959_io_update <= 1'b0;
                if (wait_cnt == 32'd31) begin
                    wait_cnt <= 32'd0;
                    if (cmd_index == CMD_CFTW0) begin
                        state <= ST_IO_UPDATE_LO;
                    end else begin
                        cmd_index <= cmd_index + 1'b1;
                        state     <= ST_LOAD_FRAME;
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
                    state    <= ST_DONE;
                end else begin
                    wait_cnt <= wait_cnt + 1'b1;
                end
            end

            ST_DONE: begin
                ad9959_io_update <= 1'b0;
                ad9959_cs_n      <= 1'b1;
                ad9959_sclk      <= 1'b0;
                ad9959_sdio0     <= 1'b0;
                ad9959_master_reset <= 1'b0;
            end

            default: begin
                state <= ST_PWRUP_WAIT;
            end
        endcase
    end

endmodule
