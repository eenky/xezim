// A for loop without a condition is endless, and its body may wait (§12.7.1).
// Each check counts how often a body ran while ten edges came, 10 ns apart.
interface pins; logic level = 0; endinterface

class worker;
  virtual pins bus;
  int inline_n, task_n, branch_n, left_at, steps;

  task edge_to(bit value);
    if (value) @(posedge bus.level);
    else @(negedge bus.level);
  endtask

  task count_inline();
    for (int unsigned i = 0; ; i++) begin @(posedge bus.level); inline_n++; end
  endtask

  task count_task();
    for (int unsigned i = 0; ; i++) begin edge_to(1); task_n++; edge_to(0); end
  endtask

  // continue still runs the step; break leaves the loop.
  task leave();
    for (int i = 0; ; i++) begin
      @(posedge bus.level);
      steps = i;
      if (i < 3) continue;
      left_at = $time;
      break;
    end
    branch_n++;
  endtask
endclass

module top;
  pins   bus();
  worker w;
  int    module_n, nested_n, wait_n, no_init_n, k;

  function void check(string name, int got, int want);
    if (got == want) $display("PASS %s", name);
    else $display("FAIL %s: %0d, expected %0d", name, got, want);
  endfunction

  initial for (int i = 0; ; i++) begin @(bus.level); module_n = i + 1; end
  initial for (; ; ) begin #20; no_init_n++; end
  initial for (int i = 0; ; i++) for (int j = 0; j < 2; j++) begin @(posedge bus.level); nested_n = 10 * i + j; end
  always for (k = 0; ; k = k + 1) begin wait (bus.level); wait_n++; wait (!bus.level); end

  initial begin
    w = new;
    w.bus = bus;
    fork
      w.count_inline();
      w.count_task();
      w.leave();
    join_none
    repeat (10) #10 bus.level = !bus.level;
    #5;
    check("inline", w.inline_n, 5);
    check("task", w.task_n, 5);
    check("continue and step", w.steps, 3);
    check("break", w.left_at, 70);
    check("after break", w.branch_n, 1);
    check("module", module_n, 10);
    check("no init and no step", no_init_n, 5);
    check("nested", nested_n, 20);
    check("wait", wait_n, 5);
    $finish;
  end
endmodule
