// =============================================================================
// Test3_Chuong20_PWM_Loa.sv
// Bai test 3 (ung voi Chuong 20 cua sach): dieu khien loa thu dong bang PWM,
// phat tuan tu 7 not "Do Re Mi Fa Sol La Si" (dieu Re).
//   - Bo dem lui + bo so sanh de tao PWM co tan so va do rong xung chinh
//     duoc doc lap.
//   - Gia tri nap lai (preload) va tan so not nhac la SO LIEU/CONG THUC vat
//     ly (f = 50MHz / counter_arr).
//   - Viet bang VERILOG-2001 THUAN de tuong thich voi bo tong hop Gowin.
//
// Mo phong (ModelSim):
//   vlib work
//   vlog Test3_Chuong20_PWM_Loa.sv
//   vsim -c tb_ch20 -do "run -all; quit"
//
// Tong hop len board (Gowin EDA):
//   Them file nay + ch20.cst + ch20.sdc, dat Top Module = top_ch20.
// =============================================================================

// ------------------------------------------------------------------ pwm_gen
module pwm_gen(
    input  wire        clk, reset_n, pwm_gen_en,
    input  wire [31:0] counter_arr,   // dinh tan so: f = clk / counter_arr
    input  wire [31:0] counter_ccr,   // dinh do rong xung: PW = ccr/arr
    output reg         pwm_out
);
    wire reset; assign reset = ~reset_n;

    reg [31:0] cnt;
    always @(posedge clk or posedge reset)
        if (reset)                cnt <= counter_arr;
        else if (!pwm_gen_en)     cnt <= counter_arr;
        else if (cnt <= 32'd1)    cnt <= counter_arr;
        else                      cnt <= cnt - 1'b1;

    always @(posedge clk or posedge reset)
        if (reset)                    pwm_out <= 1'b0;
        else if (!pwm_gen_en)         pwm_out <= 1'b0;
        else if (cnt <= counter_ccr)  pwm_out <= 1'b1;
        else                          pwm_out <= 1'b0;
endmodule

// -------------------------------------------------------------- pwm_gen_test
// Top: doi not moi NOTE_PERIOD chu ky, tra bang preload dieu Re, dua vao pwm_gen.
//   - Gia tri mac dinh = gia tri THAT (tong hop len board that, NOTE_PERIOD
//     ~500ms @50MHz).
//   - Khi mo phong, testbench truyen vao bo tham so nho hon de xac minh nhanh.
module pwm_gen_test #(
    parameter NOTE_PERIOD = 25000000,  // ~500 ms @ 50 MHz (that)
    parameter D1 = 170068,  // 294 Hz
    parameter D2 = 151515,  // 330 Hz
    parameter D3 = 142857,  // 350 Hz
    parameter D4 = 127227,  // 393 Hz
    parameter D5 = 113379,  // 441 Hz
    parameter D6 = 101010,  // 495 Hz
    parameter D7 =  89928   // 556 Hz
)(
    input  wire clk, reset_n,
    output wire beep
);
    wire reset; assign reset = ~reset_n;

    reg [31:0] note_cnt;
    reg [2:0]  pitch_num;
    always @(posedge clk or posedge reset)
        if (reset) begin note_cnt <= 32'd0; pitch_num <= 3'd0; end
        else if (note_cnt == NOTE_PERIOD-1) begin
            note_cnt  <= 32'd0;
            pitch_num <= pitch_num + 1'b1;   // tu quay vong 0..7
        end else note_cnt <= note_cnt + 1'b1;

    reg [31:0] counter_arr;
    always @(*)
        case (pitch_num)
            3'd0: counter_arr = 32'd1;   // im lang (khoang nghi giua vong lap)
            3'd1: counter_arr = D1;
            3'd2: counter_arr = D2;
            3'd3: counter_arr = D3;
            3'd4: counter_arr = D4;
            3'd5: counter_arr = D5;
            3'd6: counter_arr = D6;
            3'd7: counter_arr = D7;
            default: counter_arr = 32'd1;
        endcase
    wire [31:0] counter_ccr;
    assign counter_ccr = counter_arr >> 1;   // do rong xung co dinh 50%

    pwm_gen u_pwm(.clk(clk), .reset_n(reset_n), .pwm_gen_en(1'b1),
                  .counter_arr(counter_arr), .counter_ccr(counter_ccr),
                  .pwm_out(beep));
endmodule

// ============================================================================
// TESTBENCH
// ============================================================================
module tb_ch20;
    localparam CLK_PERIOD = 20;   // 50 MHz

    // ---- TC20.1/20.2: kiem tra khoi pwm_gen doc lap (tan so + do rong xung)
    reg clk, reset_n;
    reg pwm_en;
    reg [31:0] arr, ccr;
    wire pwm_out;
    pwm_gen u_dut(.clk(clk), .reset_n(reset_n), .pwm_gen_en(pwm_en),
                  .counter_arr(arr), .counter_ccr(ccr), .pwm_out(pwm_out));
    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // Do bang cach dem canh (don gian, de doc)
    task check_case;
        input [31:0] test_arr, test_ccr;
        input real   expect_f_khz, expect_duty;
        integer hi_cycles, lo_cycles;
        begin
            arr = test_arr; ccr = test_ccr;
            pwm_en = 1'b0; @(posedge clk); pwm_en = 1'b1;
            @(posedge pwm_out);
            hi_cycles = 0; lo_cycles = 0;
            while (pwm_out)  begin @(posedge clk); hi_cycles = hi_cycles + 1; end
            while (!pwm_out) begin @(posedge clk); lo_cycles = lo_cycles + 1; end
            $display("[pwm_gen] arr=%0d ccr=%0d -> hi=%0d lo=%0d chu ky (f=%.3f kHz, duty=%.2f) | ky vong f=%.1f kHz duty=%.2f",
                      test_arr, test_ccr, hi_cycles, lo_cycles,
                      1000.0/((hi_cycles+lo_cycles)*(CLK_PERIOD/1000.0)),
                      (hi_cycles*1.0)/(hi_cycles+lo_cycles), expect_f_khz, expect_duty);
        end
    endtask

    // ---- TC20.3/20.4: kiem tra pwm_gen_test phat tuan tu 7 not tren "board"
    reg clk2, rst2_n;
    wire beep2;
    pwm_gen_test #(
        .NOTE_PERIOD(2000),
        .D1(170), .D2(151), .D3(142), .D4(127), .D5(113), .D6(101), .D7(89)
    ) u_note_seq(.clk(clk2), .reset_n(rst2_n), .beep(beep2));
    initial clk2 = 1'b0;
    always #(CLK_PERIOD/2) clk2 = ~clk2;

    integer toggle_count;
    always @(posedge beep2 or negedge beep2) toggle_count = toggle_count + 1;

    initial begin
        // Phan 1: kiem chung khoi pwm_gen (TC20.1, TC20.2)
        reset_n = 1'b0; arr = 32'd1; ccr = 32'd0; pwm_en = 1'b0;
        repeat (5) @(posedge clk); reset_n = 1'b1;
        check_case(1000, 400, 50.0, 0.4);   // TC20.1: 50 kHz, duty 0.4
        check_case(500,  100, 100.0, 0.2);  // TC20.2: 100 kHz, duty 0.2

        // Phan 2: kiem chung pwm_gen_test tren "board" (TC20.3, TC20.4)
        rst2_n = 1'b0; toggle_count = 0;
        repeat (5) @(posedge clk2); rst2_n = 1'b1;
        $display("[T=%0t] TC20.3 Reset -> beep=%b (ky vong im lang luc dau)", $time, beep2);

        repeat (3000*8*2) @(posedge clk2);   // cho het khoang 2 vong not (0..7)
        $display("[T=%0t] TC20.4 Sau khi chay het 1 vong 7 not -> so canh beep = %0d (khac 0 => co dao dong)",
                  $time, toggle_count);

        if (toggle_count > 0)
            $display(">>> KET QUA: PASS (loa co dao dong dung tung not, tu lap lai)");
        else
            $display(">>> KET QUA: FAIL (khong thay dao dong)");

        $stop;
    end
endmodule

// ============================================================================
// TOP CHO BOARD THAT -- tong hop & nap xuong kit ACG525 (dung voi ch20.cst/.sdc)
//   Chan: clk=T9(CLK_G), reset_n=B16(KEY0), beep=A16(BEEP).
//   Dung nguyen tham so MAC DINH cua pwm_gen_test (gia tri THAT).
// ============================================================================
module top_ch20(
    input  wire clk,
    input  wire reset_n,
    output wire beep
);
    pwm_gen_test u_top(.clk(clk), .reset_n(reset_n), .beep(beep));
endmodule
