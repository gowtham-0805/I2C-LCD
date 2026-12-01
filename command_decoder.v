`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 13.11.2026 22:26:28
// Design Name: 
// Module Name: command_decoder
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



module command_decoder (
    input wire clk,
    input wire rst,

    // Input from I2C Slave Interface
    input wire [7:0] rx_data,
    input wire rx_valid,

    // Handshake with LCD Controller
    input wire lcd_busy,
    input wire lcd_done,
    input wire lcd_error,

    output reg lcd_start,
    output reg lcd_rs,
    output reg [7:0] lcd_data,

    // Decoder status
    output wire decoder_busy,
    output reg decoder_done,
    output reg decoder_error
);

    // FSM states
    localparam IDLE       = 3'd0;
    localparam WAIT_BYTE  = 3'd1;
    localparam WAIT_ROW   = 3'd2;
    localparam WAIT_COL   = 3'd3;
    localparam ISSUE_LCD  = 3'd4;
    localparam WAIT_LCD   = 3'd5;

    reg [2:0] state;

    reg [7:0] opcode;
    reg [7:0] row_reg;

    // Decoder is busy whenever it is not idle
    assign decoder_busy = (state != IDLE);

    always @(posedge clk) begin

        if (rst) begin
            state         <= IDLE;

            opcode        <= 8'h00;
            row_reg       <= 8'h00;

            lcd_start     <= 1'b0;
            lcd_rs        <= 1'b0;
            lcd_data      <= 8'h00;

            decoder_done <= 1'b0;
            decoder_error <= 1'b0;
        end

        else begin

            // Default pulse outputs
            lcd_start      <= 1'b0;
            decoder_done  <= 1'b0;
            decoder_error <= 1'b0;

            case (state)

                // Wait for packet opcode
                IDLE: begin
                    if (rx_valid) begin

                        opcode <= rx_data;

                        case (rx_data)

                            8'h00: begin
                                // LCD instruction
                                state <= WAIT_BYTE;
                            end

                            8'h01: begin
                                // Character data
                                state <= WAIT_BYTE;
                            end

                            8'h02: begin
                                // Cursor positioning
                                state <= WAIT_ROW;
                            end

                            default: begin
                                // Invalid opcode
                                decoder_error <= 1'b1;
                                state <= IDLE;
                            end

                        endcase
                    end
                end

                // Receive LCD command or character
                WAIT_BYTE: begin
                    if (rx_valid) begin

                        lcd_data <= rx_data;

                        if (opcode == 8'h00)
                            lcd_rs <= 1'b0;
                        else
                            lcd_rs <= 1'b1;

                        state <= ISSUE_LCD;
                    end
                end

                // Receive cursor row
                WAIT_ROW: begin
                    if (rx_valid) begin

                        if (rx_data <= 8'd1) begin
                            row_reg <= rx_data;
                            state <= WAIT_COL;
                        end
                        else begin
                            decoder_error <= 1'b1;
                            state <= IDLE;
                        end
                    end
                end

                // Receive cursor column
                WAIT_COL: begin
                    if (rx_valid) begin

                        if (rx_data <= 8'd15) begin

                            if (row_reg == 8'd0)
                                lcd_data <= 8'h80 | rx_data;
                            else
                                lcd_data <= 8'hC0 | rx_data;

                            lcd_rs <= 1'b0;
                            state <= ISSUE_LCD;
                        end
                        else begin
                            decoder_error <= 1'b1;
                            state <= IDLE;
                        end
                    end
                end

                // Start LCD operation when controller is ready
                ISSUE_LCD: begin
                    if (!lcd_busy) begin
                        lcd_start <= 1'b1;
                        state <= WAIT_LCD;
                    end
                end

                // Wait until LCD operation completes
                WAIT_LCD: begin

                    if (lcd_error) begin
                        decoder_error <= 1'b1;
                        state <= IDLE;
                    end

                    else if (lcd_done) begin
                        decoder_done <= 1'b1;
                        state <= IDLE;
                    end

                end

                default: begin
                    state <= IDLE;
                    decoder_error <= 1'b1;
                end

            endcase
        end
    end

endmodule
