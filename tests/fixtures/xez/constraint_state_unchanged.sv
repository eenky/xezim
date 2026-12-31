// IEEE 1800-2023 18.3, 18.8, 18.11: randomize() changes active random variables
// only. An ordinary array, one switched off with rand_mode(0) and one left out
// of the argument list are state: read by the constraints, never written.
module constraint_state_unchanged;
  class inner;
    int plain[3] = '{1, 2, 3};
  endclass

  class item;
    rand int word;
    rand int offset;
    int gap = 100;
    int store[3] = '{300, 400, 500};
    int dynamic_store[] = '{300, 301, 302};
    int queue[$] = '{300, 301, 302};
    int by_key[int] = '{0: 300, 1: 301, 2: 302};
    inner far = new;

    constraint ranges {
      word inside {[0:2]};
      offset inside {[0:5000]};
    }

    function string state();
      return $sformatf("%0d %p %p %p %p %p", gap, store, dynamic_store, queue, by_key, far.plain);
    endfunction
  endclass

  class pair;
    rand int offset;
    rand int data[3];
    constraint link {
      offset inside {[0:50]};
      data[1] == offset + 3;
    }
  endclass

  item it;
  pair p;
  int  bad;

  // WANT is 1 if the rule has solutions and 0 if randomize() must fail.
  `define CHECK(NAME, WANT, RULE) \
    begin \
      automatic string before_call; \
      it = new; \
      bad = 0; \
      before_call = it.state(); \
      repeat (20) if (it.randomize() with {RULE;} != WANT || it.state() != before_call) bad++; \
      report(NAME, bad); \
    end

  function void report(string name, int failures);
    if (failures == 0) $display("PASS %s", name);
    else $display("FAIL %s: %0d bad", name, failures);
  endfunction

  initial begin
    `CHECK("fixed array", 1, gap + offset == store[word])
    `CHECK("array on the left", 1, store[word] == offset)
    `CHECK("constant index", 1, store[1] == offset + 7)
    `CHECK("dynamic array", 1, gap + offset == dynamic_store[word])
    `CHECK("queue", 1, queue[word] == gap + offset)
    `CHECK("associative array", 1, by_key[word] == gap + offset)
    `CHECK("array of another object", 1, far.plain[word] == offset - 7)
    `CHECK("no solution", 0, store[word] == offset + 6000)

    p = new;
    p.data = '{0, 13, 0};
    p.data.rand_mode(0);
    bad = 0;
    repeat (10) if (!p.randomize() || p.offset != 10 || p.data != '{0, 13, 0}) bad++;
    report("rand_mode(0)", bad);

    p = new;
    p.data = '{0, 13, 0};
    bad = 0;
    repeat (10) if (!p.randomize(offset) || p.offset != 10 || p.data != '{0, 13, 0}) bad++;
    report("argument list", bad);

    p = new;
    bad = 0;
    repeat (10) if (!p.randomize() || p.data[1] != p.offset + 3) bad++;
    report("active random array", bad);
  end
endmodule
