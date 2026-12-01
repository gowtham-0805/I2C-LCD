`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 15.11.2026 19:40:02
// Design Name: 
// Module Name: i2c_slave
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





module i2c_slave #(
    parameter [6:0] SLAVE_ADDR = 7'h27
)(
    input wire clk,
    input wire rst,
    input wire scl,
    input wire sda_in,

    output reg sda_drive_low,
    output reg [7:0] rx_data,
    output reg rx_valid,
    output reg address_match
);

    reg scl_meta, scl_sync, scl_prev;
    reg sda_meta, sda_sync, sda_prev;

    wire scl_rising  = scl_sync && !scl_prev;
    wire scl_falling = !scl_sync && scl_prev;

    wire start_detect = sda_prev && !sda_sync && scl_sync;
    wire stop_detect  = !sda_prev && sda_sync && scl_sync;

    localparam IDLE     = 3'd0;
    localparam ADDRESS  = 3'd1;
    localparam ACK_ADDR = 3'd2;
    localparam DATA     = 3'd3;
    localparam ACK_DATA = 3'd4;
    localparam IGNORE   = 3'd5;

    reg [2:0] state;
    reg [7:0] shift_reg;
    reg [3:0] bit_count;
    reg ack_value;
    reg ack_phase;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            scl_meta      <= 1'b1;
            scl_sync      <= 1'b1;
            scl_prev      <= 1'b1;
            sda_meta      <= 1'b1;
            sda_sync      <= 1'b1;
            sda_prev      <= 1'b1;

            state         <= IDLE;
            shift_reg     <= 8'd0;
            bit_count     <= 4'd0;
            ack_value     <= 1'b0;
            ack_phase     <= 1'b0;
            sda_drive_low <= 1'b0;
            rx_data       <= 8'd0;
            rx_valid      <= 1'b0;
            address_match <= 1'b0;
        end else begin
            scl_meta <= scl;
            scl_sync <= scl_meta;
            scl_prev <= scl_sync;

            sda_meta <= sda_in;
            sda_sync <= sda_meta;
            sda_prev <= sda_sync;

            rx_valid <= 1'b0;

            if (start_detect) begin
                state         <= ADDRESS;
                bit_count     <= 0;
                shift_reg     <= 0;
                ack_phase     <= 0;
                sda_drive_low <= 0;
                address_match <= 0;
            end
            else if (stop_detect) begin
                state         <= IDLE;
                bit_count     <= 0;
                ack_phase     <= 0;
                sda_drive_low <= 0;
                address_match <= 0;
            end
            else begin
                case (state)

                    IDLE: begin
                        sda_drive_low <= 1'b0;
                    end

                    ADDRESS: begin
                        if (scl_rising) begin
                            shift_reg <= {shift_reg[6:0], sda_sync};

                            if (bit_count == 7) begin
                                bit_count <= 0;

                                if ((({shift_reg[6:0],sda_sync} >> 1)
                                      == SLAVE_ADDR) &&
                                    ({shift_reg[6:0],sda_sync} & 8'h01)
                                      == 8'h00) begin
                                    ack_value     <= 1'b1;
                                    address_match <= 1'b1;
                                end else begin
                                    ack_value     <= 1'b0;
                                    address_match <= 1'b0;
                                end

                                ack_phase <= 0;
                                state <= ACK_ADDR;
                            end else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end
                    end

                    ACK_ADDR: begin
                        if (scl_falling) begin
                            if (!ack_phase) begin
                                sda_drive_low <= ack_value;
                                ack_phase <= 1'b1;
                            end else begin
                                sda_drive_low <= 1'b0;
                                ack_phase <= 1'b0;

                                if (address_match)
                                    state <= DATA;
                                else
                                    state <= IGNORE;
                            end
                        end
                    end

                    DATA: begin
                        if (scl_rising) begin
                            shift_reg <= {shift_reg[6:0], sda_sync};

                            if (bit_count == 7) begin
                                bit_count <= 0;
                                rx_data <= {shift_reg[6:0], sda_sync};
                                rx_valid <= 1'b1;
                                ack_value <= 1'b1;
                                ack_phase <= 0;
                                state <= ACK_DATA;
                            end else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end
                    end

                    ACK_DATA: begin
                        if (scl_falling) begin
                            if (!ack_phase) begin
                                sda_drive_low <= 1'b1;
                                ack_phase <= 1'b1;
                            end else begin
                                sda_drive_low <= 1'b0;
                                ack_phase <= 1'b0;
                                state <= DATA;
                            end
                        end
                    end

                    IGNORE: begin
                        sda_drive_low <= 1'b0;
                    end

                    default: begin
                        state <= IDLE;
                        sda_drive_low <= 1'b0;
                    end

                endcase
            end
        end
    end

endmodule
