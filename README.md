# AES-128 Encryption / Decryption Core in Verilog

A complete AES-128 core written in synthesizable Verilog: a byte-serial **encryption** engine with on-the-fly key expansion, a matching **decryption** engine with an inverse key schedule, and a top-level wrapper that chains them into a full round trip. The design is verified in simulation and taken through Vivado synthesis and implementation on an Artix-7 (`xc7a35tcpg236-1`).

![System overview](<img width="1920" height="1080" alt="01_system_overview_neobrutalist" src="https://github.com/user-attachments/assets/325c8801-1bed-4ac1-91b4-f9800107ef9a" />
)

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

![Serial load and state mapping](<img width="1920" height="1080" alt="07_minimal_system_and_state_mapping" src="https://github.com/user-attachments/assets/c88c5b6b-c5cb-4ead-b58a-0d3755c4c774" />
)

Inside the top level, the encryption core streams its ciphertext and its last round key (`key_out`, K10) into the decryption core, and `start_dec` kicks off decryption. The top-level output is therefore the decrypted plaintext, which makes the full round trip observable from the outside. Each core can also be simulated on its own.

## Encryption core

`AES_Encryption` loads the 16 data bytes and 16 key bytes, applies the initial AddRoundKey, then runs ten rounds of SubBytes, ShiftRows, MixColumns (skipped in round 10), round-key generation and AddRoundKey. The final state is shifted out serially together with `K10`.

![Encryption FSM](<img width="1920" height="1080" alt="02_encryption_fsm_pastel" src="https://github.com/user-attachments/assets/62d404e6-cc84-4364-8da6-1c99a66d7f7b" />
)

Round-key generation takes 8 cycles (RotWord, SubWord, Rcon XOR, then `W0`..`W3`), so one round costs 12 cycles and the whole computation takes about 120 cycles.

![Encryption micro-architecture](<img width="1920" height="1080" alt="05b_encryption_microarchitecture_dark" src="https://github.com/user-attachments/assets/d3c914f4-6910-42af-a379-ee05c24910ef" />
)

## Decryption core

`AES_Decryption` takes the ciphertext and `K10`, and runs the inverse rounds: InvShiftRows, InvSubBytes, previous round-key generation, AddRoundKey and InvMixColumns (skipped in the last step). Previous round keys are rebuilt from the current key (`W3' = W3 ^ W2`, and so on), with RotWord, SubWord and Rcon applied to produce `W0`.

![Decryption FSM](<img width="1920" height="1080" alt="03_decryption_fsm_flowchart_dark" src="https://github.com/user-attachments/assets/118a95cb-837b-4bac-8474-72777fe0f795" />
)

Decryption reuses the forward S-Box for the key schedule and the inverse S-Box for InvSubBytes.

![Decryption micro-architecture](docs/images/04_decryption_microarchitecture.png)

One decryption round takes 10 cycles (1 + 1 + 6 + 1 + 1), about 100 cycles for the whole computation.

![One decryption round](<img width="1920" height="1080" alt="04b_decryption_microarchitecture_dark" src="https://github.com/user-attachments/assets/7c41b39a-8c63-4f18-ba22-6ba358251afd" />
)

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

![Top-level waveform](<img width="1875" height="397" alt="AES" src="https://github.com/user-attachments/assets/37ef4a56-eaaa-4723-93c4-cdf7730f394e" />
)

![Top-level console output](<img width="1731" height="329" alt="AES_1" src="https://github.com/user-attachments/assets/3c341336-6225-4367-9e8b-6a1656ec281f" />
)

### Encryption

![Encryption waveform](<img width="1911" height="414" alt="Encryption" src="https://github.com/user-attachments/assets/e6fbfcc3-592c-4334-a546-05629537783a" />
)

![Encryption console output](<img width="1911" height="135" alt="Encryption_1" src="https://github.com/user-attachments/assets/9ffb1bd9-f78b-432f-836b-b1a2e72ae7e0" />
)

### Decryption

![Decryption waveform](<img width="1911" height="334" alt="Decryption" src="https://github.com/user-attachments/assets/bb882250-c4c7-409a-ae46-d352c1086129" />
)

![Decryption console output](<img width="1911" height="140" alt="Decryption_1" src="https://github.com/user-attachments/assets/56e1e91c-6459-40d4-ad74-7925f91162bc" />
)

## FPGA implementation

Target: Artix-7 `xc7a35tcpg236-1`, top module `AES_128`, Vivado default synthesis and implementation strategies, 10 ns (100 MHz) clock constraint.

### Schematics

Elaborated design (RTL view):

![Elaborated schematic](<img width="1481" height="741" alt="elaborated" src="https://github.com/user-attachments/assets/92a63c00-2e25-4e85-8a3f-6a4df57ac288" />
)

Synthesized design, with I/O buffers and the global clock buffer inserted:

![Synthesized schematic](<img width="1491" height="777" alt="syn" src="https://github.com/user-attachments/assets/5293f793-ebdb-439d-8188-7d4c34bdf488" />
)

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

![Utilization after synthesis](<img width="1607" height="346" alt="Screenshot 2026-12-04 005231" src="https://github.com/user-attachments/assets/05c935ea-1ded-4a9e-949f-8cd618c09f58" />
)

Post-implementation utilization:

![Utilization after implementation](<img width="1606" height="367" alt="Screenshot 2026-12-04 050905" src="https://github.com/user-attachments/assets/bc808ff7-bdc2-4864-958f-7e4a6d7532d7" />
)

Placed design on the device:

![Device layout](<img width="1494" height="764" alt="Screenshot 2026-12-04 050715" src="https://github.com/user-attachments/assets/bdd8487c-d208-431c-a1bd-12ddfa71c577" />
)

### Power

Vectorless estimate from the implemented netlist (confidence level: low):

| Total on-chip | Dynamic | Device static | Junction temp. |
|---|---|---|---|
| 0.584 W | 0.512 W | 0.073 W | 27.9 °C |

![Power report](<img width="990" height="391" alt="Screenshot 2026-12-04 051003" src="https://github.com/user-attachments/assets/bedf8fba-6dc2-4638-98df-f0eabe109e6e" />
)


## Future work

- Share a small number of S-Box and GF multiplier instances across cycles to cut LUT usage.
- Map the tables to block RAM and compare area and timing.
- Pipeline MixColumns to raise Fmax.
- Add a synchronized reset and an AXI-Stream wrapper.
- Support AES-192 and AES-256, and block modes such as CBC and CTR.
- Test on a real board.

## Author

Ziad, Electronics & Communication Engineering student focused on digital IC design and RTL engineering.
LinkedIn: [www.linkedin.com/in/ziad-bady-rtl]
