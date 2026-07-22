
WORK_DIR := work
VCS_FLAGS := -full64 -sverilog -debug_access+all -Mdir=$(WORK_DIR)/csrc -o $(WORK_DIR)/simv
SOURCES := ./rtl/async_fifo.sv ./rtl/fifomem.sv ./rtl/rptr_handler.sv ./rtl/wptr_handler.sv ./rtl/synchronizers.sv ./verif/async_fifo_tb.sv

# Bug-injectable DUT variant (verif-only, used by dpi_* and class_* targets)
BUG_SOURCES := ./rtl/rptr_handler.sv ./rtl/wptr_handler.sv ./rtl/synchronizers.sv ./verif/common/fifomem_bug.sv ./verif/common/async_fifo_bug.sv

# DPI-based verification
DPI_SOURCES := $(BUG_SOURCES) ./verif/dpi/fifo_dpi_tb.sv
DPI_C := ./verif/dpi/fifo_model.c
DPI_FLAGS := -full64 -sverilog -debug_access+all -Mdir=$(WORK_DIR)/csrc_dpi -o $(WORK_DIR)/simv_dpi

# SV-style class-based verification
CLASS_SOURCES := $(BUG_SOURCES) ./verif/classes/fifo_if.sv ./verif/classes/fifo_txn_pkg.sv ./verif/classes/fifo_class_tb.sv
CLASS_FLAGS := -full64 -sverilog -debug_access+all -Mdir=$(WORK_DIR)/csrc_class -o $(WORK_DIR)/simv_class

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

# DPI-based verification - clean run (no bug)
dpi_clean: $(WORK_DIR)
	${VCS_HOME}/bin/vcs -R $(DPI_FLAGS) $(DPI_SOURCES) $(DPI_C) |& tee $(WORK_DIR)/dpi_clean.log

# DPI-based verification - bug injection run
dpi_bug: $(WORK_DIR)
	${VCS_HOME}/bin/vcs -R $(DPI_FLAGS) $(DPI_SOURCES) $(DPI_C) +inject_bug +drop_every=3 |& tee $(WORK_DIR)/dpi_bug.log

# class-based verification - clean run (no bug)
class_clean: $(WORK_DIR)
	${VCS_HOME}/bin/vcs -R $(CLASS_FLAGS) $(CLASS_SOURCES) |& tee $(WORK_DIR)/class_clean.log

# class-based verification - bug injection run
class_bug: $(WORK_DIR)
	${VCS_HOME}/bin/vcs -R $(CLASS_FLAGS) $(CLASS_SOURCES) +inject_bug +drop_every=3 |& tee $(WORK_DIR)/class_bug.log

# launches Verdi
waves_verdi:
	$(VERDI_HOME)/bin/verdi -dbdir $(WORK_DIR)/simv.daidir -ssf $(WORK_DIR)/novas.fsdb -nologo

clean:
	\rm -rf $(WORK_DIR) ucli.key vcdplus.vpd novas.conf novas.rc verdi_config_file verdiLog
	\rm -rf *.log *.h  csrc DVEFiles simv.daidir simv ucli.key vcdplus.vpd *.syn *.pvl *.mr *.svf command.log *.txt novas.conf  novas.rc  verdi_config_file  verdiLog novas.fsdb novas.log novas_dump.log
