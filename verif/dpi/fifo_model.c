#include <stdio.h>

// Golden reference model for the async FIFO, called from SystemVerilog via
// DPI-C. Mirrors the DUT's push/pop/full/empty behavior with a plain C ring
// buffer, independent of the SV scoreboard in async_fifo_tb.sv.

#define MAX_DEPTH 4096

static int fifo_data[MAX_DEPTH];
static int depth;
static int write_ptr;
static int read_ptr;
static int count;

void fifo_init(int fifo_depth) {
    depth = fifo_depth;
    write_ptr = 0;
    read_ptr = 0;
    count = 0;
    printf("fifo_model: initialized, depth=%d\n", depth);
}

int fifo_push(int data) {
    if (count >= depth) {
        return 0;
    }
    fifo_data[write_ptr] = data;
    write_ptr = (write_ptr + 1) % depth;
    count++;
    return 1;
}

int fifo_pop(void) {
    int data;
    if (count <= 0) {
        return -1;
    }
    data = fifo_data[read_ptr];
    read_ptr = (read_ptr + 1) % depth;
    count--;
    return data;
}

int fifo_is_empty(void) {
    return count == 0;
}

int fifo_is_full(void) {
    return count >= depth;
}
