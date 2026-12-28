// §3.14.3: a delay rounds to the precision of the scope that declares it.
// `quiet` has no timescale, so its own delays round to 1 ns; `fine` rounds to
// 1 ps wherever its code runs.
package fine;
  timeunit 1ns;
  timeprecision 1ps;

  class waiter;
    int count;
    logic [3:0] unknown = 4'b01x0;
    real half = 0.5;

    task literal();        #1.234ns; endtask
    task plain_number();   #1.234;   endtask
    task variable();       #(half);  endtask
    task unknown_bits();   #(unknown); endtask
    task inside_assign();  count = #0.25ns count + 1; endtask
    task nonblocking();    count <= #0.75ns 9; #0.74; endtask
  endclass

  task package_task(); #2.002ns; endtask
endpackage

module quiet;
  import fine::*;
  waiter   w;
  realtime start;

  task automatic check(string name, real got, real want);
    $display("%s %s took %.3f, want %.3f",
             (got > want - 0.0001 && got < want + 0.0001) ? "PASS" : "FAIL", name, got, want);
  endtask

  initial begin
    w = new;
    start = $realtime; w.literal();       check("literal", $realtime - start, 1.234);
    start = $realtime; w.plain_number();  check("plain_number", $realtime - start, 1.234);
    start = $realtime; w.variable();      check("variable", $realtime - start, 0.5);
    start = $realtime; w.unknown_bits();  check("unknown_bits", $realtime - start, 0.0);
    start = $realtime; w.inside_assign(); check("inside_assign", $realtime - start, 0.25);
    start = $realtime; w.nonblocking();   check("nonblocking", $realtime - start, 0.74);
    $display("%s nonblocking_not_yet %0d", w.count == 1 ? "PASS" : "FAIL", w.count);
    start = $realtime; package_task();    check("package_task", $realtime - start, 2.002);
    start = $realtime; #1.4ns;            check("module_rounds_to_1ns", $realtime - start, 1.0);
    fork
      begin realtime s = $realtime; w.literal();  check("forked_a", $realtime - s, 1.234); end
      begin realtime s = $realtime; package_task(); check("forked_b", $realtime - s, 2.002); end
    join
    $finish;
  end
endmodule
