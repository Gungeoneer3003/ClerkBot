`timescale 1ns / 1ps

// Connects the chore and visitor modules to the Basys 3 board controls
module ClerkBotTop #(
    parameter integer CLOCK_HZ = 100_000_000,
    parameter integer DEBOUNCE_CYCLES = 1_000_000,
    parameter integer DIGIT_CYCLES = 100_000
) (
    input  logic clk,
    input  logic reset_sw,
    input  logic [4:0] sw,
    input  logic btnC,
    input  logic btnU,
    input  logic btnR,
    input  logic btnL,
    input  logic btnD,

    output logic [15:0] led,
    output logic [6:0] seg,
    output logic [3:0] an,
    output logic dp
);

    localparam integer SECOND_COUNTER_WIDTH =
        (CLOCK_HZ > 1) ? $clog2(CLOCK_HZ) : 1;
    localparam logic [SECOND_COUNTER_WIDTH-1:0] LAST_SECOND_COUNT =
        SECOND_COUNTER_WIDTH'(CLOCK_HZ - 1);

    // Match the IN_PROGRESS state code exported by ChoreState
    localparam logic [1:0] CHORE_IN_PROGRESS = 2'd2;

    (* ASYNC_REG = "TRUE" *) logic [1:0] reset_sync = '1;
    (* ASYNC_REG = "TRUE" *) logic [4:0] switches_meta, switches_sync;
    logic reset;

    logic [4:0] raw_buttons, button_pulses;
    logic center_pulse, start, chore_completed, reject, next_week;
    logic [2:0] roommate_select, selected_chore;
    logic [7:1] pending_chores;
    logic [7:0] score;
    logic visitor_mode, guest_present;
    logic [4:0] guest_status;

    logic [SECOND_COUNTER_WIDTH-1:0] second_count;
    logic one_second_tick;
    logic [1:0] chore_state;
    logic timer_running;
    logic separator_hidden;
    logic show_separator;

    // Assert reset immediately and release it on the board clock
    always_ff @(posedge clk or posedge reset_sw) begin
        if (reset_sw)
            reset_sync <= '1;
        else
            reset_sync <= {reset_sync[0], 1'b0};
    end
    assign reset = reset_sync[1];

    // Bring the slide switches into the board clock domain before use
    always_ff @(posedge clk) begin
        if (reset) begin
            switches_meta <= '0;
            switches_sync <= '0;
        end
        else begin
            switches_meta <= sw;
            switches_sync <= switches_meta;
        end
    end
    assign {guest_present, visitor_mode, roommate_select} = switches_sync;

    // Down advances the week; left rejects; right completes; up starts
    assign raw_buttons = {btnD, btnL, btnR, btnU, btnC};
    assign {next_week, reject, chore_completed, start, center_pulse} =
        button_pulses;

    for (genvar index = 0; index < $bits(raw_buttons); index++) begin : keys
        ButtonPulse #(
            .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
        ) debounce (
            .clk(clk),
            .reset(reset),
            .button(raw_buttons[index]),
            .pulse(button_pulses[index])
        );
    end

    // Use a clock enable rather than creating a second clock for the timer
    assign one_second_tick = !reset && (second_count == LAST_SECOND_COUNT);
    always_ff @(posedge clk) begin
        if (reset || one_second_tick)
            second_count <= '0;
        else
            second_count <= second_count + 1'b1;
    end

    // Start with the separator visible and toggle it on each running tick
    assign timer_running = (chore_state == CHORE_IN_PROGRESS);
    always_ff @(posedge clk) begin
        if (reset || !timer_running)
            separator_hidden <= 1'b0;
        else if (one_second_tick)
            separator_hidden <= !separator_hidden;
    end
    assign show_separator = !timer_running || !separator_hidden;

    // Center only assigns chores when the visitor editor is off
    ClerkBot chore_controller (
        .clk(clk),
        .reset(reset),
        .roommate_select(roommate_select),
        .next_week(next_week),
        .assign_chore(center_pulse && !visitor_mode),
        .reject(reject),
        .instant_finish(1'b0), // No spare pushbutton in this layout
        .start(start),
        .chore_completed(chore_completed),
        .one_second_tick(one_second_tick),
        .selected_chore(selected_chore),
        .pending_chores(pending_chores),
        .active_roommate(),
        .active_chore(),
        .chore_state(chore_state),
        .score(score),
        .timer(),
        .timing_result()
    );

    // In visitor mode the first press selects a roommate and the next saves
    VisitorStatus visitor_editor (
        .clk(clk),
        .reset(reset),
        .visitor_mode(visitor_mode),
        .roommate_select(roommate_select),
        .guest_present(guest_present),
        .confirm(center_pulse && visitor_mode),
        .state(),
        .selected_roommate(),
        .guest_status(guest_status),
        .status_saved()
    );

    // The high LEDs show pending chores and the low LEDs keep their layout
    assign led[15:9] = pending_chores;
    assign led[8:0] = {visitor_mode, guest_status, selected_chore};

    Basys3Display #(
        .DIGIT_CYCLES(DIGIT_CYCLES)
    ) score_display (
        .clk(clk),
        .reset(reset),
        .roommate_id(roommate_select),
        .score(score),
        .show_separator(show_separator),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

endmodule
