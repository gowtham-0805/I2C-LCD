`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 31.10.2026 07:07:15
// Design Name: 
// Module Name: lcd_controller
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////




module lcd_controller #(
    parameter CLK_FREQ_HZ = 100000000
)(
    input wire clk,
    input wire rst,

    // User operation interface
    input wire start,
    input wire rs_in,
    input wire [7:0] data_in,

    // Status signals
    output reg busy,
    output reg done,
    output reg error,

    // LCD interface
    output reg lcd_rs,
    output reg lcd_rw,
    output reg lcd_en,
    output reg [7:0] lcd_data
);

    // Timing parameters
    localparam POWERUP_WAIT = CLK_FREQ_HZ / 50;       // 20 ms
    localparam INIT_LONG    = CLK_FREQ_HZ / 200;      // 5 ms
    localparam INIT_SHORT   = CLK_FREQ_HZ / 10000;    // 100 us
    localparam SETUP_TIME   = CLK_FREQ_HZ / 1000000;  // 1 us
    localparam EXEC_SHORT   = CLK_FREQ_HZ / 20000;    // 50 us
    localparam EXEC_LONG    = CLK_FREQ_HZ / 500;      // 2 ms

    // FSM states
    localparam IDLE       = 4'd0;
    localparam POWER_WAIT = 4'd1;
    localparam INIT_LOAD  = 4'd2;
    localparam SETUP      = 4'd3;
    localparam EN_HIGH    = 4'd4;
    localparam EN_LOW     = 4'd5;
    localparam EXEC_WAIT  = 4'd6;
    localparam READY      = 4'd7;
    localparam USER_LOAD  = 4'd8;
    localparam ERROR_STATE= 4'd9;

    reg [3:0] state;
    reg [3:0] init_step;

    reg [31:0] timer;
    reg [31:0] delay_count;

    reg [7:0] command_reg;
    reg rs_reg;
    reg init_mode;

    // Initialize LCD instruction sequence
    always @(*) begin
        case (init_step)
            4'd0: begin
                command_reg = 8'h30;
                delay_count = INIT_LONG;
            end

            4'd1: begin
                command_reg = 8'h30;
                delay_count = INIT_SHORT;
            end

            4'd2: begin
                command_reg = 8'h30;
                delay_count = INIT_SHORT;
            end

            4'd3: begin
                command_reg = 8'h38;
                delay_count = EXEC_SHORT;
            end

            4'd4: begin
                command_reg = 8'h08;
                delay_count = EXEC_SHORT;
            end

            4'd5: begin
                command_reg = 8'h01;
                delay_count = EXEC_LONG;
            end

            4'd6: begin
                command_reg = 8'h06;
                delay_count = EXEC_SHORT;
            end

            4'd7: begin
                command_reg = 8'h0C;
                delay_count = EXEC_SHORT;
            end

            default: begin
                command_reg = 8'h00;
                delay_count = EXEC_SHORT;
            end
        endcase
    end

    // Main LCD FSM
    always @(posedge clk) begin

        if (rst) begin
            state    <= POWER_WAIT;
            timer    <= POWERUP_WAIT;
            init_step <= 0;

            busy     <= 1'b1;
            done     <= 1'b0;
            error    <= 1'b0;

            lcd_rs   <= 1'b0;
            lcd_rw   <= 1'b0;
            lcd_en   <= 1'b0;
            lcd_data <= 8'h00;

            rs_reg   <= 1'b0;
            init_mode <= 1'b1;
        end

        else begin

            // Default: done is a one-clock pulse
            done <= 1'b0;

            case (state)

                IDLE: begin
                    busy <= 1'b1;
                    state <= POWER_WAIT;
                end

                POWER_WAIT: begin
                    busy <= 1'b1;

                    if (timer > 0)
                        timer <= timer - 1'b1;
                    else begin
                        state <= INIT_LOAD;
                        init_step <= 0;
                    end
                end

                INIT_LOAD: begin
                    lcd_data <= command_reg;
                    lcd_rs <= 1'b0;
                    lcd_rw <= 1'b0;
                    lcd_en <= 1'b0;

                    rs_reg <= 1'b0;
                    init_mode <= 1'b1;

                    timer <= SETUP_TIME;
                    state <= SETUP;
                end

                USER_LOAD: begin
                    lcd_data <= data_in;
                    lcd_rs <= rs_in;
                    lcd_rw <= 1'b0;
                    lcd_en <= 1'b0;

                    rs_reg <= rs_in;
                    init_mode <= 1'b0;

                    // Save the execution delay
                    if (data_in == 8'h01 || data_in == 8'h02)
                        timer <= SETUP_TIME;
                    else
                        timer <= SETUP_TIME;

                    state <= SETUP;
                end

                SETUP: begin
                    if (timer > 0)
                        timer <= timer - 1'b1;
                    else begin
                        lcd_en <= 1'b1;
                        timer <= SETUP_TIME;
                        state <= EN_HIGH;
                    end
                end

                EN_HIGH: begin
                    if (timer > 0)
                        timer <= timer - 1'b1;
                    else begin
                        lcd_en <= 1'b0;
                        timer <= SETUP_TIME;
                        state <= EN_LOW;
                    end
                end

                EN_LOW: begin
                    if (timer > 0)
                        timer <= timer - 1'b1;
                    else begin
                        if (init_mode)
                            timer <= delay_count;
                        else if (lcd_data == 8'h01 ||
                                 lcd_data == 8'h02)
                            timer <= EXEC_LONG;
                        else
                            timer <= EXEC_SHORT;

                        state <= EXEC_WAIT;
                    end
                end

                EXEC_WAIT: begin
                    if (timer > 0)
                        timer <= timer - 1'b1;
                    else begin

                        if (init_mode) begin
                            if (init_step == 7) begin
                                busy <= 1'b0;
                                state <= READY;
                            end
                            else begin
                                init_step <= init_step + 1'b1;
                                state <= INIT_LOAD;
                            end
                        end

                        else begin
                            busy <= 1'b0;
                            done <= 1'b1;
                            state <= READY;
                        end
                    end
                end

                READY: begin
                    busy <= 1'b0;

                    if (start) begin
                        busy <= 1'b1;
                        state <= USER_LOAD;
                    end
                end

                ERROR_STATE: begin
                    busy <= 1'b0;
                    error <= 1'b1;
                    state <= READY;
                end

                default: begin
                    state <= ERROR_STATE;
                end

            endcase
        end
    end

endmodule
