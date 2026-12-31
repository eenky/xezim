// IEEE 1800-2023 18.6.1: randomize() returns 0 only if it finds no solution. Every
// count below is fixed, so an early guess of 4 or 5 leaves no solution, but no
// single constraint shows that. The search gave up in 2 of 100 calls.
module constraint_counts;
  class counts;
    rand int data[10];
    constraint choose {
      foreach (data[i]) data[i] inside {[0:5]};
      data.sum() with (int'(item == 0)) == 4;
      data.sum() with (int'(item == 1)) == 3;
      data.sum() with (int'(item == 2)) == 2;
      data.sum() with (int'(item == 3)) == 1;
    }
  endclass

  counts it;
  int    failed;

  initial begin
    repeat (1000) begin
      it = new;
      if (!it.randomize() || it.data.sum() != 10) failed++;
    end
    if (failed == 0) $display("PASS counts");
    else $display("FAIL counts: %0d of 1000 calls", failed);
  end
endmodule
