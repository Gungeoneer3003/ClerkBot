`timescale 1ns / 1ps

module ClerkBotTop_tb;

    // Short counts exercise the board logic without waiting real seconds
    localparam integer TEST_CLOCK_HZ = 64;
    localparam integer TEST_DEBOUNCE_CYCLES = 3;
    localparam integer TEST_DIGIT_CYCLES = 2;
    localparam integer DISPLAY_SCAN_CYCLES = 4 * TEST_DIGIT_CYCLES;
    localparam integer SETTLE_CYCLES = TEST_DEBOUNCE_CYCLES + 5;
    localparam integer HOLD_CYCLES = 2 * SETTLE_CYCLES;

    localparam integer CENTER_BUTTON   = 0;
    localparam integer START_BUTTON    = 1;
    localparam integer COMPLETE_BUTTON = 2;
    localparam integer REJECT_BUTTON   = 3;
    localparam integer WEEK_BUTTON     = 4;
    localparam integer VISITOR_SWITCH  = 3;
    localparam integer GUEST_SWITCH    = 4;

    localparam logic [6:0] SEG_ZERO = 7'b1000000;
    localparam logic [6:0] SEG_ONE  = 7'b1111001;
    localparam logic [6:0] SEG_TWO  = 7'b0100100;
    localparam logic [1:0] IN_PROGRESS = 2'd2;
    localparam logic [1:0] FINISHED_ON_TIME = 2'd1;

    // With five scheduled chores, the two highest pending LEDs stay off
    localparam logic [6:0] ALL_SCHEDULED_DUE = 7'b0011111;
    localparam logic [6:0] CHORE_TWO_DONE    = 7'b0011101;

    logic clk;
    logic reset_sw;
    logic [4:0] sw;
    logic [4:0] buttons;
    logic [15:0] led;
    logic [6:0] seg;
    logic [3:0] an;
    logic dp;
    logic [15:0] timer_before_tick;

    ClerkBotTop #(
        .CLOCK_HZ(TEST_CLOCK_HZ),
        .DEBOUNCE_CYCLES(TEST_DEBOUNCE_CYCLES),
        .DIGIT_CYCLES(TEST_DIGIT_CYCLES)
    ) dut (
        .clk(clk),
        .reset_sw(reset_sw),
        .sw(sw),
        .btnC(buttons[CENTER_BUTTON]),
        .btnU(buttons[START_BUTTON]),
        .btnR(buttons[COMPLETE_BUTTON]),
        .btnL(buttons[REJECT_BUTTON]),
        .btnD(buttons[WEEK_BUTTON]),
        .led(led),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // Keep the same 100 MHz board clock while accelerating the counters
    always #5 clk = ~clk;

    // Use falling edges to stay clear of the design's register updates
    task automatic wait_clocks(input integer count);
        repeat (count) @(negedge clk);
    endtask

    // Align test stimulus just after a tick, with a bounded wait
    task automatic align_after_second_tick;
        int clocks_waited;

        clocks_waited = 0;
        while (dut.one_second_tick !== 1'b1 &&
               clocks_waited < TEST_CLOCK_HZ) begin
            wait_clocks(1);
            clocks_waited++;
        end
        if (dut.one_second_tick !== 1'b1)
            $fatal(1, "No one-second tick in a configured second");
        wait_clocks(1);
    endtask

    // Hold and release long enough for both debounced transitions
    task automatic press(input integer button_index);
        buttons[button_index] = 1'b1;
        wait_clocks(HOLD_CYCLES);
        buttons[button_index] = 1'b0;
        wait_clocks(SETTLE_CYCLES);
    endtask

    // Observe a full display scan and verify the segment and decimal pins
    task automatic check_display(
        input logic [27:0] expected_segments,
        input logic expected_point = 1'b1
    );
        logic [3:0] seen;
        integer digit;

        seen = '0;
        repeat (DISPLAY_SCAN_CYCLES) begin
            @(negedge clk);
            case (an)
                4'b1110: digit = 0;
                4'b1101: digit = 1;
                4'b1011: digit = 2;
                4'b0111: digit = 3;
                default: $fatal(1, "Expected one active digit, got %b", an);
            endcase
            if (seg !== expected_segments[digit * 7 +: 7])
                $fatal(1, "Wrong segments %b for display digit %d",
                       seg, digit);
            if (dp !== !(expected_point && (digit == 3)))
                $fatal(1, "Wrong decimal point for display digit %d", digit);
            seen[digit] = 1'b1;
        end
        if (seen !== 4'b1111)
            $fatal(1, "Did not see all display digits: %b", seen);
    endtask

    // Check the pending LEDs separately from the guest and selection LEDs
    task automatic check_pending(input logic [6:0] expected);
        if (led[15:9] !== expected)
            $fatal(1, "Expected pending LEDs %b, got %b", expected, led[15:9]);
    endtask

    initial begin
        clk = 1'b0;
        reset_sw = 1'b1;
        sw = '0;
        buttons = '0;

        wait_clocks(SETTLE_CYCLES);
        reset_sw = 1'b0;
        sw[2:0] = 3'd2;
        wait_clocks(SETTLE_CYCLES);
        if (led[8:0] !== 9'b0_00000_010)
            $fatal(1, "Expected roommate 2's chore and no visitors");
        check_pending(ALL_SCHEDULED_DUE);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ZERO});

        // A short bounce and one held press cannot confirm both visitor steps
        sw[VISITOR_SWITCH] = 1'b1;
        sw[GUEST_SWITCH] = 1'b1;
        wait_clocks(SETTLE_CYCLES);
        if (led[8] !== 1'b1)
            $fatal(1, "Visitor mode indicator did not turn on");

        buttons[CENTER_BUTTON] = 1'b1;
        wait_clocks(1);
        buttons[CENTER_BUTTON] = 1'b0;
        wait_clocks(SETTLE_CYCLES);
        press(CENTER_BUTTON);
        if (led[7:3] !== 5'b00000)
            $fatal(1, "Guest status changed before a second stable press");

        // The second press saves for the previously confirmed roommate
        sw[2:0] = 3'd3;
        wait_clocks(SETTLE_CYCLES);
        press(CENTER_BUTTON);
        if (led[7:3] !== 5'b00010)
            $fatal(1, "Expected only roommate 2's visitor LED to turn on");

        // Visitor confirms must not assign a chore in the background
        sw[VISITOR_SWITCH] = 1'b0;
        sw[2:0] = 3'd2;
        wait_clocks(SETTLE_CYCLES);
        press(REJECT_BUTTON);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ZERO});

        // Rejection adds a penalty without turning off the pending LED
        press(CENTER_BUTTON);
        press(REJECT_BUTTON);
        check_pending(ALL_SCHEDULED_DUE);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE});
        if (led[8:3] !== 6'b0_00010)
            $fatal(1, "Leaving visitor mode should preserve the guest LEDs");

        // Start and complete a chore without leaving visitor mode
        press(CENTER_BUTTON);
        sw[VISITOR_SWITCH] = 1'b1;
        wait_clocks(SETTLE_CYCLES);
        align_after_second_tick();
        press(START_BUTTON);
        if (dut.chore_controller.chore_state !== IN_PROGRESS)
            $fatal(1, "Start should still work in visitor mode");

        // The score stays fixed while the point alternates on each tick
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE});
        timer_before_tick = dut.chore_controller.timer;
        wait_clocks(TEST_CLOCK_HZ);
        if (dut.chore_controller.timer !== (timer_before_tick + 16'd1))
            $fatal(1, "Expected one timer tick in a configured second");
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE}, 1'b0);
        wait_clocks(TEST_CLOCK_HZ - DISPLAY_SCAN_CYCLES);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE});
        wait_clocks(TEST_CLOCK_HZ - DISPLAY_SCAN_CYCLES);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE}, 1'b0);

        // Finish in the hidden phase to check that the point returns
        press(COMPLETE_BUTTON);
        if (dut.chore_controller.timing_result !== FINISHED_ON_TIME)
            $fatal(1, "Complete should still work in visitor mode");
        check_pending(CHORE_TWO_DONE);
        check_display({SEG_TWO, SEG_ZERO, SEG_ZERO, SEG_ONE});

        // A new week lights the due chores without clearing guest status
        press(WEEK_BUTTON);
        if (led[8:0] !== 9'b1_00010_011)
            $fatal(1, "Expected rotated chore, visitor mode, and guest LED");
        check_pending(ALL_SCHEDULED_DUE);

        $display("ClerkBotTop_tb PASSED");
        $finish;
    end

endmodule
