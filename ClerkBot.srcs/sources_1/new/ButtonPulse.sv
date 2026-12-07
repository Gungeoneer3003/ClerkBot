`timescale 1ns / 1ps

// Emits one clock-wide pulse for each stable button press
module ButtonPulse #(
    parameter integer DEBOUNCE_CYCLES = 1_000_000
) (
    input  logic clk,
    input  logic reset,
    input  logic button,
    output logic pulse
);

    localparam integer COUNT_WIDTH =
        (DEBOUNCE_CYCLES > 1) ? $clog2(DEBOUNCE_CYCLES) : 1;
    localparam logic [COUNT_WIDTH-1:0] LAST_COUNT =
        COUNT_WIDTH'(DEBOUNCE_CYCLES - 1);

    (* ASYNC_REG = "TRUE" *) logic [1:0] button_sync;
    logic stable_button;
    logic [COUNT_WIDTH-1:0] change_count;

    // Two registers synchronize the asynchronous pushbutton input
    always_ff @(posedge clk) begin
        if (reset)
            button_sync <= '0;
        else
            button_sync <= {button_sync[0], button};
    end

    // Require consecutive changed samples on both press and release
    always_ff @(posedge clk) begin
        if (reset) begin
            stable_button <= 1'b0;
            change_count <= '0;
            pulse <= 1'b0;
        end
        else begin
            pulse <= 1'b0;
            if (button_sync[1] == stable_button)
                change_count <= '0;
            else if (change_count == LAST_COUNT) begin
                stable_button <= button_sync[1];
                change_count <= '0;
                pulse <= button_sync[1];
            end
            else
                change_count <= change_count + 1'b1;
        end
    end

endmodule
