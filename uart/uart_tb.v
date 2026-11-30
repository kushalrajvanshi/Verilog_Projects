`timescale 1ns/1ps

module tb_uart_tx;
    // Fast "baud rate" so the waveform is short: 100 MHz / 10 Mbaud = 10 clocks per bit.
    // For a real design use BAUD_RATE = 115200 (868 clocks per bit at 100 MHz).
    parameter CLK_FREQ  = 100_000_000;
    parameter BAUD_RATE = 10_000_000;
    localparam CPB      = CLK_FREQ / BAUD_RATE;

    reg        clk, rst, tx_start;
    reg  [7:0] tx_data;
    wire       tx, tx_busy, tx_done;

    reg  [7:0] rx_data;                  // byte captured by the receiver model
    reg        start_ok, stop_ok;
    integer    k, errors;

    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) dut (
        .clk(clk), .rst(rst), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx), .tx_busy(tx_busy), .tx_done(tx_done)
    );

    // 10 ns clock
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Receiver model: waits for the start bit, samples every bit near its middle
    initial begin
        rx_data = 8'd0; start_ok = 0; stop_ok = 0;
        forever begin
            @(negedge tx);                              // start bit begins
            start_ok = 0; stop_ok = 0;
            repeat (CPB/2) @(posedge clk);
            start_ok = (tx === 1'b0);
            for (k = 0; k < 8; k = k + 1) begin
                repeat (CPB) @(posedge clk);
                rx_data[k] = tx;                        // LSB first
            end
            repeat (CPB) @(posedge clk);
            stop_ok = (tx === 1'b1);
        end
    end

    // Send one byte and check what the receiver model saw
    task send_byte(input [7:0] d);
        begin
            @(posedge clk); #1;
            tx_data = d; tx_start = 1'b1;
            @(posedge clk); #1;
            tx_start = 1'b0;

            if (!tx_busy) begin
                errors = errors + 1;
                $display("FAIL: tx_busy not high after start");
            end

            @(posedge tx_done); #1;

            if (tx_busy) begin
                errors = errors + 1;
                $display("FAIL: tx_busy still high after tx_done");
            end
            if ((rx_data !== d) || !start_ok || !stop_ok) begin
                errors = errors + 1;
                $display("FAIL: sent %h, received %h (start_ok=%b stop_ok=%b)",
                         d, rx_data, start_ok, stop_ok);
            end else
                $display("OK: sent %h, received %h", d, rx_data);
        end
    endtask

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_uart_tx);

        errors   = 0;
        rst      = 1'b1;
        tx_start = 1'b0;
        tx_data  = 8'd0;
        repeat (3) @(posedge clk);
        #1 rst = 1'b0;
        repeat (2) @(posedge clk);

        send_byte(8'h55);     // 01010101: alternating bits
        send_byte(8'hA3);
        send_byte(8'h00);     // all zeros
        send_byte(8'hFF);     // all ones

        if (errors == 0)
            $display("PASS: all bytes transmitted correctly.");
        else
            $display("FAIL: %0d checks failed.", errors);

        // Final change so EPWave shows the idle line after the last frame
        repeat (5) @(posedge clk);
        tx_data = 8'h00;
        #10;
        $finish;
    end
endmodule