`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 01:17:24 PM
// Design Name: 
// Module Name: chore_selection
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

module chore_selection #(
    parameter integer NUM_CHORES = 5  // any number from 0 - 7 is fine
) (
    input logic clk,
    input logic reset,
    input logic next_week,

    // chore rotation for 5 people
    output logic [2:0] person1_chore,
    output logic [2:0] person2_chore,
    output logic [2:0] person3_chore,
    output logic [2:0] person4_chore,
    output logic [2:0] person5_chore
);

    // position each roommate is in
    logic [2:0] person_offset;

    // tracks where to start choosing chores when there are more than 5 people
    logic [2:0] chore_offset;


    // update rotation when its a new cycle (new week)
    always_ff @(posedge clk) begin
        if (reset) begin
            person_offset <= 0;
            chore_offset  <= 0;
        end
        else if (next_week) begin

            if (person_offset == 4)
                person_offset <= 0;
            else
                person_offset <= person_offset + 1'b1;

            if (NUM_CHORES > 5) begin
                if (chore_offset == NUM_CHORES - 1)
                    chore_offset <= 0;
                else
                    chore_offset <= chore_offset + 1'b1;
            end
        end
    end


    // assigning chore to one person
    function automatic logic [2:0] get_chore(
        input integer person_index
    );

        integer slot;
        integer chore_index;

        begin
            slot = person_index + person_offset;

            if (slot >= 5)
                slot = slot - 5;

            if (NUM_CHORES == 0 ||
               (NUM_CHORES < 5 && slot >= NUM_CHORES)) begin

                get_chore = 0;
            end

            else if (NUM_CHORES <= 5) begin
                get_chore = slot + 1;
            end

            else begin
                chore_index = slot + chore_offset;

                if (chore_index >= NUM_CHORES)
                    chore_index = chore_index - NUM_CHORES;

                get_chore = chore_index + 1;
            end
        end
    endfunction

    // getting the assignment for each roommate
    always_comb begin
        person1_chore = get_chore(0);
        person2_chore = get_chore(1);
        person3_chore = get_chore(2);
        person4_chore = get_chore(3);
        person5_chore = get_chore(4);
    end

endmodule
