`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 22:51:02
// Design Name: 
// Module Name: i2c_master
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



module i2c_master #(
    parameter integer CLK_FREQ_HZ = 100000000,
    parameter integer I2C_FREQ_HZ = 100000
)(
    input wire clk,
    input wire rst,
    input wire start,
    input wire [6:0] slave_addr,
    input wire [1:0] byte_count,
    input wire [7:0] byte0,
    input wire [7:0] byte1,
    input wire [7:0] byte2,

    output reg scl,
    inout wire sda,
    output reg busy,
    output reg done,
    output reg ack_error
);

    localparam integer HALF_PERIOD =
        CLK_FREQ_HZ / (2 * I2C_FREQ_HZ);

    localparam IDLE        = 4'd0;
    localparam START       = 4'd1;
    localparam BIT_LOW     = 4'd2;
    localparam BIT_HIGH    = 4'd3;
    localparam ACK_LOW     = 4'd4;
    localparam ACK_HIGH    = 4'd5;
    localparam STOP_LOW    = 4'd6;
    localparam STOP_HIGH   = 4'd7;
    localparam STOP_RELEASE= 4'd8;

    reg [3:0] state;
    reg [31:0] divider;
    reg [7:0] tx_shift;
    reg [7:0] packet0, packet1, packet2;
    reg [6:0] addr_reg;
    reg [1:0] count_reg;
    reg [1:0] byte_index;
    reg [3:0] bit_index;

    reg sda_drive_low;
    wire sda_in;

    assign sda = sda_drive_low ? 1'b0 : 1'bz;
    assign sda_in = sda;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state         <= IDLE;
            divider       <= 0;
            scl           <= 1'b1;
            sda_drive_low <= 1'b0;
            busy          <= 1'b0;
            done          <= 1'b0;
            ack_error     <= 1'b0;
            tx_shift      <= 0;
            packet0       <= 0;
            packet1       <= 0;
            packet2       <= 0;
            addr_reg      <= 0;
            count_reg     <= 0;
            byte_index    <= 0;
            bit_index     <= 0;
        end else begin
            done <= 1'b0;

            case (state)
                IDLE: begin
                    scl           <= 1'b1;
                    sda_drive_low <= 1'b0;
                    busy          <= 1'b0;
                    divider       <= 0;

                    if (start && byte_count >= 1 &&
                                 byte_count <= 3) begin
                        busy       <= 1'b1;
                        ack_error  <= 1'b0;
                        addr_reg   <= slave_addr;
                        count_reg  <= byte_count;
                        packet0    <= byte0;
                        packet1    <= byte1;
                        packet2    <= byte2;
                        tx_shift   <= {slave_addr, 1'b0};
                        bit_index  <= 7;
                        byte_index <= 0;
                        state      <= START;
                    end
                end

                START: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider       <= 0;
                        scl           <= 1'b1;
                        sda_drive_low <= 1'b1;
                        state         <= BIT_LOW;
                    end else divider <= divider + 1'b1;
                end

                BIT_LOW: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider       <= 0;
                        scl           <= 1'b0;
                        sda_drive_low <= ~tx_shift[7];
                        tx_shift      <= {tx_shift[6:0],1'b0};
                        state         <= BIT_HIGH;
                    end else divider <= divider + 1'b1;
                end

                BIT_HIGH: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider <= 0;
                        scl     <= 1'b1;

                        if (bit_index == 0)
                            state <= ACK_LOW;
                        else begin
                            bit_index <= bit_index - 1'b1;
                            state <= BIT_LOW;
                        end
                    end else divider <= divider + 1'b1;
                end

                ACK_LOW: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider       <= 0;
                        scl           <= 1'b0;
                        sda_drive_low <= 1'b0;
                        state         <= ACK_HIGH;
                    end else divider <= divider + 1'b1;
                end

                ACK_HIGH: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider <= 0;
                        scl     <= 1'b1;

                        if (sda_in !== 1'b0) begin
                            ack_error <= 1'b1;
                            state <= STOP_LOW;
                        end else if (byte_index == count_reg) begin
                            state <= STOP_LOW;
                        end else begin
                            byte_index <= byte_index + 1'b1;
                            bit_index <= 7;

                            case (byte_index)
                                0: tx_shift <= packet0;
                                1: tx_shift <= packet1;
                                2: tx_shift <= packet2;
                                default: tx_shift <= 8'h00;
                            endcase

                            state <= BIT_LOW;
                        end
                    end else divider <= divider + 1'b1;
                end

                STOP_LOW: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider       <= 0;
                        scl           <= 1'b0;
                        sda_drive_low <= 1'b1;
                        state         <= STOP_HIGH;
                    end else divider <= divider + 1'b1;
                end

                STOP_HIGH: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider <= 0;
                        scl     <= 1'b1;
                        state   <= STOP_RELEASE;
                    end else divider <= divider + 1'b1;
                end

                STOP_RELEASE: begin
                    if (divider == HALF_PERIOD-1) begin
                        divider       <= 0;
                        sda_drive_low <= 1'b0;
                        busy          <= 1'b0;
                        done          <= 1'b1;
                        state         <= IDLE;
                    end else divider <= divider + 1'b1;
                end

                default: begin
                    state         <= IDLE;
                    scl           <= 1'b1;
                    sda_drive_low <= 1'b0;
                    busy          <= 1'b0;
                end
            endcase
        end
    end

endmodule

