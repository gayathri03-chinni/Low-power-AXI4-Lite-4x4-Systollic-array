# Systolic Array — AXI4-Lite Wrapper (Bridge_Top)

## Folder Structure

```text
systolic_array_wrapper/
├── rtl/
│   ├── pe.v                  ← Processing Element (original, unchanged)
│   ├── systolic_array_4x4.v  ← 4x4 array (original, unchanged)
│   ├── systolic_ctrl.v       ← Controller (original, unchanged)
│   ├── top.v                 ← Systolic top (original, unchanged)
│   └── Bridge_Top.v          ← NEW: AXI4-Lite wrapper (top module)
├── constraints/
│   └── constraints.xdc       ← Updated for Bridge_Top AXI ports
├── tb/
│   ├── tb_systolic_arraypat.v ← Original testbench
│   └── tb_systolic_array.tcl  ← Simulation TCL
└── create_project.tcl        ← Automatic project creation script
```

---

## Creating the Vivado Project (Fastest Method)

1. Open Vivado.
2. Open the **Tcl Console** at the bottom.
3. Enter the following command:

```tcl
source {C:/path/to/systolic_array_wrapper/create_project.tcl}
```

That's it! The project will be created automatically, and all the required files will be added.

---

## AXI4-Lite Register Map

| Byte Offset | Register | R/W | Description |
|---|---|---|---|
| 0x00 | CTRL | R/W | [0] = start (auto-clear), [1] = load_weights |
| 0x04 | STATUS | RO | [0] = busy, [1] = done, [5:2] = valid_out_row |
| 0x08 | SEL | R/W | [1:0] = sel_col, [3:2] = sel_row |
| 0x0C | ACC_OUT | RO | acc_out[18:0] sign-extended to 32-bit |
| 0x10 | SERIAL_DATA | WO | [7:0] = weight/activation byte |
| 0x14 | SERIAL_CTRL | WO | [4:0] = addr, [5] = we (1 = weight, 0 = activation) |

---

## Using the AXI4-Lite Wrapper from the Processing System (PS)

The following is an example Vitis C code demonstrating how the Processing System can communicate with the systolic array through the AXI4-Lite interface.

```c
#define BASE_ADDR  0x43C00000   // AXI peripheral base address (update as required)

#define CTRL        (BASE_ADDR + 0x00)
#define STATUS      (BASE_ADDR + 0x04)
#define SEL         (BASE_ADDR + 0x08)
#define ACC_OUT     (BASE_ADDR + 0x0C)
#define SERIAL_DATA (BASE_ADDR + 0x10)
#define SERIAL_CTRL (BASE_ADDR + 0x14)

// Weight loading: W[row][col] -> addr = row*4 + col
void load_weight(int row, int col, int8_t val) {
    Xil_Out32(SERIAL_DATA, (uint32_t)(uint8_t)val);
    Xil_Out32(SERIAL_CTRL, (1<<5) | (row*4 + col));  // we = 1
}

// Activation loading: A[row][col] -> addr = row*4 + col
void load_activation(int row, int col, int8_t val) {
    Xil_Out32(SERIAL_DATA, (uint32_t)(uint8_t)val);
    Xil_Out32(SERIAL_CTRL, (0<<5) | (row*4 + col));  // we = 0
}

// Start computation
void start_compute() {
    Xil_Out32(CTRL, 0x3);  // load_weights = 1, start = 1
}

// Wait until computation is complete
void wait_done() {
    while (!(Xil_In32(STATUS) & 0x2));
}

// Read result from PE[row][col]
int32_t read_result(int row, int col) {
    Xil_Out32(SEL, (row<<2) | col);
    return (int32_t)Xil_In32(ACC_OUT);  // sign-extended result
}
```

---

## Clock and Reset Configuration

- **Clock Frequency:** 50 MHz (period = 20 ns), matching the original design used with the ZC702 board.
- **Clock Signal:** `s_axi_aclk` — system clock.
- **Reset Signal:** `s_axi_aresetn` — active-low reset.

