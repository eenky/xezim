// §10.7, §11.4.12, §23.9: `{a, b} = value` gives every property its own bits,
// also when functions of other classes share the names of the properties.
class stack;
  function int    depth();  return 3;    endfunction
  function int    first();  return 1;    endfunction
  function string label();  return "";   endfunction
  function bit    size();   return 1'b1; endfunction
endclass

class sample;
  bit              first, last;
  bit        [2:0] depth;
  bit        [3:0] size;
  static bit [1:0] label;
  static bit [3:0] first_shared;
  int              bad;

  function void set_all(bit [8:0] v);
    {first, last, depth, size} = v;
    if (first !== v[8] || last !== v[7] || depth !== v[6:4] || size !== v[3:0]) bad++;
  endfunction

  function void with_static(bit [4:0] v);
    {depth, label} = v;
    if (depth !== v[4:2] || label !== v[1:0]) bad++;
  endfunction

  static function bit only_static(bit [5:0] v);
    {label, first_shared} = v;
    return label === v[5:4] && first_shared === v[3:0];
  endfunction

  function void local_hides_property(bit [8:0] v);
    bit [7:0] depth;
    {first, depth} = v;
    if (first !== v[8] || depth !== v[7:0]) bad++;
  endfunction
endclass

module top;
  sample s;
  stack  k;
  int    bad_static;

  initial begin
    s = new;
    k = new;
    if (k.depth() + k.first() + k.size() != 5 || k.label() != "") $display("FAIL functions");
    for (int i = 0; i < 100; i++) begin
      s.set_all(9'(i * 37));
      s.with_static(5'(i));
      s.local_hides_property(9'(i * 91));
      if (!sample::only_static(6'(i * 11))) bad_static++;
    end
    $display("%s properties bad=%0d", s.bad == 0 ? "PASS" : "FAIL", s.bad);
    $display("%s static_method bad=%0d", bad_static == 0 ? "PASS" : "FAIL", bad_static);
  end
endmodule
