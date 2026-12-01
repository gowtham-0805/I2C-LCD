`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 22:54:49
// Design Name: 
// Module Name: top_module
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





module top_module #(
    parameter integer CLK_FREQ_HZ = 100000000,
    parameter integer I2C_FREQ_HZ = 100000,
    parameter [6:0] SLAVE_ADDR = 7'h27
)(
    input wire clk,
    input wire rst,

    // Master transaction inputs
    input wire start,
    input wire [1:0] byte_count,
    input wire [7:0] byte0,
    input wire [7:0] byte1,
    input wire [7:0] byte2,

    // Master status
    output wire master_busy,
    output wire master_done,
    output wire ack_error,

    // LCD interface
    output wire lcd_rs,
    output wire lcd_rw,
    output wire lcd_en,
    output wire [7:0] lcd_data,

    // Decoder and LCD status
    output wire decoder_busy,
    output wire decoder_done,
    output wire decoder_error,
    output wire lcd_busy,
    output wire lcd_done,
    output wire lcd_error
);

    tri1 sda;
    wire scl;

    wire slave_sda_drive_low;
    wire [7:0] rx_data;
    wire rx_valid;
    wire address_match;

    wire lcd_start;
    wire lcd_rs_internal;
    wire [7:0] lcd_data_internal;

    // I2C MASTER
    i2c_master #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .I2C_FREQ_HZ(I2C_FREQ_HZ)
    ) master_inst (
        .clk(clk),
        .rst(rst),
        .start(start),
        .slave_addr(SLAVE_ADDR),
        .byte_count(byte_count),
        .byte0(byte0),
        .byte1(byte1),
        .byte2(byte2),
        .scl(scl),
        .sda(sda),
        .busy(master_busy),
        .done(master_done),
        .ack_error(ack_error)
    );

    // SLAVE OPEN-DRAIN SDA CONNECTION
    assign sda = slave_sda_drive_low ? 1'b0 : 1'bz;

    // I2C SLAVE
    i2c_slave #(
        .SLAVE_ADDR(SLAVE_ADDR)
    ) slave_inst (
        .clk(clk),
        .rst(rst),
        .scl(scl),
        .sda_in(sda),
        .sda_drive_low(slave_sda_drive_low),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .address_match(address_match)
    );

    // COMMAND DECODER
    command_decoder decoder_inst (
        .clk(clk),
        .rst(rst),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .lcd_busy(lcd_busy),
        .lcd_done(lcd_done),
        .lcd_error(lcd_error),
        .lcd_start(lcd_start),
        .lcd_rs(lcd_rs_internal),
        .lcd_data(lcd_data_internal),
        .decoder_busy(decoder_busy),
        .decoder_done(decoder_done),
        .decoder_error(decoder_error)
    );

    // LCD CONTROLLER
    lcd_controller #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) lcd_inst (
        .clk(clk),
        .rst(rst),
        .start(lcd_start),
        .rs_in(lcd_rs_internal),
        .data_in(lcd_data_internal),
        .busy(lcd_busy),
        .done(lcd_done),
        .error(lcd_error),
        .lcd_rs(lcd_rs),
        .lcd_rw(lcd_rw),
        .lcd_en(lcd_en),
        .lcd_data(lcd_data)
    );

endmodule

