// §8.7, §7.8, §7.10: `element = new(handle)` keeps the handle it is given, in
// every kind of array, and a map of string queues keeps its strings.
class part;
  string name;
  function new(string name); this.name = name; endfunction
endclass

class client;
  local part p;
  function new(part p); this.p = p; endfunction
  function string who(); return p == null ? "null" : p.name; endfunction
endclass

class owner;
  part   a, b;
  client fixed[2];
  client dynamic[];
  client queued[$];
  client mapped[string];
  string words[string][$];

  function new(); a = new("a"); b = new("b"); endfunction

  function void check(string name, bit ok);
    $display("%s %s", ok ? "PASS" : "FAIL", name);
  endfunction

  function void run();
    client c[3];
    int    i = 1;
    c[0] = new(a);
    c[i + 1] = new(b);
    check("local", c[0].who() == "a" && c[2].who() == "b");
    fixed[1] = new(b);
    check("fixed", fixed[1].who() == "b");
    dynamic = new[1];
    dynamic[0] = new(a);
    check("dynamic", dynamic[0].who() == "a");
    queued.push_back(null);
    queued[0] = new(b);
    check("queue", queued[0].who() == "b");
    mapped["k"] = new(a);
    check("map", mapped["k"].who() == "a");
    words["x"].push_back("first");
    words["x"].push_back("last");
    check("string_queue", words["x"][0] == "first" && words["x"][$] == "last");
  endfunction
endclass

module top;
  owner o;
  initial begin o = new; o.run(); end
endmodule
