`timescale 1ps/1ps

/** 
Transaction, monitor, and scoreboard classes for the class-based
FIFO testbench. Two monitors (one per clock domain) post transactions to a shared mailbox; the scoreboard pulls from it and checks against a
SystemVerilog queue reference model, independent of the DPI-C checker in verif/dpi/. 
**/

package fifo_txn_pkg;

    typedef enum { WRITE, READ } fifo_txn_kind_e;

    class fifo_transaction;
        fifo_txn_kind_e kind;
        logic [7:0] data;
        time timestamp;

        function string to_string();
            return $sformatf("%s data=0x%0h @%0t", kind.name(), data, timestamp);
        endfunction
    endclass

    class fifo_write_monitor;
        virtual fifo_write_if vif;
        mailbox #(fifo_transaction) txn_mbx;

        function new(virtual fifo_write_if vif, mailbox #(fifo_transaction) txn_mbx);
            this.vif = vif;
            this.txn_mbx = txn_mbx;
        endfunction

        task run();
            fifo_transaction txn;
            forever begin
                @(posedge vif.wclk);
                if (vif.wrst_n && vif.winc && !vif.wfull) begin
                    txn = new();
                    txn.kind = WRITE;
                    txn.data = vif.wdata;
                    txn.timestamp = $time;
                    txn_mbx.put(txn);
                end
            end
        endtask
    endclass

    class fifo_read_monitor;
        virtual fifo_read_if vif;
        mailbox #(fifo_transaction) txn_mbx;

        function new(virtual fifo_read_if vif, mailbox #(fifo_transaction) txn_mbx);
            this.vif = vif;
            this.txn_mbx = txn_mbx;
        endfunction

        task run();
            fifo_transaction txn;
            forever begin
                @(posedge vif.rclk);
                if (vif.rrst_n && vif.rinc && !vif.rempty) begin
                    txn = new();
                    txn.kind = READ;
                    txn.data = vif.rdata;
                    txn.timestamp = $time;
                    txn_mbx.put(txn);
                end
            end
        endtask
    endclass

    class fifo_scoreboard;
        mailbox #(fifo_transaction) txn_mbx;
        bit [7:0] ref_q[$];
        int write_count, read_count, err_count;

        function new(mailbox #(fifo_transaction) txn_mbx);
            this.txn_mbx = txn_mbx;
        endfunction

        task run();
            fifo_transaction txn;
            forever begin
                txn_mbx.get(txn);
                if (txn.kind == WRITE) begin
                    ref_q.push_back(txn.data);
                    write_count++;
                end else begin
                    read_count++;
                    if (ref_q.size() == 0) begin
                        err_count++;
                        $error("%0t | SB | READ underflow | got=0x%0h but reference queue is empty", txn.timestamp, txn.data);
                    end else begin
                        bit [7:0] expected = ref_q.pop_front();
                        if (txn.data !== expected) begin
                            err_count++;
                            $error("%0t | SB | READ MISMATCH | got=0x%0h expected=0x%0h", txn.timestamp, txn.data, expected);
                        end else begin
                            $display("%0t | SB | READ OK | data=0x%0h", txn.timestamp, txn.data);
                        end
                    end
                end
            end
        endtask
    endclass

endpackage
