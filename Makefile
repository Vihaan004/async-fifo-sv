
WORK_DIR := work
VCS_FLAGS := -full64 -sverilog -debug_access+all -Mdir=$(WORK_DIR)/csrc -o $(WORK_DIR)/simv
SOURCES := ./rtl/async_fifo.sv ./rtl/fifomem.sv ./rtl/rptr_handler.sv ./rtl/wptr_handler.sv ./rtl/synchronizers.sv ./verif/async_fifo_tb.sv

all: sim

$(WORK_DIR):
	mkdir -p $(WORK_DIR)

# This compiles with VCS and runs simulation
compile_and_sim: $(WORK_DIR)
	${VCS_HOME}/bin/vcs -R $(VCS_FLAGS) $(SOURCES) |& tee $(WORK_DIR)/compile_and_sim.log

# This compiles with VCS
compile: $(WORK_DIR)
	${VCS_HOME}/bin/vcs $(VCS_FLAGS) $(SOURCES) |& tee $(WORK_DIR)/compile.log

# This compiles with VCS and also generates the database for Verdi
compile_verdi: $(WORK_DIR)
	${VCS_HOME}/bin/vcs $(VCS_FLAGS) -kdb -lca $(SOURCES) |& tee $(WORK_DIR)/compile_verdi.log

# This compiles UVM as well, but we are not using it for now
compile_uvm: $(WORK_DIR)
	${VCS_HOME}/bin/vcs $(VCS_FLAGS) -ntb_opts uvm $(SOURCES) |& tee $(WORK_DIR)/compile_uvm.log

# This runs simulation
sim:
	$(WORK_DIR)/simv

# This launches Verdi
waves_verdi:
	$(VERDI_HOME)/bin/verdi -dbdir $(WORK_DIR)/simv.daidir -ssf $(WORK_DIR)/novas.fsdb -nologo

clean:
	\rm -rf $(WORK_DIR) ucli.key vcdplus.vpd novas.conf novas.rc verdi_config_file verdiLog
	\rm -rf *.log *.h  csrc DVEFiles simv.daidir simv ucli.key vcdplus.vpd *.syn *.pvl *.mr *.svf command.log *.txt novas.conf  novas.rc  verdi_config_file  verdiLog novas.fsdb novas.log novas_dump.log
