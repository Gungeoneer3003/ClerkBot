`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/04/2026 03:20:29 PM
// Design Name: 
// Module Name: chore_selectiontb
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

module chore_selectiontb;

    logic clk;
    logic reset;
    logic next_week;

    logic [2:0] person1_chore;
    logic [2:0] person2_chore;
    logic [2:0] person3_chore;
    logic [2:0] person4_chore;
    logic [2:0] person5_chore;


    chore_selection #(
        .NUM_CHORES(4)
    ) uut (
        .clk(clk),
        .reset(reset),
        .next_week(next_week),
        .person1_chore(person1_chore),
        .person2_chore(person2_chore),
        .person3_chore(person3_chore),
        .person4_chore(person4_chore),
        .person5_chore(person5_chore)
    );


    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Test inputs
    initial begin
        reset = 1;
        next_week = 0;

        #10;
        reset = 0;

        // Week 1
        #20;

        // go to the next week
        repeat (6) begin
            next_week = 1;
            #10;

            next_week = 0;
            #20;
        end

        $finish;
    end

endmodule
