`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 06:53:01
// Design Name: 
// Module Name: tb_top_module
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



module tb_top_module;

    reg clk;
    reg rst;
    reg start;

    reg [1:0] byte_count;
    reg [7:0] byte0;
    reg [7:0] byte1;
    reg [7:0] byte2;

    wire master_busy;
    wire master_done;
    wire ack_error;

    wire decoder_busy;
    wire decoder_done;
    wire decoder_error;

    wire lcd_busy;
    wire lcd_done;
    wire lcd_error;

    wire lcd_rs;
    wire lcd_rw;
    wire lcd_en;
    wire [7:0] lcd_data;

    reg decoder_done_seen;

    integer char_count;
    integer errors;
    integer i;

    reg [7:0] expected [0:12];

    // Instantiate the actual top module
    // 1 MHz clock and 10 kHz I2C for faster simulation
    top_module #(
        .CLK_FREQ_HZ(1000000),
        .I2C_FREQ_HZ(10000),
        .SLAVE_ADDR(7'h27)
    ) DUT (
        .clk(clk),
        .rst(rst),

        .start(start),
        .byte_count(byte_count),
        .byte0(byte0),
        .byte1(byte1),
        .byte2(byte2),

        .master_busy(master_busy),
        .master_done(master_done),
        .ack_error(ack_error),

        .lcd_rs(lcd_rs),
        .lcd_rw(lcd_rw),
        .lcd_en(lcd_en),
        .lcd_data(lcd_data),

        .decoder_busy(decoder_busy),
        .decoder_done(decoder_done),
        .decoder_error(decoder_error),

        .lcd_busy(lcd_busy),
        .lcd_done(lcd_done),
        .lcd_error(lcd_error)
    );

    // 1 MHz clock: 1 us period
    always #500 clk = ~clk;

    // Remember decoder completion, even if its pulse
    // occurs before the I2C master finishes its STOP.
    always @(posedge decoder_done) begin
        if (!rst)
            decoder_done_seen = 1'b1;
    end

    // Monitor actual LCD character transfers
    always @(posedge lcd_en) begin
        if (!rst && lcd_rs == 1'b1 && lcd_rw == 1'b0) begin

            $write("%c", lcd_data);

            if (char_count < 13) begin
                if (lcd_data !== expected[char_count]) begin
                    $display(
                        "\n[ERROR] Character %0d: Expected %h, Received %h",
                        char_count,
                        expected[char_count],
                        lcd_data
                    );
                    errors = errors + 1;
                end
            end
            else begin
                $display("\n[ERROR] Unexpected extra LCD character: %h",
                         lcd_data);
                errors = errors + 1;
            end

            char_count = char_count + 1;
        end
    end

    // Send one application packet through the I2C master
    task send_packet;
        input [1:0] count;
        input [7:0] data0;
        input [7:0] data1;
        input [7:0] data2;

        begin
            @(negedge clk);

            byte_count = count;
            byte0 = data0;
            byte1 = data1;
            byte2 = data2;

            decoder_done_seen = 1'b0;

            // Start I2C transaction
            start = 1'b1;

            @(negedge clk);
            start = 1'b0;

            // Wait for I2C master transaction completion
            wait(master_done == 1'b1);

            if (ack_error == 1'b1) begin
                $display("\n[ERROR] I2C ACK error");
                errors = errors + 1;
            end

            // Wait for decoder and LCD operation completion
            wait(decoder_done_seen == 1'b1);

            wait(master_busy == 1'b0);
            wait(decoder_busy == 1'b0);
            wait(lcd_busy == 1'b0);

            repeat (3) @(negedge clk);

            if (decoder_error || lcd_error) begin
                $display("\n[ERROR] Decoder/LCD error");
                errors = errors + 1;
            end
        end
    endtask

    initial begin

        clk = 1'b0;
        rst = 1'b1;
        start = 1'b0;

        byte_count = 0;
        byte0 = 0;
        byte1 = 0;
        byte2 = 0;

        decoder_done_seen = 1'b0;

        char_count = 0;
        errors = 0;

        // Expected ASCII characters: "I2C LCD Ready"
        expected[0]  = 8'h49; // I
        expected[1]  = 8'h32; // 2
        expected[2]  = 8'h43; // C
        expected[3]  = 8'h20; // Space
        expected[4]  = 8'h4C; // L
        expected[5]  = 8'h43; // C
        expected[6]  = 8'h44; // D
        expected[7]  = 8'h20; // Space
        expected[8]  = 8'h52; // R
        expected[9]  = 8'h65; // e
        expected[10] = 8'h61; // a
        expected[11] = 8'h64; // d
        expected[12] = 8'h79; // y

        $display("======================================");
        $display(" I2C TO 16x2 LCD CONTROLLER TEST");
        $display("======================================");

        // Apply reset
        repeat (10) @(negedge clk);
        rst = 1'b0;

        // Wait for LCD initialization
        $display("\nWaiting for LCD initialization...");

        wait(lcd_busy == 1'b0);
        repeat (5) @(negedge clk);

        $display("LCD initialization completed.");

        // Clear LCD using opcode 00 and command 01
        $display("\nSending LCD clear command...");

        send_packet(
            2,
            8'h00,
            8'h01,
            8'h00
        );

        // Display complete message
        $display("\n\nSending message: I2C LCD Ready");
        $display("LCD output:");

        for (i = 0; i < 13; i = i + 1) begin

            // Opcode 01 = character data
            // Second byte = ASCII character
            send_packet(
                2,
                8'h01,
                expected[i],
                8'h00
            );

        end

        // Final verification
        $display("\n\n======================================");
        $display(" SIMULATION SUMMARY");
        $display("======================================");

        $display("Expected message : I2C LCD Ready");
        $display("Characters sent  : %0d", char_count);
        $display("Expected count   : 13");
        $display("I2C ACK error    : %b", ack_error);
        $display("Decoder error    : %b", decoder_error);
        $display("LCD error        : %b", lcd_error);

        if (char_count != 13)
            errors = errors + 1;

        $display("Total errors     : %0d", errors);

        if (errors == 0)
            $display("FINAL RESULT: ALL TESTS PASSED");
        else
            $display("FINAL RESULT: TEST FAILED");

        $display("======================================");

        #1000;
        $finish;
    end

    // Simulation timeout protection
    initial begin
        #100000000;
        $display("\n[ERROR] Simulation timeout!");
        $finish;
    end

endmodule
