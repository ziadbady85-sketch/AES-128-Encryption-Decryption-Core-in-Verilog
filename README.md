::: {align="center"}
# AES-128 Encryption & Decryption Core

### A Byte-Serial, Synthesizable Verilog Implementation with On-the-Fly Key Expansion

![Language](https://img.shields.io/badge/Language-Verilog-blue)
![Algorithm](https://img.shields.io/badge/Algorithm-AES--128-6f42c1)
![Platform](https://img.shields.io/badge/FPGA-Artix--7-orange)
![Tool](https://img.shields.io/badge/Tool-Xilinx%20Vivado-red)

**Designed, simulated, synthesized, and implemented by Ziad**
:::

------------------------------------------------------------------------

## Overview

This project implements a complete **AES-128 encryption and decryption
datapath in synthesizable Verilog**. It contains three main design
blocks:

-   **Encryption core** --- accepts a 128-bit plaintext block and key
    through byte-serial inputs, performs the ten AES rounds, and outputs
    the ciphertext.
-   **Decryption core** --- accepts the ciphertext and the final
    encryption round key (`K10`), reconstructs the preceding round keys,
    and recovers the original plaintext.
-   **Top-level wrapper** --- connects the two cores to demonstrate a
    complete encryption--decryption round trip.

The design uses on-the-fly key expansion rather than storing all round
keys. It was verified in simulation and taken through Vivado synthesis
and implementation for an **Artix-7 `xc7a35tcpg236-1`** target.

![System
overview](https://github.com/user-attachments/assets/325c8801-1bed-4ac1-91b4-f9800107ef9a)

## Table of Contents

-   [Key Features](#key-features)
-   [Repository Structure](#repository-structure)
-   [Top-Level Interface](#top-level-interface)
-   [Data Organization](#data-organization)
-   [Architecture](#architecture)
    -   [Encryption](#encryption-core)
    -   [Decryption](#decryption-core)
    -   [Top-Level Dataflow](#top-level-dataflow)
-   [Verification](#verification)
-   [FPGA Implementation](#fpga-implementation)
-   [Power Estimate](#power-estimate)
-   [Future Work](#future-work)

------------------------------------------------------------------------

## Key Features

  -----------------------------------------------------------------------
  Feature                             Description
  ----------------------------------- -----------------------------------
  AES-128                             Implements the standard 128-bit
                                      key, 128-bit data, 10-round AES
                                      algorithm.

  Byte-serial interface               Loads one data byte and one key
                                      byte per valid clock cycle.

  On-the-fly key expansion            Generates encryption round keys as
                                      required; decryption derives
                                      previous round keys from `K10`.

  Separate encrypt/decrypt cores      Each core can be simulated
                                      independently.

  Ping-pong state datapath            Alternates between `New_matrix_1`
                                      and `New_matrix_2` across
                                      transformations.

  GF(2\^8) arithmetic                 Uses log/exp lookup tables in
                                      `gmul` for MixColumns and
                                      InvMixColumns.

  RTL lookup tables                   S-Box, inverse S-Box, log/exp
                                      tables, MixColumns matrix, and Rcon
                                      are embedded in RTL.

  FPGA implementation                 Synthesized and implemented in
                                      Vivado for an Artix-7 device.
  -----------------------------------------------------------------------

## Repository Structure

``` text
.
├── rtl/
│   ├── AES-128.v             # Top level (module AES_128)
│   ├── AES_Encryption.v      # Encryption core
│   └── AES_decryption.v      # Decryption core (module AES_Decryption)
├── tb/
│   ├── AES-128_tb.v          # Top-level round-trip testbench
│   ├── AES_Encryption_tb.v   # Encryption testbench
│   ├── AES_decryption_tb.v    # Decryption testbench
│   └── *.txt                 # Table/data files used by testbenches
├── constraints/
│   └── aes_basys3.xdc        # Clock, pin, and I/O timing constraints
└── docs/
    └── images/               # Supporting diagrams and project figures
```

> The testbench data files are simulation assets. The lookup tables
> required by the synthesizable design are embedded in the RTL.

------------------------------------------------------------------------

## Top-Level Interface

The top-level module is `AES_128`, with parameters `Width = 8`,
`count = 16`, and `Rounds = 10`.

  ----------------------------------------------------------------------------------
  Port                          Direction                Width Description
  ------------------ -------------------- -------------------- ---------------------
  `clk`                             Input                    1 System clock

  `rst`                             Input                    1 Asynchronous,
                                                               active-high reset

  `start`                           Input                    1 Starts processing a
                                                               new block; asserted
                                                               before the first data
                                                               byte

  `valid`                           Input                    1 Indicates valid
                                                               plaintext and key
                                                               bytes

  `plain_text_in`                   Input                    8 Serial plaintext
                                                               input

  `key`                             Input                    8 Serial key input,
                                                               loaded alongside
                                                               plaintext

  `plain_text_out`                 Output                    8 Serial
                                                               recovered-plaintext
                                                               output

  `valid_out`                      Output                    1 Indicates a valid
                                                               output byte

  `Done`                           Output                    1 Indicates completion
                                                               of the output block
  ----------------------------------------------------------------------------------

### Serial transaction

1.  Assert `start` to initiate a block.
2.  Present the 16 plaintext bytes and 16 key bytes, one byte per valid
    cycle.
3.  The encryption core processes the block and streams its ciphertext
    and final round key (`K10`) to the decryption core.
4.  The decryption core recovers the plaintext and streams the result
    through `plain_text_out`.
5.  `valid_out` marks valid output bytes, and `Done` indicates that the
    block has been output.

### State mapping

Input bytes are loaded **column-major** into the 4×4 AES state.
`SL1_counter` traverses rows, while `SL2_counter` traverses columns.
Each state row is represented as a 32-bit word in the order
`{col0, col1, col2, col3}`.

![Serial load and state
mapping](<img width="1920" height="1080" alt="07_minimal_system_and_state_mapping" src="https://github.com/user-attachments/assets/b294ad7d-dea2-4f3d-acc2-534e1a467e64" />
)

------------------------------------------------------------------------

## Architecture

### Encryption Core

The `AES_Encryption` module performs the forward AES-128 transformation:

1.  Loads the 16 plaintext bytes and 16 key bytes.
2.  Applies the initial `AddRoundKey`.
3.  Executes ten rounds using `SubBytes`, `ShiftRows`, `MixColumns`,
    round-key generation, and `AddRoundKey`.
4.  Skips `MixColumns` in the final round, as required by AES.
5.  Shifts out the ciphertext serially together with the final round
    key, `K10`.

The encryption controller uses an eight-state FSM. Round-key generation
takes eight cycles (RotWord, SubWord, Rcon XOR, and the `W0`--`W3` word
updates). The reported round computation is approximately 12 cycles per
round, or approximately 120 cycles for the ten rounds.

![Encryption
FSM](https://github.com/user-attachments/assets/62d404e6-cc84-4364-8da6-1c99a66d7f7b)

![Encryption
micro-architecture](https://github.com/user-attachments/assets/d3c914f4-6910-42af-a379-ee05c24910ef)

### Decryption Core

The `AES_Decryption` module receives the ciphertext and `K10`, then
performs the inverse AES transformations:

1.  Applies the inverse round flow, beginning with the final encryption
    round key.
2.  Performs `InvShiftRows` and `InvSubBytes`.
3.  Reconstructs the previous round key from the current key.
4.  Applies `AddRoundKey` and `InvMixColumns` where required.
5.  Outputs the recovered plaintext serially.

Previous round keys are reconstructed from the current key words (for
example, `W3' = W3 ^ W2`), with RotWord, SubWord, and Rcon used to
recover `W0`. The forward S-Box is reused for key expansion, while the
inverse S-Box is used by `InvSubBytes`.

One decryption round takes approximately 10 cycles (1 + 1 + 6 + 1 + 1),
giving approximately 100 cycles for the ten-round computation.

![Decryption
FSM](https://github.com/user-attachments/assets/118a95cb-837b-4bac-8474-72777fe0f795)

![Decryption
micro-architecture](docs/images/04_decryption_microarchitecture.png)

![One decryption
round](https://github.com/user-attachments/assets/7c41b39a-8c63-4f18-ba22-6ba358251afd)

### Top-Level Dataflow

The top-level `AES_128` connects the encryption and decryption engines.
The encryption core passes its ciphertext stream and final round key
(`key_out`, `K10`) to the decryption core. The `start_dec` control
signal starts decryption.

Consequently, the top-level output is the plaintext recovered after the
complete encrypt--decrypt sequence. The encryption and decryption cores
can also be tested independently using their respective testbenches.

------------------------------------------------------------------------

## Verification

The project includes separate testbenches for encryption, decryption,
and the complete top-level round trip. The testbenches drive the
byte-serial interface, capture output bytes, and display plaintext,
ciphertext, and the final round key in text and hexadecimal formats.

### Test vectors

  ----------------------------------------------------------------------------------------------------
                 Vector Plaintext            Key                  Expected ciphertext (hex)
  --------------------- -------------------- -------------------- ------------------------------------
                      1 `Two One Nine Two`   `Thats my Kung Fu`   `29c3505f571420f6402299b31a02d73a`

                      2 `My Name Is Ziad.`   `I'm RTL Engineer`   `028baece100707b542219975b8a5449f`
  ----------------------------------------------------------------------------------------------------

-   **Vector 1** is the classic AES-128 worked example.
-   **Vector 2** was cross-checked against a software AES implementation
    using PyCryptodome.
-   The top-level simulation verifies that the decrypted output matches
    the original plaintext for Vector 2.

### Measured simulation latency

The following cycle counts include serial loading and serial output, as
measured in the project simulations.

  Testbench                               Measured cycles
  ------------------------------------- -----------------
  Encryption only                                     154
  Decryption only                                     134
  Top level (encryption + decryption)                 272

### Top-level simulation

**Waveform**

![Top-level
waveform](https://github.com/user-attachments/assets/37ef4a56-eaaa-4723-93c4-cdf7730f394e)

**Console output**

![Top-level console
output](https://github.com/user-attachments/assets/3c341336-6225-4367-9e8b-6a1656ec281f)

### Encryption simulation

**Waveform**

![Encryption
waveform](https://github.com/user-attachments/assets/e6fbfcc3-592c-4334-a546-05629537783a)

**Console output**

![Encryption console
output](https://github.com/user-attachments/assets/9ffb1bd9-f78b-432f-836b-b1a2e72ae7e0)

### Decryption simulation

**Waveform**

![Decryption
waveform](https://github.com/user-attachments/assets/bb882250-c4c7-409a-ae46-d352c1086129)

**Console output**

![Decryption console
output](https://github.com/user-attachments/assets/56e1e91c-6459-40d4-ad74-7925f91162bc)

------------------------------------------------------------------------

## FPGA Implementation

The design was synthesized and implemented using **Xilinx Vivado** with
the following target configuration:

  -----------------------------------------------------------------------
  Setting                             Value
  ----------------------------------- -----------------------------------
  FPGA family                         Artix-7

  Device                              `xc7a35tcpg236-1`

  Top module                          `AES_128`

  Clock constraint                    10 ns (100 MHz)

  Implementation strategy             Vivado default synthesis and
                                      implementation strategies
  -----------------------------------------------------------------------

### RTL and synthesized schematics

**Elaborated RTL design**

![Elaborated
schematic](https://github.com/user-attachments/assets/92a63c00-2e25-4e85-8a3f-6a4df57ac288)

**Synthesized design**

The synthesized schematic includes the I/O buffers and global clock
buffer inserted by the implementation flow.

![Synthesized
schematic](https://github.com/user-attachments/assets/5293f793-ebdb-439d-8188-7d4c34bdf488)

### Post-implementation resource utilization

  Resource              Used   Available   Utilization
  ----------------- -------- ----------- -------------
  Slice LUTs          16,844      20,800           81%
  Slice registers      1,595      41,600            4%
  F7 muxes             1,619      16,300           10%
  F8 muxes               313       8,150            4%
  Slices               4,748       8,150           58%
  Bonded IOB              30         106           28%
  BUFGCTRL                 1          32            3%

### Per-core resource utilization

  Module                       Slice LUTs   Registers   Slices
  -------------------------- ------------ ----------- --------
  `enc` (`AES_Encryption`)          7,899         782    2,207
  `dec` (`AES_Decryption`)          8,945         813    2,543

**Post-synthesis utilization**

![Utilization after
synthesis](https://github.com/user-attachments/assets/05c935ea-1ded-4a9e-949f-8cd618c09f58)

**Post-implementation utilization**

![Utilization after
implementation](https://github.com/user-attachments/assets/bc808ff7-bdc2-4864-958f-7e4a6d7532d7)

**Placed design on the FPGA device**

![Device
layout](https://github.com/user-attachments/assets/bdd8487c-d208-431c-a1bd-12ddfa71c577)

------------------------------------------------------------------------

## Power Estimate

Vivado reported the following **vectorless power estimate** for the
implemented netlist. The report indicates a low confidence level, so
these values should be treated as estimates rather than measured board
power.

  Metric                   Estimate
  ---------------------- ----------
  Total on-chip power       0.584 W
  Dynamic power             0.512 W
  Device static power       0.073 W
  Junction temperature      27.9 °C

![Power
report](https://github.com/user-attachments/assets/bedf8fba-6dc2-4638-98df-f0eabe109e6e)

------------------------------------------------------------------------

## Future Work

Potential improvements and extensions include:

-   Reuse a smaller number of S-Box and GF multiplier instances across
    multiple cycles to reduce LUT utilization.
-   Map lookup tables to Block RAM and compare area and timing results.
-   Pipeline MixColumns to improve maximum operating frequency.
-   Add a synchronized reset and an AXI-Stream interface wrapper.
-   Extend the implementation to AES-192 and AES-256.
-   Add block cipher modes such as CBC and CTR.
-   Validate the design on a physical FPGA development board.

------------------------------------------------------------------------

## Author

**Ziad**\
Electronics & Communication Engineering student\
Interested in Digital IC Design, RTL Design, and RTL Verification.

[LinkedIn --- Ziad Bady](https://www.linkedin.com/in/ziad-bady-rtl)

------------------------------------------------------------------------

::: {align="center"}
**AES-128 Encryption & Decryption Core --- Verilog RTL Project**
:::
