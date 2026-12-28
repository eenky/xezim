// §8.7, §25.9: an object made after a method returned a virtual interface is
// stored where the assignment says, and the interface handle is not lost.
interface pins;
  logic x;
endinterface

class named;
  string name;
  function new(string name = ""); this.name = name; endfunction
endclass

class slot #(type T = int);
  T   value;
  int reads;
  function void note();  reads++; endfunction
  function T read(named reader = null); note(); return value; endfunction
endclass

class store #(type T = int);
  static slot#(T) s;
  static function T get();
    slot#(T) h = s;
    T v;
    v = h.read(null);
    return v;
  endfunction
endclass

virtual class proxy;
  pure virtual function named create(string name);
endclass

class maker #(type T = named) extends proxy;
  function named create(string name);
    T made;
    if (name == "") made = new();
    else            made = new(name);
    return made;
  endfunction
endclass

class factory;
  static function proxy find(proxy p); return p; endfunction
  function named create(proxy p, string name);
    p = find(p);
    return p.create(name);
  endfunction
endclass

class holder;
  virtual pins  vif;
  named         one;
  factory       f = new;
  proxy         p;

  function new();
    maker#(named) m = new;
    p = m;
  endfunction

  function void check(string when_made);
    one = f.create(p, "one");
    $display("%s %s", (one != null && one.name == "one") ? "PASS" : "FAIL", when_made);
  endfunction

  function void same_method();
    vif = store#(virtual pins)::get();
    check("same_method");
  endfunction

  function void only_get();
    vif = store#(virtual pins)::get();
  endfunction
endclass

module top;
  pins                 bus ();
  holder               h;
  slot#(virtual pins)  s;

  initial begin
    s = new;
    s.value = bus;
    store#(virtual pins)::s = s;
    h = new;
    h.check("before");
    h.same_method();
    h.only_get();
    h.check("other_method");
    h.vif.x = 1'b1;
    $display("%s interface_kept", bus.x === 1'b1 ? "PASS" : "FAIL");
  end
endmodule
