// IEEE 1800-2023 18.3: a constraint may read an ordinary (not rand) array at a
// random index. Each form below has solutions for every index, so randomize()
// must succeed every time, obey the constraint and reach every index.
module constraint_state_element;
  class limits;
    int fixed[3] = '{300, 400, 500};
    int queue[$] = '{300, 400, 500};
  endclass

  class item;
    rand int word;
    rand int offset;
    int gap = 100;
    int store[3] = '{300, 400, 500};
    int dynamic_store[] = '{300, 400, 500};
    int by_key[int];
    int table_2d[2][3];
    byte signed_store[3] = '{-20, -10, 5};
    limits far = new;

    constraint ranges {
      word inside {[0:2]};
      offset >= 0;
    }

    function new;
      foreach (store[i]) by_key[i] = store[i];
      foreach (table_2d[i, j]) table_2d[i][j] = 300 + 100 * j;
    endfunction

    // Inside the class, RULE means the same as a constraint and as a check.
    `define CHECK(NAME, RULE) \
      begin \
        automatic int bad = 0; \
        automatic bit [2:0] seen = 0; \
        repeat (60) \
          if (!this.randomize() with {RULE;} || !(RULE) || offset < 0) bad++; \
          else seen[word] = 1; \
        if (bad == 0 && seen == '1) $display("PASS %s", NAME); \
        else $display("FAIL %s: %0d of 60 bad, words seen %b", NAME, bad, seen); \
      end

    function void run();
      `CHECK("fixed array", gap + offset < store[word])
      `CHECK("negated", !(gap + offset >= store[word]))
      `CHECK("dynamic array", gap + offset < dynamic_store[word])
      `CHECK("associative array", gap + offset < by_key[word])
      `CHECK("array of another object", gap + offset < far.fixed[word])
      `CHECK("queue of another object", gap + offset < far.queue[word])
      `CHECK("two dimensions", gap + offset < table_2d[1][word])
      `CHECK("two random dimensions", gap + offset < table_2d[word % 2][word])
      `CHECK("computed index", gap + offset < store[2 - word])
      `CHECK("equality", store[2 - word] - offset == gap)
      `CHECK("range", offset + store[word] inside {[600:631], 700})
      `CHECK("two conditions", (gap + offset < store[word]) && (offset > 20))
    endfunction
  endclass

  item it;
  int  store[3] = '{300, 400, 500};

  initial begin
    automatic int bad = 0, word, offset;
    it = new;
    it.run();

    repeat (60)
      if (!std::randomize(word, offset) with {
            word inside {[0:2]};
            offset >= 0;
            100 + offset < store[word];
          } || 100 + offset >= store[word]) bad++;
    if (bad == 0) $display("PASS std::randomize");
    else $display("FAIL std::randomize: %0d of 60 bad", bad);
  end
endmodule
