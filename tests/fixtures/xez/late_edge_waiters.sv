// A process parked on @(...) must see every edge in the time step that makes it,
// also one that a fork child, a #0 continuation or a resumed wait makes late in
// the step (§9.4.2, §4.4.2). An `always` that delays is such a process.
// CASE selects one case per run: any other activity in the step can cause the
// edge pass that is missing. Each wakeup is checked against the time of its
// edge, because a missed edge may still be found one step late.
interface pins; logic level = 0; endinterface

module top;
  logic go = 0, y = 0;
  time  t_go;
  int   n;

  function automatic void woke();
    if ($time == t_go) n++;
  endfunction

  // An edge block that calls this forks a child, which runs after its edge pass.
  task automatic later();
    fork y = go; join_none
  endtask

`ifdef NET_POSEDGE
  wire net = y & 1'b1;
  always @(go) later();
  always @(posedge net) begin woke(); #1; end
`elsif NET_NEGEDGE
  wire net = ~y;
  always @(go) later();
  always @(negedge net) begin woke(); #1; end
`elsif NET_CHANGE
  wire net = y;
  always @(go) later();
  always @(net) begin if (net) woke(); #1; end
`elsif VARIABLE
  always @(go) later();
  always @(posedge y) begin woke(); #1; end
`elsif SHORT_PULSE
  wire net = y;
  task automatic pulse(); fork begin y = 1; #2 y = 0; end join_none endtask
  always @(posedge go) pulse();
  always @(posedge net) begin woke(); #1; end
`elsif ZERO_DELAY
  wire net = y;
  task automatic zero(); fork #0 y = go; join_none endtask
  always @(go) zero();
  always @(posedge net) begin woke(); #1; end
`elsif WAIT_RESUMED
  logic flag = 0;
  wire  net = y;
  always @(go) flag = go;
  initial forever begin wait (flag); y = 1; wait (!flag); y = 0; end
  always @(posedge net) begin woke(); #1; end
`elsif BIT_SELECT
  logic [3:0] vec = 0;
  task automatic bit2(); fork vec[2] = go; join_none endtask
  always @(go) bit2();
  always @(posedge vec[2]) begin woke(); #1; end
`elsif WIDE
  logic [99:0] wide = 0;
  task automatic top_bit(); fork wide[99] = go; join_none endtask
  always @(go) top_bit();
  always @(wide) begin if (wide[99]) woke(); #1; end
`elsif IFF
  always @(go) later();
  always @(posedge y iff go) begin woke(); #1; end
`elsif EXPRESSION
  logic [1:0] sum = 0;
  task automatic add(); fork sum = {1'b0, go}; join_none endtask
  always @(go) add();
  initial forever begin @(sum + 2'd1); if (sum == 1) woke(); end
`elsif IN_TASK
  task automatic next_edge(); @(posedge y); woke(); endtask
  always @(go) later();
  initial forever next_edge();
`elsif CHAIN
  // The woken process makes the edge that the next one waits for.
  logic second = 0;
  wire  net = second;
  always @(go) later();
  initial forever begin @(y); second = y; end
  always @(posedge net) begin woke(); #1; end
`elsif REGISTER
  logic r = 0;
  wire  net = y;
  task automatic from_r(); fork y = r; join_none endtask
  always @(go) r <= go;
  always @(r) from_r();
  always @(posedge net) begin woke(); #1; end
`elsif ZERO_DELAY_NET
  wire #0 net = y;
  always @(go) later();
  always @(posedge net) begin woke(); #1; end
`elsif WAIT_CHAIN
  // The child makes a wait true, and the resumed process makes the edge.
  logic z = 0;
  always @(go) later();
  initial forever begin wait (y); z = 1; wait (!y); z = 0; end
  always @(posedge z) begin woke(); #1; end
`elsif WAIT_CHAIN_NET
  logic z = 0;
  wire  net = z;
  always @(go) later();
  initial forever begin wait (y); z = 1; wait (!y); z = 0; end
  always @(posedge net) begin woke(); #1; end
`elsif ZERO_DELAY_PULSE
  // Up in one #0 round and down in the next.
  task automatic glitch(); fork begin #0 y = 1; #0 y = 0; end join_none endtask
  always @(posedge go) glitch();
  always @(posedge y) begin woke(); #1; end
`elsif CHILD_NBA
  task automatic nba(); fork y <= go; join_none endtask
  always @(go) nba();
  always @(posedge y) begin woke(); #1; end
`elsif COMB
  logic net;
  always_comb net = y;
  always @(go) later();
  always @(posedge net) begin woke(); #1; end
`elsif NAMED_EVENT
  event ev;
  task automatic fire(); fork -> ev; join_none endtask
  always @(posedge go) fire();
  always @(ev) begin woke(); #1; end
`elsif VIRTUAL_INTERFACE
  pins p();
  class watcher;
    virtual pins v;
    task run(); forever begin @(posedge v.level); top.woke(); end endtask
  endclass
  task automatic drive(); fork p.level = go; join_none endtask
  always @(go) drive();
  initial begin automatic watcher w = new; w.v = p; w.run(); end
`elsif BEFORE_NBA
  // The waiter reads q before this step's nonblocking updates commit.
  logic q = 0;
  always @(go) begin q <= go; later(); end
  always begin @(posedge y); if (q === 1'b0) woke(); #1; end
`elsif WAIT_BEFORE_NBA
  logic z = 0, q = 0;
  always @(go) begin q <= go; later(); end
  initial forever begin wait (y); z = 1; wait (!y); z = 0; end
  always begin @(posedge z); if (q === 1'b0) woke(); #1; end
`elsif EDGE_BLOCK
  // No parked process: this always worked.
  wire net = y;
  always @(go) later();
  always @(posedge net) woke();
`elsif EDGE_BLOCK_WAIT
  logic z = 0;
  always @(go) later();
  initial forever begin wait (y); z = 1; wait (!y); z = 0; end
  always @(posedge z) woke();
`elsif EDGE_BLOCK_PULSE
  task automatic glitch(); fork begin #0 y = 1; #0 y = 0; end join_none endtask
  always @(posedge go) glitch();
  always @(posedge y) woke();
`endif

  initial begin
    #10;
    repeat (5) begin
      #10 t_go = $time; go = 1;
      #10 go = 0;
    end
    #10;
    if (n == 5) $display("PASS 5 edges");
    else $display("FAIL %0d of 5 edges", n);
    $finish;
  end
endmodule
