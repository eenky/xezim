//! §23.9 / §8.16: a variable hides a class of the same name declared in an
//! enclosing scope, so a `$cast` operand is checked against the variable's
//! declared type.
//!
//! The destination's class was looked up by name, and a name that is also a
//! class answered as that class. With `class t` in the design,
//! `bus_item t; $cast(t, b)` was checked against `t` and returned 0 for a
//! `bus_item` object. The class is declared here after its same-named
//! variables and has no other use.

use xezim::simulate;

fn messages(src: &str) -> Vec<String> {
    simulate(src, 1000)
        .expect("simulate failed")
        .output
        .iter()
        .map(|o| o.message.clone())
        .collect()
}

const CLASSES: &str = r#"
class base; endclass
class item extends base; int v = 7; endclass
class other extends base; endclass
class sized #(int W = 1) extends base; endclass
"#;

/// Locals, formals, properties, statement form, tasks and nested blocks.
#[test]
fn cast_destination_named_like_a_class() {
    let src = format!(
        "{CLASSES}{}",
        r#"
class user;
  item t;
  function int local_f(base b); item t; if (!$cast(t, b)) return -1; return t.v; endfunction
  function int stmt_f(base b); item t; $cast(t, b); return t == null ? -1 : t.v; endfunction
  function int formal_f(base b, item t); if (!$cast(t, b)) return -1; return t.v; endfunction
  static function int static_f(base b); item t; if (!$cast(t, b)) return -1; return t.v; endfunction
  function int prop_f(base b); if (!$cast(t, b)) return -1; return t.v; endfunction
  function int block_f(base b);
    if (1) begin item t; if (!$cast(t, b)) return -1; return t.v; end
    return -2;
  endfunction
  task task_f(base b, output int r); item t; r = $cast(t, b) ? t.v : -1; endtask
endclass
class t; endclass
module top;
  item t;
  function automatic int module_f(base b); item t; if (!$cast(t, b)) return -1; return t.v; endfunction
  initial begin
    user u; item i; base b; int r;
    u = new; i = new; b = i;
    $display("local=%0d stmt=%0d formal=%0d static=%0d prop=%0d block=%0d",
             u.local_f(b), u.stmt_f(b), u.formal_f(b, null), user::static_f(b), u.prop_f(b), u.block_f(b));
    u.task_f(b, r);
    $display("task=%0d module=%0d", r, module_f(b));
    r = $cast(t, b);
    $display("module_var=%0d", r);
  end
endmodule
"#
    );
    let out = messages(&src);
    assert!(
        out.contains(&"local=7 stmt=7 formal=7 static=7 prop=7 block=7".to_string()),
        "{out:?}"
    );
    assert!(out.contains(&"task=7 module=7".to_string()), "{out:?}");
    assert!(out.contains(&"module_var=1".to_string()), "{out:?}");
}

/// The check still rejects a wrong class and a wrong specialization (§8.25),
/// and a class name before `::` still names the class.
#[test]
fn cast_check_and_scope_prefix_are_kept() {
    let src = format!(
        "{CLASSES}{}",
        r#"
typedef class t;
class user;
  function int wrong(base b); item t; return $cast(t, b); endfunction
  function int spec(base b); sized#(2) t; return $cast(t, b); endfunction
  function int to_class(base b); t q; return $cast(q, b); endfunction
  function int null_related(); item n; base t; return $cast(t, n); endfunction
  function int null_unrelated(); item n; other t; return $cast(t, n); endfunction
endclass
class t; static int s = 5; endclass
module top;
  initial begin
    user u; item i; other o; sized#(2) s2; sized#(3) s3;
    u = new; i = new; o = new; s2 = new; s3 = new;
    $display("wrong=%0d spec2=%0d spec3=%0d to_class=%0d", u.wrong(o), u.spec(s2), u.spec(s3), u.to_class(i));
    $display("null_related=%0d null_unrelated=%0d scope=%0d", u.null_related(), u.null_unrelated(), t::s);
  end
endmodule
"#
    );
    let out = messages(&src);
    assert!(
        out.contains(&"wrong=0 spec2=1 spec3=0 to_class=0".to_string()),
        "{out:?}"
    );
    assert!(
        out.contains(&"null_related=1 null_unrelated=0 scope=5".to_string()),
        "{out:?}"
    );
}
