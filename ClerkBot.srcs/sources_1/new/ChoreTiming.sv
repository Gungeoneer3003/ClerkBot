`timescale 1ns / 1ps

module ChoreTiming (
    input  logic clk,
    input  logic reset,

    input  logic start,
    input  logic chore_completed,
    input  logic one_second_tick,

    output logic [1:0] state,
    output logic [1:0] result,
    output logic [15:0] timer,
    output logic done_for_cycle
);

    typedef enum logic [1:0] {
        CHORE_FIRST_PERIOD,
        CHORE_SECOND_PERIOD,
        DONE_FOR_CURRENT_CYCLE
    } state_t;

    state_t current_state, next_state;

    logic started;
    logic second_period_expired;

    // Length of each timing period in seconds
    localparam logic [15:0] FIRST_PERIOD_SECONDS  = 16'd7;
    localparam logic [15:0] SECOND_PERIOD_SECONDS = 16'd5;

    // The final tick arrives before the counter would reach the period length
    assign second_period_expired =
        (current_state == CHORE_SECOND_PERIOD) && one_second_tick &&
        (timer == (SECOND_PERIOD_SECONDS - 16'd1));

    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            current_state <= CHORE_FIRST_PERIOD;
        else
            current_state <= next_state;
    end

    always_comb begin
        next_state = current_state;

        case (current_state)

            CHORE_FIRST_PERIOD:
                if (started) begin
                    if (chore_completed)
                        next_state = DONE_FOR_CURRENT_CYCLE;
                    else if (one_second_tick && timer == (FIRST_PERIOD_SECONDS - 16'd1))
                        next_state = CHORE_SECOND_PERIOD;
                end

            CHORE_SECOND_PERIOD:
                if (chore_completed)
                    next_state = DONE_FOR_CURRENT_CYCLE;
                else if (second_period_expired)
                    next_state = DONE_FOR_CURRENT_CYCLE;

            DONE_FOR_CURRENT_CYCLE:
                next_state = CHORE_FIRST_PERIOD;

            default:
                next_state = CHORE_FIRST_PERIOD;

        endcase
    end

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            timer   <= 0;
            result  <= 0;
            started <= 0;
        end

        else begin
            if (current_state == CHORE_FIRST_PERIOD &&
                start && !started)
                started <= 1;
            else if (current_state == DONE_FOR_CURRENT_CYCLE)
                started <= 0;

            if (current_state == DONE_FOR_CURRENT_CYCLE)
                timer <= 0;
            else if (!started)
                timer <= 0;
            else if (next_state != current_state)
                timer <= 0;
            else if (one_second_tick)
                timer <= timer + 1;

            if (current_state == CHORE_FIRST_PERIOD &&
                start && !started)
                result <= 0;
            else if (current_state == CHORE_FIRST_PERIOD &&
                     started && chore_completed)
                result <= 1;
            else if (current_state == CHORE_SECOND_PERIOD &&
                     chore_completed)
                result <= 2;
            else if (second_period_expired)
                result <= 3;
        end
    end

    assign state = current_state;

    assign done_for_cycle =
        (current_state == DONE_FOR_CURRENT_CYCLE);

endmodule

