# AES-128 Encryption / Decryption Core in Verilog

A complete AES-128 core written in synthesizable Verilog: a byte-serial **encryption** engine with on-the-fly key expansion, a matching **decryption** engine with an inverse key schedule, and a top-level wrapper that chains them into a full round trip. The design is verified in simulation and taken through Vivado synthesis and implementation on an Artix-7 (`xc7a35tcpg236-1`).

![System overview](docs/images/01_system_overview.png)

## Highlights

- **Byte-serial I/O**: one byte of data and one byte of key per clock, 16 clocks to load a block and 16 to read it out.
- **10-round AES-128** for both directions, driven by small FSMs (8 states each).
- **On-the-fly key generation**: no stored key schedule. Encryption derives each round key from the previous one and exposes the last round key (`K10`); decryption starts from `K10` and walks the schedule backwards (`Gen_Prev_Key`).
- **Ping-pong datapath**: two 4x4 state matrices (`New_matrix_1` / `New_matrix_2`) alternate between rounds, so each transformation is a single register-to-register step.
- **GF(2^8) arithmetic with log/exp tables** (`gmul`) for MixColumns and InvMixColumns instead of shift-and-XOR chains.
- **Lookup tables embedded in the RTL** (S-Box, inverse S-Box, log, exp, MixColumns matrix, Rcon), so the design synthesizes correctly without external memory files.

## Repository structure

```
.
├── rtl/
│   ├── AES-128.v            top level (module AES_128)
│   ├── AES_Encryption.v     encryption core
│   └── AES_decryption.v     decryption core (module AES_Decryption)
├── tb/
│   ├── AES-128_tb.v         top-level round-trip testbench
│   ├── AES_Encryption_tb.v  encryption testbench
│   ├── AES_decryption_tb.v  decryption testbench
│   └── *.txt                table files loaded by the testbenches
├── constraints/
│   └── aes_basys3.xdc       clock, pin and I/O timing constraints
└── docs/images/             diagrams, waveforms and Vivado screenshots
```

## Interface

Top level `AES_128`, parameters `Width = 8`, `count = 16`, `Rounds = 10`.

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | System clock |
| `rst` | in | 1 | Asynchronous, active-high reset |
| `start` | in | 1 | Begins a block; asserted in the cycle before the first data byte |
| `valid` | in | 1 | High while `plain_text_in` and `key` carry bytes (16 consecutive cycles) |
| `plain_text_in` | in | 8 | Plaintext byte stream |
| `key` | in | 8 | Key byte stream, loaded in parallel with the plaintext |
| `plain_text_out` | out | 8 | Recovered plaintext byte stream |
| `valid_out` | out | 1 | High while `plain_text_out` carries a byte |
| `Done` | out | 1 | Pulses when the block has been fully output |

Bytes are loaded **column-major** into the 4x4 state. `SL1_counter` walks the rows, `SL2_counter` walks the columns, and each state row is a 32-bit word `{col0, col1, col2, col3}`.

![Serial load and state mapping](docs/images/07_serial_load_state_mapping.png)

Inside the top level, the encryption core streams its ciphertext and its last round key (`key_out`, K10) into the decryption core, and `start_dec` kicks off decryption. The top-level output is therefore the decrypted plaintext, which makes the full round trip observable from the outside. Each core can also be simulated on its own.

## Encryption core

`AES_Encryption` loads the 16 data bytes and 16 key bytes, applies the initial AddRoundKey, then runs ten rounds of SubBytes, ShiftRows, MixColumns (skipped in round 10), round-key generation and AddRoundKey. The final state is shifted out serially together with `K10`.

![Encryption FSM](docs/images/02_encryption_fsm.png)

Round-key generation takes 8 cycles (RotWord, SubWord, Rcon XOR, then `W0`..`W3`), so one round costs 12 cycles and the whole computation takes about 120 cycles.

![Encryption micro-architecture](docs/images/05_encryption_microarchitecture.png)

## Decryption core

`AES_Decryption` takes the ciphertext and `K10`, and runs the inverse rounds: InvShiftRows, InvSubBytes, previous round-key generation, AddRoundKey and InvMixColumns (skipped in the last step). Previous round keys are rebuilt from the current key (`W3' = W3 ^ W2`, and so on), with RotWord, SubWord and Rcon applied to produce `W0`.

![Decryption FSM](docs/images/03_decryption_fsm.png)

Decryption reuses the forward S-Box for the key schedule and the inverse S-Box for InvSubBytes.

![Decryption micro-architecture](docs/images/04_decryption_microarchitecture.png)

One decryption round takes 10 cycles (1 + 1 + 6 + 1 + 1), about 100 cycles for the whole computation.

![One decryption round](docs/images/06_decryption_round_timeline.png)

## Verification

The testbenches drive the byte-serial interface, record the output stream, and print plaintext, ciphertext and the last round key as strings and hex. Two vectors were used:

| | Plaintext | Key | Ciphertext (hex) |
|---|---|---|---|
| 1 | `Two One Nine Two` | `Thats my Kung Fu` | `29c3505f571420f6402299b31a02d73a` |
| 2 | `My Name Is Ziad.` | `I'm RTL Engineer` | `028baece100707b542219975b8a5449f` |

Vector 1 is the classic worked AES-128 example. Vector 2 was cross-checked against a software AES implementation (PyCryptodome). In the top-level test the decrypted output equals the original plaintext for vector 2.

Measured latency in simulation, including serial load and serial output:

| Testbench | Clock cycles |
|---|---|
| Encryption only | 154 |
| Decryption only | 134 |
| Top level (encrypt + decrypt) | 272 |

### Top level

![Top-level waveform](docs/images/sim_top_waveform.png)

![Top-level console output](docs/images/sim_top_console.png)

### Encryption

![Encryption waveform](docs/images/sim_encryption_waveform.png)

![Encryption console output](docs/images/sim_encryption_console.png)

### Decryption

![Decryption waveform](docs/images/sim_decryption_waveform.png)

![Decryption console output](docs/images/sim_decryption_console.png)

## FPGA implementation

Target: Artix-7 `xc7a35tcpg236-1`, top module `AES_128`, Vivado default synthesis and implementation strategies, 10 ns (100 MHz) clock constraint.

### Schematics

Elaborated design (RTL view):

![Elaborated schematic](docs/images/schematic_elaborated.png)

Synthesized design, with I/O buffers and the global clock buffer inserted:

![Synthesized schematic](docs/images/schematic_synthesized.png)

### Utilization

Post-implementation:

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Slice LUTs | 16,844 | 20,800 | 81% |
| Slice registers | 1,595 | 41,600 | 4% |
| F7 muxes | 1,619 | 16,300 | 10% |
| F8 muxes | 313 | 8,150 | 4% |
| Slices | 4,748 | 8,150 | 58% |
| Bonded IOB | 30 | 106 | 28% |
| BUFGCTRL | 1 | 32 | 3% |

Per module (post-implementation):

| Module | Slice LUTs | Registers | Slices |
|---|---|---|---|
| `enc` (AES_Encryption) | 7,899 | 782 | 2,207 |
| `dec` (AES_Decryption) | 8,945 | 813 | 2,543 |

Post-synthesis utilization:

![Utilization after synthesis](docs/images/util_synthesis.png)

Post-implementation utilization:

![Utilization after implementation](docs/images/util_implementation.png)

Placed design on the device:

![Device layout](docs/images/device_layout.png)

### Timing

| Metric | Value |
|---|---|
| Clock period constraint | 10.000 ns |
| Worst negative slack (WNS) | XX.XXX ns |
| Total negative slack (TNS) | XX.XXX ns |
| Worst hold slack (WHS) | XX.XXX ns |
| Estimated Fmax | XX MHz |

### Power

Vectorless estimate from the implemented netlist (confidence level: low):

| Total on-chip | Dynamic | Device static | Junction temp. |
|---|---|---|---|
| 0.584 W | 0.512 W | 0.073 W | 27.9 °C |

![Power report](docs/images/power_report.png)

## How to run

### Simulation

Run from the `tb/` folder so the table files are found.

Icarus Verilog:

```bash
cd tb
iverilog -o sim ../rtl/*.v AES-128_tb.v
vvp -n sim
```

ModelSim / Questa:

```bash
cd tb
vlog ../rtl/*.v AES-128_tb.v
vsim -c AES_128_tb -do "run -all; quit -f"
```

The encryption-only and decryption-only benches are `AES_Encryption_tb` and `AES_Decryption_tb`.

### Vivado

1. Create an RTL project with part `xc7a35tcpg236-1`.
2. Add `rtl/*.v` as design sources, `tb/*.v` as simulation sources, and `constraints/aes_basys3.xdc` as constraints.
3. Set `AES_128` as the top module.
4. Run synthesis, then implementation, and open the utilization, timing and power reports from the implemented design.

The constraints file uses the Basys 3 pinout for the 30 top-level ports. The design has been taken through synthesis and implementation only; it has not been tested on hardware.

## Design notes

- The lookup tables are filled in `initial` blocks inside each module. They are read-only, so synthesis infers constant ROMs. The testbenches still load the same tables from the `.txt` files, which is harmless.
- LUT usage is high because the datapath is fully parallel per byte lane: SubBytes reads the S-Box 16 times at once, the key schedule 4 times, and MixColumns evaluates 64 `gmul` calls (each with two log lookups, an add and an exp lookup) per core.
- The reset is asynchronous and active-high with no synchronizer.
- The core processes one block at a time with no chaining mode.

## Future work

- Share a small number of S-Box and GF multiplier instances across cycles to cut LUT usage.
- Map the tables to block RAM and compare area and timing.
- Pipeline MixColumns to raise Fmax.
- Add a synchronized reset and an AXI-Stream wrapper.
- Support AES-192 and AES-256, and block modes such as CBC and CTR.
- Test on a real board.

## Author

Ziad, Electronics & Communication Engineering student focused on digital IC design and RTL engineering.
LinkedIn: [your profile link]
