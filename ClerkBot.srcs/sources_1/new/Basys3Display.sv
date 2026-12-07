`timescale 1ns / 1ps

// Displays a roommate ID followed by a three-digit decimal penalty score
module Basys3Display #(
    parameter integer DIGIT_CYCLES = 100_000
) (
    input  logic clk,
    input  logic reset,
    input  logic [2:0] roommate_id,
    input  logic [7:0] score,
    input  logic show_separator,
    output logic [6:0] seg,
    output logic [3:0] an,
    output logic dp
);

    localparam integer COUNT_WIDTH =
        (DIGIT_CYCLES > 1) ? $clog2(DIGIT_CYCLES) : 1;
    localparam logic [COUNT_WIDTH-1:0] LAST_COUNT =
        COUNT_WIDTH'(DIGIT_CYCLES - 1);
    localparam logic [1:0] ROOMMATE_DIGIT = 2'd3;
    localparam logic [2:0] LAST_ROOMMATE = 3'd5;
    localparam integer SCORE_DIGITS = 3;
    localparam integer DIGIT_WIDTH = 4;

    logic [COUNT_WIDTH-1:0] scan_count;
    logic [1:0] digit_index;
    logic [11:0] decimal_score;
    logic [3:0] digit;
    logic [6:0] decoded_segments;
    logic display_enabled;

    // Convert binary to decimal with the shift-and-add-3 algorithm
    function automatic logic [11:0] score_to_decimal(input logic [7:0] value);
        logic [11:0] digits;
        int start_bit;

        digits = '0;
        for (int bit_id = $bits(value) - 1; bit_id >= 0; bit_id--) begin
            // Correct digits that would exceed 9 when shifted left
            for (int place = 0; place < SCORE_DIGITS; place++) begin
                start_bit = place * DIGIT_WIDTH;
                if (digits[start_bit +: DIGIT_WIDTH] >= 4'd5)
                    digits[start_bit +: DIGIT_WIDTH] =
                        digits[start_bit +: DIGIT_WIDTH] + 4'd3;
            end
            digits = {digits[10:0], value[bit_id]};
        end
        return digits;
    endfunction

    // Reuse the lab's active-low segment patterns for the selected digit
    hex_decoder decoder (
        .hex_value(digit),
        .seg(decoded_segments)
    );

    // Scan from right to left, one digit per millisecond at the default rate
    always_ff @(posedge clk) begin
        if (reset) begin
            scan_count <= '0;
            digit_index <= '0;
        end
        else if (scan_count == LAST_COUNT) begin
            scan_count <= '0;
            digit_index <= digit_index + 1'b1;
        end
        else
            scan_count <= scan_count + 1'b1;
    end

    assign decimal_score = score_to_decimal(score);

    // Blank both segments and anodes during reset or for an invalid ID
    assign display_enabled = !reset && (roommate_id != '0) &&
                             (roommate_id <= LAST_ROOMMATE);
    assign seg = display_enabled ? decoded_segments : '1;

    // Enable one digit and show the optional point after the roommate ID
    always_comb begin
        case (digit_index)
            2'd0: digit = decimal_score[3:0];
            2'd1: digit = decimal_score[7:4];
            2'd2: digit = decimal_score[11:8];
            default: digit = {1'b0, roommate_id};
        endcase

        an = '1;
        dp = 1'b1;
        if (display_enabled) begin
            an[digit_index] = 1'b0;
            dp = !(show_separator && (digit_index == ROOMMATE_DIGIT));
        end
    end

endmodule
