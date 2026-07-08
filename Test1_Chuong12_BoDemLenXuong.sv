// =============================================================================
// Test1_Chuong12_BoDemLenXuong.sv
// Bai test 1 (ung voi Chuong 12 cua sach): bo dem tang/giam bang 2 nut nhan.
//   - Nhan KEY0 -> bo dem +1 ; nhan KEY1 -> bo dem -1.
//   - Thiet ke theo tu duy MODULE HOA: 2 khoi chong doi doc lap (key_filter)
//     ghep voi 1 khoi dieu khien bo dem (led_ctrl) trong file top.
//   - Viet bang VERILOG-2001 THUAN (khong dung logic/always_ff/always_comb)
//     de tuong thich voi bo tong hop Gowin khi project khong bat rieng che
//     do "SystemVerilog 2012" (mac dinh Gowin parse .sv theo Verilog-2001).
//
// Mo phong (ModelSim):
//   vlib work
//   vlog Test1_Chuong12_BoDemLenXuong.sv
//   vsim -c tb_ch12 -do "run -all; quit"
//
// Tong hop len board (Gowin EDA):
//   Them file nay + ch12.cst + ch12.sdc, dat Top Module = top_ch12.
// =============================================================================

// ---------------------------------------------------------------- key_filter
// Dong bo 2 tang FF (chong metastable) + bo dem on dinh (chong doi).
module key_filter #(
    parameter DEBOUNCE_CNT = 20   // so chu ky can on dinh (rut gon de mo phong nhanh)
)(
    input  wire Clk,
    input  wire Rst_n,
    input  wire key_in,      // dau vao tho, tich cuc thap (nut nhan noi GND)
    output reg  key_flag,
    output reg  key_state
);
    reg s1, s2;
    always @(posedge Clk or negedge Rst_n)
        if (!Rst_n) begin s1 <= 1'b1; s2 <= 1'b1; end
        else        begin s1 <= key_in; s2 <= s1; end

    wire level_raw;
    assign level_raw = ~s2;   // doi active-low -> active-high cho de xu ly

    reg [31:0] cnt;
    reg        level_stable;
    always @(posedge Clk or negedge Rst_n)
        if (!Rst_n) begin
            cnt          <= 32'd0;
            level_stable <= 1'b0;
            key_state    <= 1'b0;
            key_flag     <= 1'b0;
        end else if (level_raw != level_stable) begin
            level_stable <= level_raw;   // muc vua doi -> dem lai tu dau
            cnt          <= 32'd0;
            key_flag     <= 1'b0;
        end else if (cnt < DEBOUNCE_CNT) begin
            cnt      <= cnt + 1'b1;
            key_flag <= 1'b0;
        end else begin
            // Chi phat xung khi XAC NHAN canh NHAN (0->1), khong phat khi nha,
            // de moi lan bam chi sinh dung 1 xung.
            key_flag  <= (level_stable == 1'b1) && (key_state == 1'b0);
            key_state <= level_stable;
        end
endmodule

// ------------------------------------------------------------------ led_ctrl
module led_ctrl(
    input  wire       Clk,
    input  wire       Rst_n,
    input  wire       key_flag0, key_flag1,
    output wire [3:0] led
);
    reg [3:0] led_r;
    always @(posedge Clk or negedge Rst_n)
        if (!Rst_n)             led_r <= 4'b0000;
        else if (key_flag0)     led_r <= led_r + 4'b1;   // KEY0: +1
        else if (key_flag1)     led_r <= led_r - 4'b1;   // KEY1: -1
    assign led = led_r;   // LED tich cuc CAO (mach transistor NPN tren board)
endmodule

// --------------------------------------------------------------- key_led_top
module key_led_top #(
    parameter DEBOUNCE_CNT = 20   // mac dinh nho, danh cho mo phong
)(
    input  wire       Clk, Rst_n,
    input  wire       key_in0, key_in1,
    output wire [3:0] led
);
    wire key_flag0, key_flag1, key_state0, key_state1;
    key_filter #(.DEBOUNCE_CNT(DEBOUNCE_CNT)) u_key0(.Clk(Clk), .Rst_n(Rst_n), .key_in(key_in0),
                       .key_flag(key_flag0), .key_state(key_state0));
    key_filter #(.DEBOUNCE_CNT(DEBOUNCE_CNT)) u_key1(.Clk(Clk), .Rst_n(Rst_n), .key_in(key_in1),
                       .key_flag(key_flag1), .key_state(key_state1));
    led_ctrl   u_led (.Clk(Clk), .Rst_n(Rst_n),
                       .key_flag0(key_flag0), .key_flag1(key_flag1), .led(led));
endmodule

// ============================================================================
// TESTBENCH
// ============================================================================
module tb_ch12;
    localparam CLK_PERIOD = 20;   // 50 MHz

    reg clk, rst_n;
    reg key_in0, key_in1;
    wire [3:0] led;

    key_led_top dut(.Clk(clk), .Rst_n(rst_n),
                     .key_in0(key_in0), .key_in1(key_in1), .led(led));

    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    initial begin
        key_in0 = 1'b1; key_in1 = 1'b1;   // idle = 1 (active-low)
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);
        $display("[T=%0t] RESET -> led=%b (ky vong 0000)", $time, led);

        // TC12.2: bam KEY0 (+1) ba lan
        key_in0 = 1'b0; repeat (40) @(posedge clk); key_in0 = 1'b1; repeat (40) @(posedge clk);
        $display("[T=%0t] Sau KEY0 x1 -> led=%b", $time, led);
        key_in0 = 1'b0; repeat (40) @(posedge clk); key_in0 = 1'b1; repeat (40) @(posedge clk);
        $display("[T=%0t] Sau KEY0 x2 -> led=%b", $time, led);
        key_in0 = 1'b0; repeat (40) @(posedge clk); key_in0 = 1'b1; repeat (40) @(posedge clk);
        $display("[T=%0t] Sau KEY0 x3 -> led=%b (ky vong 0011)", $time, led);

        // TC12.3: bam KEY1 (-1) mot lan
        key_in1 = 1'b0; repeat (40) @(posedge clk); key_in1 = 1'b1; repeat (40) @(posedge clk);
        $display("[T=%0t] Sau KEY1 x1 -> led=%b (ky vong 0010)", $time, led);

        // TC12.5: giu KEY0 that lau (chi cong dung 1 lan nho phat hien canh)
        key_in0 = 1'b0;
        repeat (200) @(posedge clk);
        key_in0 = 1'b1;
        repeat (10) @(posedge clk);
        $display("[T=%0t] Sau khi GIU KEY0 lau -> led=%b (ky vong chi +1 => 0011)", $time, led);

        if (led === 4'b0011)
            $display(">>> KET QUA: PASS (led = %b dung ky vong)", led);
        else
            $display(">>> KET QUA: FAIL (led = %b, ky vong 0011)", led);

        $stop;
    end
endmodule

// ============================================================================
// TOP CHO BOARD THAT -- tong hop & nap xuong kit ACG525 (dung voi ch12.cst/.sdc)
//   Chan: clk=T9, rst_n=C15(KEY2), key_in0=B16(KEY0,+1), key_in1=A15(KEY1,-1),
//         led[3:0]=D14/C14/B9/A9.
// ============================================================================
module top_ch12(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       key_in0,
    input  wire       key_in1,
    output wire [3:0] led
);
    // DEBOUNCE_CNT that = 500_000 chu ky @50MHz ~ 10ms (khac voi mac dinh
    // rut gon dung trong testbench mo phong o tren).
    key_led_top #(.DEBOUNCE_CNT(500000)) u_top(
        .Clk(clk), .Rst_n(rst_n),
        .key_in0(key_in0), .key_in1(key_in1), .led(led)
    );
endmodule
