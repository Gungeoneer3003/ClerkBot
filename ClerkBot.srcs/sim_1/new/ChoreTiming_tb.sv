`timescale 1ns / 1ps

module ChoreTiming_tb;

    logic clk;
    logic reset;
    logic start;
    logic chore_completed;
    logic one_second_tick;

    logic [1:0] state;
    logic [1:0] result;
    logic [15:0] timer;
    logic done_for_cycle;


    // Connects the testbench signals to your module
    ChoreTiming uut (
        .clk(clk),
        .reset(reset),
        .start(start),
        .chore_completed(chore_completed),
        .one_second_tick(one_second_tick),
        .state(state),
        .result(result),
        .timer(timer),
        .done_for_cycle(done_for_cycle)
    );


    // Creates a clock that changes every 5 ns
    always begin
        #5 clk = ~clk;
    end


    // Sends one one-second tick to the module
    task one_second;
        begin
            @(negedge clk);
            one_second_tick = 1;

            @(posedge clk);
            #1;
            one_second_tick = 0;
        end
    endtask


    // Presses start for one clock cycle
    task start_chore;
        begin
            @(negedge clk);
            start = 1;

            @(posedge clk);
            #1;
            start = 0;
        end
    endtask


    // Sets chore_completed high for one clock cycle
    task complete_chore;
        begin
            @(negedge clk);
            chore_completed = 1;

            @(posedge clk);
            #1;
            chore_completed = 0;
        end
    endtask


    initial begin
        // Initial input values
        clk = 0;
        reset = 1;
        start = 0;
        chore_completed = 0;
        one_second_tick = 0;

        // Reset the module
        repeat (2) @(negedge clk);
        reset = 0;


        // Test 1:
        // Complete chore during the first seven-second period
        start_chore();

        repeat (3) one_second();

        complete_chore();

        if (result == 1 && done_for_cycle == 1)
            $display("Test 1 PASSED: First-period completion");
        else
            $display("Test 1 FAILED: result = %d", result);

        // Wait for FSM to return to first-period state
        @(posedge clk);


        // Test 2:
        // Let the first period expire, then finish in second period
        start_chore();

        repeat (7) one_second();

        repeat (2) one_second();

        complete_chore();

        if (result == 2 && done_for_cycle == 1)
            $display("Test 2 PASSED: Second-period completion");
        else
            $display("Test 2 FAILED: result = %d", result);

        @(posedge clk);


        // Test 3:
        // Let both periods expire without finishing the chore
        start_chore();

        repeat (7) one_second();

        repeat (5) one_second();

        if (result == 3 && done_for_cycle == 1)
            $display("Test 3 PASSED: Chore timed out");
        else
            $display("Test 3 FAILED: result = %d", result);

        #10;
        $finish;
    end

endmodule