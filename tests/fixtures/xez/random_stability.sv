// IEEE 1800-2023 18.14.1: each static process and each object has its own random
// stream. The test runs this file with and without MORE and expects the same
// numbers from the testbench.
module extra;
  logic trigger = 0, seen, copy;
`ifdef MORE
  always @(posedge trigger) seen = 1;
  always_comb copy = trigger;
  initial #5 trigger = 1;
`endif
endmodule

module testbench;
  class item;
    rand bit [31:0] value;
  endclass

  item it;
  initial begin
    it = new;
    void'(it.randomize());
    $display("RANDOM %h %h %h", it.value, $urandom, $urandom_range(1000000));
  end
  initial #1 $display("RANDOM second %h", $urandom);
endmodule

module random_stability;
  extra before_it ();
  testbench tb ();
  extra after_it ();
endmodule
