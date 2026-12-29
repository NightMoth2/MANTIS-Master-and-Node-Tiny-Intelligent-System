# MANTIS — Master and Node Tiny Intelligent System
(Thid readme prepared by Copilot)

MANTIS is a small, two-part neural-network demonstration system. A RobotBASIC
desktop application prepares tabular data and controls training and inference;
an Arduino runs a configurable feed-forward neural network and exchanges data
with the desktop over a serial connection.

The project is intended for experimentation and learning. The Arduino node
supports configurable network layers, backpropagation, feature and target
normalization, predictions, serial reports, and saving/loading network
parameters in EEPROM. The RobotBASIC master provides a graphical workflow for
loading numeric data, choosing features and targets, configuring the network,
running cross-validation, testing, and writing logs and prediction reports.

## Repository contents

| Path | Purpose |
| --- | --- |
| `MANTIS_02_ARDUINO_NODE/` | Arduino sketch, neural-network implementation, dynamic arrays, serial protocol, and state-machine diagrams |
| `MANTIS_02_RBASIC_MASTER/` | RobotBASIC GUI/master program and its serial, MANTIS protocol, logging, and general-purpose libraries |
| `MANTIS_02_RBASIC_MASTER/Plane text datasets/` | Delimited numeric sample datasets used by the master |
| `MANTIS_02_RBASIC_MASTER/Datasets/` | Spreadsheet and archive versions of sample datasets and related material |
| `MANTIS_02_RBASIC_MASTER/Test results/` | Example output and test artifacts |
| `Performance evaluation with KNIME/` | KNIME performance-evaluation material |

## Requirements

- An Arduino-compatible board with enough RAM and EEPROM for the selected
  network. The repository does not specify a required board model; network
  size and available memory vary by board.
- Arduino IDE (or another Arduino-compatible build/upload environment).
  `EEPROM.h` is supplied by the Arduino platform. The project’s other headers
  and source files are in `MANTIS_02_ARDUINO_NODE/`.
- RobotBASIC for the desktop master and its GUI, serial-port, and file APIs.
- A USB serial connection between the computer and the Arduino. Both programs
  are configured for **115200 baud, 8 data bits, no parity, 1 stop bit, and no
  flow control (115200 8N1)**.

The source does not declare a tested board or RobotBASIC version. Confirm
compatibility with the versions and hardware you use.

## Getting started

### 1. Upload the Arduino node

1. Open `MANTIS_02_ARDUINO_NODE/MANTIS_02_ARDUINO_NODE.ino` in the Arduino IDE.
   Keep the accompanying `.cpp` and `.h` files in the sketch folder so the
   local includes can be resolved.
2. Select your connected board and port, then compile and upload the sketch.
3. Keep the board powered and connected to USB. Do not leave another serial
   monitor or application holding the same port while RobotBASIC is connected.

The node starts in a waiting state and sends an `RDY` handshake when it is
idle. Its neural-network defaults, including activation functions and training
parameters, are in `Mantis_NN.h`.

### 2. Prepare and launch the RobotBASIC master

1. Open `MANTIS_02_RBASIC_MASTER/MANTIS_02_MASTER.BAS` in RobotBASIC.
   Keep the included `.BAS` libraries alongside it.
2. Run the program from `MANTIS_02_RBASIC_MASTER/` so its relative dataset
   paths resolve as intended.
3. Create a `Logs and outputs` directory in that folder before launching if it
   does not already exist. The program writes timestamped log and neural
   network report files there.
4. In the GUI, choose the Arduino COM port and select **Connect to UART**.
   The connection and node-ready indicators should turn green when available.

### 3. Load data and configure the network

1. Use **Select data file** to choose a sample or your own dataset.
2. Set **Cols cnt** to the number of fields in each row and **Delimiter** to
   the one-character separator (the included `.data` files use `;`).
3. Set **Target columns** to comma-separated, zero-based column indexes.
   All other columns are treated as features. For example, `4` makes the fifth
   column the target, as in the provided five-column Iris examples.
4. Select **Load data**. This parses the rows and calculates each feature and
   target’s minimum and maximum values.
5. Enter the network architecture as comma-separated layer sizes, such as
   `4,12,1` for four inputs, one hidden layer with twelve nodes, and one
   output. The first and last layer sizes should match the number of features
   and targets.
6. Connect to the board, then select **Init New NN** and wait for confirmation.
   To restore a previously saved network instead, initialize the same
   architecture first and then select **Load NN from EEPROM**.
7. Select **Send Metadata to NN** before training or testing. This sends the
   feature and target min/max values used for normalization and decoding.

Dataset files should contain numeric values only, with one sample per line
and no header row. Categorical labels must be encoded numerically before use;
the provided Iris numeric-class data illustrates this. The feature and target
counts should match the network input and output layer sizes. The master fills
missing network dimensions with zero, so matching dimensions is recommended.

### 4. Train, test, and save

- Set **Num of Epochs**, **Crossval k**, and **Num of Training Cycles**, then
  select **Train**. Training uses contiguous row blocks as test folds: for
  each epoch, it trains on rows outside the current block and tests on the
  held-out block. It also records an initial test result before training.
  Fold selection cycles through the configured `k` blocks.
- Select **Test** to run inference on every row in the currently loaded data.
  To test a separate dataset, load that dataset after training and retain the
  training normalization metadata on the node; do not send the test dataset’s
  metadata in place of the training metadata.
- Select **Save NN to EEPROM** to persist network parameters, or **Load NN
  from EEPROM** to restore them later. Use the same network architecture when
  restoring saved parameters.
- Select **Print NN to Serial** to request a serial report from the node.

Training and testing update the GUI counters and status indicators. The
timestamped `LOG.txt` records program activity; `NN_REPORT.txt` contains
semicolon-separated training/test rows with the run label, epoch, row index,
features, targets, and predictions. The report file is suitable for analysis
in a spreadsheet or similar tool.

## Serial protocol overview

Both sides implement the RBS stop-and-wait ARQ protocol. A data frame has this
form:

```text
[sequence number, label, message type, optional argument]
```

In the actual byte stream, these fields are concatenated between `[` and `]`,
for example `[0L=3]`. Sequence numbers alternate between `0` and `1`;
acknowledgments confirm receipt, while the separate `RDY` handshake indicates
that the node is ready for another operation. The protocol also defines reset
and negative-acknowledgment handshakes.

Common MANTIS labels are `L` (layer count), `N` (add layer), `C` (network
command), `i`/`j` (row/column cursor), `X`/`Y` (feature/target values),
`F`/`T` (feature/target metadata), `O` (prediction), and `R` (report).
Network commands include initialize (`I`), load (`L`), train (`T`), predict
(`P`), return predictions (`O`), save (`S`), and print (`D`). The Arduino
sketch and `MANTIS_PROTOCOL.BAS` define the complete labels and arguments.

## Troubleshooting

- **Cannot connect:** verify the selected COM port, close other serial
  applications, and check the shared 115200 8N1 settings.
- **No ready/confirmation response:** check board power, upload status, serial
  wiring/USB connection, and that both programs are using the same protocol
  settings.
- **Dataset does not load correctly:** confirm the working directory, data
  path, delimiter, column count, numeric-only rows, and zero-based target
  indexes.
- **Network initialization or EEPROM loading fails:** verify available board
  memory and use the exact same layer sizes as when the parameters were saved.
- **No report/log files appear:** ensure `Logs and outputs` exists under
  `MANTIS_02_RBASIC_MASTER/` and that the program can write to it.

## Notes

- Changing neural-network behavior (activation functions, loss function,
  training speed, and related settings) requires editing the compile-time
  definitions in `Mantis_NN.h` and uploading the sketch again.
- EEPROM stores the network parameters, not the desktop dataset or its files.
- The project includes sample data, test artifacts, state-machine diagrams,
  and a KNIME evaluation archive; these are supporting materials rather than
  prerequisites for the basic master/node workflow.
