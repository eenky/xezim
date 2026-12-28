// A register model whose adapter casts into variables that share their names
// with other classes, and a driver built after a virtual interface came out of
// uvm_config_db. Both stopped the register layer of real testbenches.
`include "uvm_macros.svh"

interface pins;
  logic clk = 0;
endinterface

package model_pkg;
  import uvm_pkg::*;

  class bus_item extends uvm_sequence_item;
    `uvm_object_utils(bus_item)
    bit        write;
    bit [31:0] addr, data;
    function new(string name = "bus_item"); super.new(name); endfunction
  endclass

  class bus_driver extends uvm_driver #(bus_item);
    `uvm_component_utils(bus_driver)
    bit [31:0] mem[bit [31:0]];
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      forever begin
        seq_item_port.get_next_item(req);
        #10;
        if (req.write) mem[req.addr] = req.data;
        else           req.data = mem.exists(req.addr) ? mem[req.addr] : 0;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class t; endclass  // shares its name with the adapter's variable

  class adapter extends uvm_reg_adapter;
    `uvm_object_utils(adapter)
    function new(string name = "adapter"); super.new(name); endfunction
    function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
      bus_item item = bus_item::type_id::create("item");
      item.write = rw.kind == UVM_WRITE;
      item.addr  = rw.addr;
      item.data  = rw.data;
      return item;
    endfunction
    function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
      model_pkg::bus_item t;
      if (!$cast(t, bus_item)) begin $display("FAIL cast"); return; end
      rw.kind   = t.write ? UVM_WRITE : UVM_READ;
      rw.addr   = t.addr;
      rw.data   = t.data;
      rw.status = UVM_IS_OK;
    endfunction
  endclass

  class control_reg extends uvm_reg;
    `uvm_object_utils(control_reg)
    rand uvm_reg_field enable, mode;
    function new(string name = "control_reg"); super.new(name, 32, UVM_NO_COVERAGE); endfunction
    function void build();
      enable = uvm_reg_field::type_id::create("enable");
      mode   = uvm_reg_field::type_id::create("mode");
      enable.configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 1);
      mode.configure(this, 8, 8, "RW", 0, 8'h00, 1, 1, 1);
    endfunction
  endclass

  class regs extends uvm_reg_block;
    `uvm_object_utils(regs)
    rand control_reg control;
    function new(string name = "regs"); super.new(name, UVM_NO_COVERAGE); endfunction
    function void build();
      control = control_reg::type_id::create("control");
      control.configure(this);
      control.build();
      default_map = create_map("default_map", 0, 4, UVM_LITTLE_ENDIAN);
      default_map.add_reg(control, 'h10, "RW");
      lock_model();
    endfunction
  endclass

  class model_test extends uvm_test;
    `uvm_component_utils(model_test)
    virtual pins               vif;
    bus_driver                 driver;
    uvm_sequencer #(bus_item)  sequencer;
    adapter                    to_bus;
    regs                       model;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void verdict(string name, bit ok);
      $display("%s %s", ok ? "PASS" : "FAIL", name);
    endfunction

    function void build_phase(uvm_phase phase);
      verdict("virtual_interface", uvm_config_db#(virtual pins)::get(this, "", "vif", vif));
      driver    = bus_driver::type_id::create("driver", this);
      sequencer = new("sequencer", this);
      to_bus    = adapter::type_id::create("to_bus");
      model     = regs::type_id::create("model");
      verdict("driver_made", driver != null);
      model.build();
    endfunction

    function void connect_phase(uvm_phase phase);
      driver.seq_item_port.connect(sequencer.seq_item_export);
      model.default_map.set_sequencer(sequencer, to_bus);
      model.default_map.set_auto_predict(1);
    endfunction

    task run_phase(uvm_phase phase);
      uvm_status_e   status;
      uvm_reg_data_t value;
      phase.raise_objection(this);
      model.control.write(status, 32'h0000_5a01);
      verdict("write", status == UVM_IS_OK && driver.mem['h10] == 32'h5a01);
      model.control.read(status, value);
      verdict("read", status == UVM_IS_OK && value == 32'h5a01);
      verdict("mirror", model.control.mode.get_mirrored_value() == 8'h5a);
      model.control.mode.set(8'h33);
      model.update(status);
      verdict("update", driver.mem['h10] == 32'h3301);
      driver.mem['h10] = 32'h3300;
      model.control.read(status, value);
      verdict("sees_bus_value", model.control.enable.get_mirrored_value() == 0);
      phase.drop_objection(this);
    endtask
  endclass
endpackage

module top;
  import uvm_pkg::*;
  import model_pkg::*;
  pins bus ();
  initial begin
    uvm_config_db#(virtual pins)::set(null, "*", "vif", bus);
    run_test("model_test");
  end
endmodule
