
# I2C-to-16x2 LCD Controller using Verilog HDL

## Project Overview

This project focuses on the design and verification of an I2C-to-16x2 LCD Controller using Verilog HDL.

The design integrates four major modules:

- I2C Master
- I2C Slave
- Command Decoder
- FSM-based LCD Controller

The system receives commands and character data through I2C communication, decodes the received information, and generates the required control and data signals for a 16x2 LCD.

## Features

- I2C Master and Slave communication
- 7-bit slave address support
- Command and character data decoding
- LCD initialization sequence
- Character display
- LCD clear display command
- Cursor positioning
- FSM-based control logic
- RTL simulation and verification

## System Architecture

The project consists of the following modules:

1. **I2C Master:** Generates I2C transactions and transmits application data.
2. **I2C Slave:** Receives I2C data and provides it to the command decoder.
3. **Command Decoder:** Identifies commands and character data and generates the corresponding LCD control signals.
4. **LCD Controller:** Performs LCD initialization and controls RS, RW, EN, and data signals.
5. **Top Module:** Integrates all the modules into a complete system.

## Application Packet Format

| Opcode | Function | Payload |
|--------|----------|---------|
| 00 | LCD instruction | 1 byte |
| 01 | Character data | 1 byte |
| 02 | Cursor positioning | Row + Column |

The cursor coordinates are zero-based:
- Row: 0 or 1
- Column: 0 to 15

## Example Operations

| Operation | Application Data |
|-----------|------------------|
| Display character A | 01 41 |
| Clear LCD | 00 01 |
| Cursor positioning (row 2, column 5) | 02 01 04 |

## Simulation

The design is verified using a Verilog testbench.

The testbench checks:
- I2C communication
- Data reception and decoding
- LCD initialization
- Character display
- LCD command execution
- Cursor positioning
- Error conditions

Example test message:

**I2C LCD Ready**

## Tools Used

- Verilog HDL
- Xilinx Vivado
- Vivado Behavioral Simulation

## Project Status

RTL design and simulation-based verification.

Physical FPGA implementation and hardware testing are not covered by the current simulation results.

## Author

Developed as an Electronics and Communication Engineering project.
