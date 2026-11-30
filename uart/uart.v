module uart_tx #(
    parameter CLK_FREQ  = 100_000_000,   // system clock in Hz
    parameter BAUD_RATE = 115200         // bits per second
)(
    input  wire       clk,
    input  wire       rst,               // synchronous, active high
    input  wire       tx_start,          // pulse high for 1 clock to send tx_data
    input  wire [7:0] tx_data,
    output reg        tx,                // serial line (idles high)
    output wire       tx_busy,           // high while a frame is being sent
    output reg        tx_done            // 1-clock pulse when the frame has finished
);
    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam IDLE  = 2'd0,
               START = 2'd1,
               DATA  = 2'd2,
               STOP  = 2'd3;

    reg [1:0]  state;
    reg [31:0] clk_cnt;                  // counts clocks within one bit
    reg [2:0]  bit_idx;                  // which data bit is being sent
    reg [7:0]  shreg;                    // copy of tx_data

    assign tx_busy = (state != IDLE);

    always @(posedge clk) begin
        if (rst) begin
            state   <= IDLE;
            tx      <= 1'b1;
            tx_done <= 1'b0;
            clk_cnt <= 0;
            bit_idx <= 0;
            shreg   <= 8'd0;
        end else begin
            tx_done <= 1'b0;

            case (state)
                IDLE: begin
                    tx      <= 1'b1;
                    clk_cnt <= 0;
                    bit_idx <= 0;
                    if (tx_start) begin
                        shreg <= tx_data;        // latch data
                        state <= START;
                    end
                end

                START: begin
                    tx <= 1'b0;                  // start bit
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        state   <= DATA;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                DATA: begin
                    tx <= shreg[bit_idx];        // LSB first
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 0;
                            state   <= STOP;
                        end else
                            bit_idx <= bit_idx + 1'b1;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                STOP: begin
                    tx <= 1'b1;                  // stop bit
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        tx_done <= 1'b1;
                        state   <= IDLE;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end
            endcase
        end
    end
endmodule