package mem_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int ADDR_W = 8;
  localparam int DATA_W = 32;
  localparam int DEPTH  = (1 << ADDR_W);

  class mem_txn extends uvm_sequence_item;
    rand bit              write;
    rand bit [ADDR_W-1:0] addr;
    rand bit [DATA_W-1:0] wdata;
    rand bit              err_inject;
    bit  [DATA_W-1:0]     rdata;
    bit                   rsp_err;

    constraint c_addr { addr inside {[0:DEPTH-1]}; }

    `uvm_object_utils_begin(mem_txn)
      `uvm_field_int(write,      UVM_DEFAULT)
      `uvm_field_int(addr,       UVM_DEFAULT)
      `uvm_field_int(wdata,      UVM_DEFAULT)
      `uvm_field_int(err_inject, UVM_DEFAULT)
      `uvm_field_int(rdata,      UVM_DEFAULT)
      `uvm_field_int(rsp_err,    UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "mem_txn");
      super.new(name);
    endfunction
  endclass

  class mem_sequencer extends uvm_sequencer #(mem_txn);
    `uvm_component_utils(mem_sequencer)
    function new(string name = "mem_sequencer", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  class mem_driver extends uvm_driver #(mem_txn);
    `uvm_component_utils(mem_driver)
    virtual mem_if #(ADDR_W, DATA_W) vif;

    function new(string name = "mem_driver", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual mem_if #(ADDR_W, DATA_W))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "mem_driver could not get virtual interface")
    endfunction

    task run_phase(uvm_phase phase);
      mem_txn tr;
      drive_idle();
      forever begin
        seq_item_port.get_next_item(tr);
        wait_for_reset_release();
        drive_request(tr);
        seq_item_port.item_done();
      end
    endtask

    task wait_for_reset_release();
      while (!vif.rst_n) @(posedge vif.clk);
    endtask

    task drive_idle();
      vif.req_valid        <= 1'b0;
      vif.req_write        <= 1'b0;
      vif.req_addr         <= '0;
      vif.req_wdata        <= '0;
      vif.req_error_inject <= 1'b0;
    endtask

    task drive_request(mem_txn tr);
      @(negedge vif.clk);
      vif.req_valid        <= 1'b1;
      vif.req_write        <= tr.write;
      vif.req_addr         <= tr.addr;
      vif.req_wdata        <= tr.wdata;
      vif.req_error_inject <= tr.err_inject;

      // Hold the request stable until the DUT accepts it.
      do @(posedge vif.clk); while (!vif.req_ready);

      @(negedge vif.clk);
      drive_idle();
    endtask
  endclass

  class mem_monitor extends uvm_component;
    `uvm_component_utils(mem_monitor)
    virtual mem_if #(ADDR_W, DATA_W) vif;
    uvm_analysis_port #(mem_txn) req_ap;
    uvm_analysis_port #(mem_txn) rsp_ap;

    function new(string name = "mem_monitor", uvm_component parent = null);
      super.new(name, parent);
      req_ap = new("req_ap", this);
      rsp_ap = new("rsp_ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual mem_if #(ADDR_W, DATA_W))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "mem_monitor could not get virtual interface")
    endfunction

    task run_phase(uvm_phase phase);
      mem_txn tr;
      forever begin
        @(posedge vif.clk);
        if (vif.rst_n && vif.req_valid && vif.req_ready) begin
          tr = mem_txn::type_id::create("req_tr");
          tr.write      = vif.req_write;
          tr.addr       = vif.req_addr;
          tr.wdata      = vif.req_wdata;
          tr.err_inject = vif.req_error_inject;
          req_ap.write(tr);
        end
        if (vif.rst_n && vif.rsp_valid) begin
          tr = mem_txn::type_id::create("rsp_tr");
          tr.rdata   = vif.rsp_rdata;
          tr.rsp_err = vif.rsp_err;
          rsp_ap.write(tr);
        end
      end
    endtask
  endclass

  `uvm_analysis_imp_decl(_req)
  `uvm_analysis_imp_decl(_rsp)

  class mem_scoreboard extends uvm_component;
    `uvm_component_utils(mem_scoreboard)
    virtual mem_if #(ADDR_W, DATA_W) vif;
    uvm_analysis_imp_req #(mem_txn, mem_scoreboard) req_imp;
    uvm_analysis_imp_rsp #(mem_txn, mem_scoreboard) rsp_imp;
    mem_txn expected_q[$];
    bit [DATA_W-1:0] ref_mem [0:DEPTH-1];
    int unsigned checked;
    int unsigned mismatches;

    function new(string name = "mem_scoreboard", uvm_component parent = null);
      super.new(name, parent);
      req_imp = new("req_imp", this);
      rsp_imp = new("rsp_imp", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual mem_if #(ADDR_W, DATA_W))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "mem_scoreboard could not get virtual interface")
      reset_model();
    endfunction

    function void reset_model();
      expected_q.delete();
      foreach (ref_mem[i]) ref_mem[i] = '0;
    endfunction

    function void write_req(mem_txn observed);
      mem_txn exp;
      exp = mem_txn::type_id::create("expected");
      exp.err_inject = observed.err_inject;
      exp.write      = observed.write;
      exp.addr       = observed.addr;

      if (observed.err_inject) begin
        exp.rsp_err = 1'b1;
        exp.rdata   = '0;
      end else begin
        exp.rsp_err = 1'b0;
        if (observed.write) begin
          ref_mem[observed.addr] = observed.wdata;
          exp.rdata = '0;
        end else begin
          exp.rdata = ref_mem[observed.addr];
        end
      end
      expected_q.push_back(exp);
    endfunction

    function void write_rsp(mem_txn observed);
      mem_txn exp;
      checked++;
      if (expected_q.size() == 0) begin
        mismatches++;
        `uvm_error("SB", "Response received without queued expected request")
        return;
      end
      exp = expected_q.pop_front();
      if ((observed.rsp_err !== exp.rsp_err) ||
          (!exp.rsp_err && (observed.rdata !== exp.rdata))) begin
        mismatches++;
        `uvm_error("SB", $sformatf("Mismatch: exp err=%0b rdata=0x%08h; got err=%0b rdata=0x%08h",
          exp.rsp_err, exp.rdata, observed.rsp_err, observed.rdata))
      end
    endfunction

    function void check_phase(uvm_phase phase);
      if (expected_q.size() != 0)
        `uvm_error("SB", $sformatf("%0d expected responses were never observed", expected_q.size()))
      `uvm_info("SB", $sformatf("Scoreboard checked=%0d mismatches=%0d", checked, mismatches), UVM_LOW)
    endfunction
  endclass

  class mem_coverage extends uvm_subscriber #(mem_txn);
    `uvm_component_utils(mem_coverage)

    covergroup req_cg with function sample(bit write, bit [1:0] region, bit err_inject);
      option.per_instance = 1;
      cp_operation: coverpoint write { bins read = {0}; bins write = {1}; }
      cp_region:    coverpoint region { bins low = {0}; bins mid_low = {1}; bins mid_high = {2}; bins high = {3}; }
      cp_error:     coverpoint err_inject { bins normal = {0}; bins injected = {1}; }
      op_x_error: cross cp_operation, cp_error;
    endgroup

    function new(string name = "mem_coverage", uvm_component parent = null);
      super.new(name, parent);
      req_cg = new();
    endfunction

    function void write(mem_txn t);
      req_cg.sample(t.write, t.addr[ADDR_W-1 -: 2], t.err_inject);
    endfunction
  endclass

  class mem_agent extends uvm_component;
    `uvm_component_utils(mem_agent)
    mem_sequencer seqr;
    mem_driver    drv;
    mem_monitor   mon;

    function new(string name = "mem_agent", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      seqr = mem_sequencer::type_id::create("seqr", this);
      drv  = mem_driver::type_id::create("drv", this);
      mon  = mem_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction
  endclass

  class mem_env extends uvm_env;
    `uvm_component_utils(mem_env)
    mem_agent      agent;
    mem_scoreboard sb;
    mem_coverage   cov;

    function new(string name = "mem_env", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agent = mem_agent::type_id::create("agent", this);
      sb    = mem_scoreboard::type_id::create("sb", this);
      cov   = mem_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.mon.req_ap.connect(sb.req_imp);
      agent.mon.rsp_ap.connect(sb.rsp_imp);
      agent.mon.req_ap.connect(cov.analysis_export);
    endfunction
  endclass

  class mem_base_seq extends uvm_sequence #(mem_txn);
    `uvm_object_utils(mem_base_seq)
    function new(string name = "mem_base_seq"); super.new(name); endfunction

    task send(bit write, bit [ADDR_W-1:0] addr, bit [DATA_W-1:0] wdata, bit err_inject = 0);
      mem_txn tr;
      tr = mem_txn::type_id::create("tr");
      start_item(tr);
      tr.write      = write;
      tr.addr       = addr;
      tr.wdata      = wdata;
      tr.err_inject = err_inject;
      finish_item(tr);
    endtask
  endclass

  class mem_smoke_seq extends mem_base_seq;
    `uvm_object_utils(mem_smoke_seq)
    function new(string name = "mem_smoke_seq"); super.new(name); endfunction
    task body();
      send(1, 8'h10, 32'hA5A5_0001);
      send(1, 8'h11, 32'h1234_5678);
      send(0, 8'h10, '0);
      send(0, 8'h11, '0);
      send(0, 8'h00, '0);
    endtask
  endclass

  class mem_random_seq extends uvm_sequence #(mem_txn);
    `uvm_object_utils(mem_random_seq)
    int unsigned n_trans = 200;
    function new(string name = "mem_random_seq"); super.new(name); endfunction
    task body();
      mem_txn tr;
      repeat (n_trans) begin
        tr = mem_txn::type_id::create("tr");
        start_item(tr);
        if (!tr.randomize() with { err_inject dist {0 := 9, 1 := 1}; })
          `uvm_fatal("RAND", "Transaction randomization failed")
        finish_item(tr);
      end
    endtask
  endclass

  class mem_error_seq extends mem_base_seq;
    `uvm_object_utils(mem_error_seq)
    function new(string name = "mem_error_seq"); super.new(name); endfunction
    task body();
      send(1, 8'h20, 32'hDEAD_BEEF); // establish known memory value
      send(0, 8'h20, '0, 1'b1);       // injected read error
      send(1, 8'h20, 32'hFACE_CAFE, 1'b1); // injected write must not modify memory
      send(0, 8'h20, '0);             // must still return DEAD_BEEF
    endtask
  endclass

  class mem_base_test extends uvm_test;
    `uvm_component_utils(mem_base_test)
    mem_env env;
    virtual mem_if #(ADDR_W, DATA_W) vif;

    function new(string name = "mem_base_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = mem_env::type_id::create("env", this);
      if (!uvm_config_db#(virtual mem_if #(ADDR_W, DATA_W))::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "test could not get virtual interface")
    endfunction

    task apply_reset();
      vif.rst_n <= 1'b0;
      repeat (3) @(posedge vif.clk);
      vif.rst_n <= 1'b1;
      repeat (2) @(posedge vif.clk);
      env.sb.reset_model();
    endtask
  endclass

  class mem_smoke_test extends mem_base_test;
    `uvm_component_utils(mem_smoke_test)
    function new(string name = "mem_smoke_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      mem_smoke_seq seq;
      phase.raise_objection(this);
      apply_reset();
      seq = mem_smoke_seq::type_id::create("seq");
      seq.start(env.agent.seqr);
      repeat (3) @(posedge vif.clk);
      phase.drop_objection(this);
    endtask
  endclass

  class mem_random_test extends mem_base_test;
    `uvm_component_utils(mem_random_test)
    function new(string name = "mem_random_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      mem_random_seq seq;
      phase.raise_objection(this);
      apply_reset();
      seq = mem_random_seq::type_id::create("seq");
      seq.n_trans = 300;
      seq.start(env.agent.seqr);
      repeat (3) @(posedge vif.clk);
      phase.drop_objection(this);
    endtask
  endclass

  class mem_error_test extends mem_base_test;
    `uvm_component_utils(mem_error_test)
    function new(string name = "mem_error_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      mem_error_seq seq;
      phase.raise_objection(this);
      apply_reset();
      seq = mem_error_seq::type_id::create("seq");
      seq.start(env.agent.seqr);
      repeat (3) @(posedge vif.clk);
      phase.drop_objection(this);
    endtask
  endclass

  class mem_reset_test extends mem_base_test;
    `uvm_component_utils(mem_reset_test)
    function new(string name = "mem_reset_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      mem_smoke_seq seq;
      phase.raise_objection(this);
      apply_reset();
      seq = mem_smoke_seq::type_id::create("before_reset");
      seq.start(env.agent.seqr);
      apply_reset();
      seq = mem_smoke_seq::type_id::create("after_reset");
      seq.start(env.agent.seqr);
      repeat (3) @(posedge vif.clk);
      phase.drop_objection(this);
    endtask
  endclass

endpackage
