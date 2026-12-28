// §8.9, §8.25: `C#(T)::handle = new` from outside the class makes an object of
// the class that this specialization declares.
class slot #(type T = int);
  T   value;
  int id;
  function new(); id = 7; endfunction
  function T read(); return value; endfunction
endclass

class store #(type T = int);
  static slot#(T) s;
  static function void make(); s = new; endfunction
endclass

class plain;
  static slot#(int) s;
endclass

module top;
  function automatic void check(string name, bit ok);
    $display("%s %s", ok ? "PASS" : "FAIL", name);
  endfunction

  initial begin
    plain::s = new;
    check("plain_class", plain::s != null && plain::s.id == 7);
    store#(int)::make();
    check("from_inside", store#(int)::s != null && store#(int)::s.id == 7);
    store#(byte)::s = new;
    check("from_outside", store#(byte)::s != null && store#(byte)::s.id == 7);
    store#(byte)::s.value = 8'h84;
    check("declared_type", store#(byte)::s.read() == -124);
    check("separate_objects", store#(int)::s.value == 0);
  end
endmodule
