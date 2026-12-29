/*
MANTIS (Master And Slave Tiny Intelligent System)
Copilot comment: This sketch implements the Arduino node side of MANTIS.

Version 02 - 2026-12-28
 - Minor updates

Version 01 - 2026-10-10
 - Basic working version

Utilizes:
- <EEPROM.h> - Arduino standard library for EEPROM
- "KB_NN_3.h" - custom made Neural network for Arduino
- "Dynamic2DArr.h" - custom made 2D dynamic arrays
- "RBSerial_02.h" - custom made ARQ protocol to communicate with PC or other devices using Arduino Serial object

Working principle:

Implemented as simple FSM:
It has only three states: 
 - wait for command from master
 - execute received command
 - idle, send RDY signal

Empty NN and dynamic 2D array objects created in global scope.
They will be initialized/updated by FSM according to commands received from Master.

Tabular data to be received or sent in three frames:
- Frame with row idx (label field: "row", type field: "set", argument field: row idx (integer))
- Frame with col idx (label field: "col", type field: "set", argument field: col idx (integer))
- Frame with table label and value (label field: "table name", type field: "set", argument field: value (double))

STEPS:

1) Initialize NN and data arrays
- Receive number of NN layers from Master;
- Receive number of nodes for each layer from Master;
- Receive command to initialize new NN or to load it from EEPROM from Master;
  It will initialize NN.
  Also it will initialize corresponding data arrays to store features, targets,... etc.
- Send confirmation to Master (optional)

2) Fill metadata arrays (need to normalize features and targets before feed it into NN) 
- Receive (from Master) targets and features metadata and save it to the corresponding data array;
- Send confirmation to Master (optional)

3) Train NN row after row
- Receive from Master features row
- Receive from Master targets row
- Normalize features and targets
- Proceed single row training
- Denormalize NN outputs (optional, to check NN learning performance)
- Send to Master denormalized NN outputs (optional, to check NN learning performance)
- repeat for each training row received from Master
- Send confirmation to Master (optional)

4) Test NN
- Receive from Master features row
- Propagate NN
- Denormalize NN outputs
- Send to Master denormalized NN outputs
- repeat for each test row received from Master
- Send confirmation to Master (optional)

5) Save NN to EEPROM or print it via Serial (optional)
- Receive from Master commands to save NN or to print NN
- Send confirmation to Master (optional)

6) Always send RDY handshake message when idle

List of frames:

Master sends:
Set number of NN layers:      [ S/N | MANTIS_LBL_NN_LAYERS_CNT | RBS_TYPE_SET | int ]                        example "[0L=3]"
Add next NN layer:            [ S/N | MANTIS_LBL_NN_ADD_LAYER | RBS_TYPE_SET | int ]                         example "[0N=9]"
Send feature metadata value:  [ S/N | MANTIS_LBL_ARR_FEATURES_METADATA | RBS_TYPE_SET | double ]             example "[0F=2.64]"
Send target metadata value:   [ S/N | MANTIS_LBL_ARR_TARGETS_METADATA | RBS_TYPE_SET | double ]              example "[0T=1.25]"
Send feature value:           [ S/N | MANTIS_LBL_ARR_FEATURES| RBS_TYPE_SET | double ]                       example "[0X=4.18]"
Send feature value:           [ S/N | MANTIS_LBL_ARR_TARGETS| RBS_TYPE_SET | double ]                        example "[0Y=4.18]"
Init new NN:                  [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_INIT_NEW_NN ]         example "[0C=I]"
Load NN from EEPROM           [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_LOAD_FROM_EEPROM ]    example "[0C=L]"
Train NN                      [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_TRAIN ]               example "[0C=T]"
Return predictions            [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_RETURN_PREDICTIONS ]  example "[0C=O]"
Predict output values         [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_PREDICT ]             example "[0C=P]"
Save NN to EEPROM             [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_SAVE_TO_EEPROM ]      example "[0C=S]"
Print NN to Serial            [ S/N | MANTIS_LBL_NN_COMMAND| RBS_TYPE_SET | MANTIS_ARG_NN_PRINT_TO_SERIAL ]     example "[0C=D]"

Master/Slave sends:
Set cursor to specified row:  [ S/N | MANTIS_LBL_CURSOR_ROW_IDX | RBS_TYPE_SET | int ]                       example "[0i=3]" 
Set cursor to specified col:  [ S/N | MANTIS_LBL_CURSOR_COL_IDX | RBS_TYPE_SET | int ]                       example "[0j=2]" 

Slave sends:
Report, NN initialized:       [ S/N | MANTIS_LBL_NN_REPORT| RBS_TYPE_AT | MANTIS_ARG_NN_INITIALIZED ]           example "[0R@i]"
Report, NN process finished:  [ S/N | MANTIS_LBL_NN_REPORT| RBS_TYPE_AT | MANTIS_ARG_NN_PROC_FINISHED ]         example "[0R@f]"
Report, NN saved:             [ S/N | MANTIS_LBL_NN_REPORT| RBS_TYPE_AT | MANTIS_ARG_NN_PROC_FINISHED ]         example "[0R@f]"
Report, end of report:        [ S/N | MANTIS_LBL_NN_REPORT| RBS_TYPE_AT | MANTIS_ARG_NN_SAVED ]                 example "[0R@s]"
Send prediction:              [ S/N | MANTIS_LBL_ARR_PREDICTIONS | RBS_TYPE_SET | double ]                      example "[0O=1.01]"
Send RDY:                     [ 0 | RBS_LBL_HDS | RBS_TYPE_AT | RBS_ARG_RDY ]                                   example "[0#@>]"

*/

// ========================================================================================================

#include <EEPROM.h>           // To save NN
#include "Mantis_NN.h"          // NN
#include "Dynamic2DArr.h"     // Dynamic 2D arrays to store data
#include "RBSerial_02.h"      // Serial protocol

// ========================================================================================================
#define MIN_REPORT_MODE       // To send necessary messages to serial    

// RBS PROTOCOL LABELS AND COMMANDS
#define MANTIS_LBL_ARR_FEATURES 'X'                // Frame with raw value of a feature 
#define MANTIS_LBL_ARR_FEATURES_METADATA 'F'       // Frame with value of a feature metadata  
#define MANTIS_LBL_ARR_PREDICTIONS 'O'             // Frame with predicted/decoded NN output value
#define MANTIS_LBL_ARR_TARGETS 'Y'                 // Frame with raw value of a target
#define MANTIS_LBL_ARR_TARGETS_METADATA 'T'        // Frame with value of a target metadata 

#define MANTIS_LBL_CURSOR_COL_IDX 'j'              // Frame with cursor column index
#define MANTIS_LBL_CURSOR_ROW_IDX 'i'              // Frame with cursor row index

#define MANTIS_LBL_NN_ADD_LAYER 'N'                // Frame with number of nodes a layer to be added to NN
#define MANTIS_LBL_NN_COMMAND 'C'                  // Frame with some command for NN (command specified in argument field)
#define MANTIS_LBL_NN_LAYERS_CNT 'L'               // Frame with NN layers number
#define MANTIS_LBL_NN_PARAM 'S'                    // Frame with some NN setting or parameter
#define MANTIS_LBL_NN_REPORT 'R'                   // Frame with some report from NN          

#define MANTIS_ARG_NN_INIT_NEW_NN 'I'              // MANTIS_LBL_NN_COMMAND argument: initialize new NN
#define MANTIS_ARG_NN_INITIALIZED 'i'              // MANTIS_LBL_NN_REPORT argument: NN is initialized
#define MANTIS_ARG_NN_LOAD_FROM_EEPROM 'L'         // MANTIS_LBL_NN_COMMAND argument: load NN from EEPROM
#define MANTIS_ARG_NN_LOADED 'l'                   // MANTIS_LBL_NN_REPORT argument: NN is loaded from EEPROM
#define MANTIS_ARG_NN_PREDICT 'P'                  // MANTIS_LBL_NN_COMMAND argument: predict output values
#define MANTIS_ARG_NN_PRINT_TO_SERIAL 'D'          // MANTIS_LBL_NN_COMMAND argument: print NN weights and parameters to arduino serial output
#define MANTIS_ARG_NN_PROC_FINISHED 'f'            // MANTIS_LBL_NN_REPORT argument: NN current process/command is finished
#define MANTIS_ARG_NN_REPORT_END 'E'               // MANTIS_LBL_NN_REPORT argument: NN report is finished (used for multi-frame reports)
#define MANTIS_ARG_NN_RETURN_PREDICTIONS 'O'       // MANTIS_LBL_NN_COMMAND argument: send predictions via serial comm protocol
#define MANTIS_ARG_NN_SAVE_TO_EEPROM 'S'           // MANTIS_LBL_NN_COMMAND argument: save NN to EEPROM       
#define MANTIS_ARG_NN_SAVED 's'                    // MANTIS_LBL_NN_REPORT argument: NN is saved to EEPROM
#define MANTIS_ARG_NN_TRAIN 'T'                    // MANTIS_LBL_NN_COMMAND argument: train NN

// VARS AND OBJECTS
int mantis_nn_layers_cnt = 0;            // to store number of NN layers
int mantis_layer_to_add_idx = 0;         // to store current idx of layer to add, starts from 0
int mantis_layer_to_add_nodes_cnt = 0;   // to store number of nodes in current layer to add
int mantis_cursor_row_idx = 0;           // to store current row idx
int mantis_cursor_col_idx = 0;           // to store current col idx

unsigned long mantis_tmr_last_rdy = 0;   // timer to store last time RDY frame was sent (NOT USED)
unsigned long mantis_tmr_last_proc = 0;   // timer to store last time RDY frame was sent (NOT USED)
unsigned long mantis_send_rdy_delay_ms = 30;    // mS, default 30
int mantis_rdy_sent_cnt = 0;              // counter
int mantis_max_rdy_in_chain_cnt = 5;     // default 10

bool mantis_is_cmd_received = false;     // Flag indicating whether a valid frame was received via serial
char mantis_last_cmd_lbl_received;       // to store last command label received via serial
char mantis_last_cmd_type_received;      // to store last command type received via serial
char mantis_last_cmd_arg_received;       // to store last command argument received via serial

// Data tables
Dynamic2DArr<double> MantisX_Raw;       // To store raw features values
Dynamic2DArr<double> MantisY_Raw;       // To store raw targets values
Dynamic2DArr<double> MantisX_Enc;       // To store normalized/encoded features values
Dynamic2DArr<double> MantisY_Enc;       // To store normalized/encoded targets values
// Metadata
int mantis_metadata_cols_cnt = 2;        // Number of columns in metadata arrays (for this moment only two - for min and max values)
Dynamic2DArr<double> MantisX_MD;        // To store features metadata
Dynamic2DArr<double> MantisY_MD;        // To store targets metadata
// Decoded output
Dynamic2DArr<double> MantisO_Dec;       // To store denormalized/decoded NN outputs

// Neural network object
NN testNN;

// Comm protocol object
RBSerial commProtocol;


// FSM
enum FSM_state {
    FSM_PROCEED_FRAME,       // Execute command received via serial
    FSM_IDLE,           // Send RDY packet via serial when idle
    FSM_START,              // Starting FSM node
    FSM_SEND_RDY,
    FSM_WAIT_FOR_FRAME    // Try to receive command via serial
};
FSM_state fsm_state = FSM_START;  // First FSM state


// EEPROM related
const byte eepromControl1 = 1;
const byte eepromControl2 = 2;
const byte eepromControl3 = 3;
const byte eepromControl4 = 4;
bool isNNLoadedFromEEPROM = false;


// ========================================================================================================
void setup() {
  // put your setup code here, to run once:

  Serial.begin(115200);
  commProtocol.addSerial(&Serial);
  display_freeram();
  delay(1000);
  Serial.println(F("****ARDUINO REFSM_START****"));
  
}


void loop() {
  // put your main code here, to run repeatedly:

  switch(fsm_state){

    // -------------------------
    case FSM_PROCEED_FRAME:{

      

      // Proceed received frame
      mantis_proceed_received_frame(); 

      // Reset counter of sent "rdy" messages
      mantis_rdy_sent_cnt = 0;    

      // Reset Flag
      mantis_is_cmd_received = false;   

      // Reset timer
      mantis_tmr_last_proc = millis();
      
      //mantis_send_ready();
     
      // Next state
      fsm_state = FSM_IDLE;
      break;
    }


    // -------------------------
    case FSM_IDLE:{

//      if((millis() - mantis_tmr_last_proc >= mantis_send_rdy_delay_ms) && (mantis_rdy_sent_cnt <= mantis_max_rdy_in_chain_cnt)){
//        mantis_send_ready(); 
//        mantis_rdy_sent_cnt++;    
//      }

//      // Next state
//      fsm_state = FSM_WAIT_FOR_FRAME; 
//      

      // Next state
      // Check is it OK to send RDY frame to avoid spamming serial with RDY messages
      if((millis() - mantis_tmr_last_proc >= mantis_send_rdy_delay_ms) && (mantis_rdy_sent_cnt <= mantis_max_rdy_in_chain_cnt)){
        fsm_state = FSM_SEND_RDY;  
      }
      else{
        fsm_state = FSM_WAIT_FOR_FRAME;       
      }
      
      break;
    }


    // -------------------------
    case FSM_SEND_RDY:{

      mantis_send_ready(); 
      mantis_rdy_sent_cnt++;   

      // next state
      fsm_state = FSM_WAIT_FOR_FRAME; 

      break;
    }

    // -------------------------
    case FSM_START:{

      fsm_state = FSM_WAIT_FOR_FRAME;

      // Next state
      break;
    }


    // -------------------------
    case FSM_WAIT_FOR_FRAME:{

      //mantis_is_cmd_received = commProtocol.commReceive();
      mantis_is_cmd_received = commProtocol.receiveARQ();

      // Next state
      if(mantis_is_cmd_received){
        fsm_state = FSM_PROCEED_FRAME;  
//        mantis_rdy_sent_cnt = 0;
//        mantis_tmr_last_proc = millis();
      }
      else{
        fsm_state = FSM_IDLE;  
      }
            
      break;
    }    


    // -------------------------
    default:{

      // Next state
      fsm_state = FSM_WAIT_FOR_FRAME; 
      break;                          
    }
  }// end switch

}


// ========================================================================================================
void mantis_proceed_received_frame(){

  mantis_last_cmd_lbl_received = commProtocol.getParsedLbl();
  mantis_last_cmd_type_received = commProtocol.getParsedType();

  switch(mantis_last_cmd_lbl_received){

    // ------------------------------------------
    // Set number of NN layers
    case MANTIS_LBL_NN_LAYERS_CNT:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        mantis_nn_layers_cnt = commProtocol.argArrToInt();
        testNN.setNumOfLayers(mantis_nn_layers_cnt); 
      }

      break;
    }


    // ------------------------------------------
    // Add NN layer
    case MANTIS_LBL_NN_ADD_LAYER:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        mantis_layer_to_add_nodes_cnt = commProtocol.argArrToInt();
        testNN.setNumOfNodes(mantis_layer_to_add_idx, mantis_layer_to_add_nodes_cnt);  
        mantis_layer_to_add_idx++;
      }

      break;
    }


    // ------------------------------------------
    // Set cursor row idx
    case MANTIS_LBL_CURSOR_ROW_IDX:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        mantis_cursor_row_idx = commProtocol.argArrToInt();
      }

      break;
    }

    
    // ------------------------------------------
    // Set cursor col idx
    case MANTIS_LBL_CURSOR_COL_IDX:{

      //Serial.println(F("ARD: CS: Col_idx")); 
      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        mantis_cursor_col_idx = commProtocol.argArrToInt();
      }

      break;
    }


    // ------------------------------------------
    // Set features metadata value
    case MANTIS_LBL_ARR_FEATURES_METADATA:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        MantisX_MD.setVal(mantis_cursor_row_idx, mantis_cursor_col_idx, commProtocol.argArrToDbl());
      }

      break;
    }


    // ------------------------------------------
    // Set targets metadata value
    case MANTIS_LBL_ARR_TARGETS_METADATA:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        MantisY_MD.setVal(mantis_cursor_row_idx, mantis_cursor_col_idx, commProtocol.argArrToDbl());
      }

      break;
    }  


    // ------------------------------------------
    case MANTIS_LBL_ARR_FEATURES:{
    // Set feature value
    
      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        MantisX_Raw.setVal(mantis_cursor_row_idx, mantis_cursor_col_idx, commProtocol.argArrToDbl());
      }

      break;
    }          


    // ------------------------------------------
    // Set target value
    case MANTIS_LBL_ARR_TARGETS:{

      if(mantis_last_cmd_type_received == RBS_TYPE_SET){
        MantisY_Raw.setVal(mantis_cursor_row_idx, mantis_cursor_col_idx, commProtocol.argArrToDbl());
      }

      break;
    }   

    // ------------------------------------------
    case MANTIS_LBL_NN_COMMAND:{
    // Exec NN command
      
      mantis_exec_received_command();

      break;
    }

    // ------------------------------------------
    default:{

      // Do nothing
      break;                          
    }
    
  }// end switch
  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_exec_received_command(){

  mantis_last_cmd_arg_received = commProtocol.getParsedArgArrPtr()[0];

  switch(mantis_last_cmd_arg_received){

    // ------------------------------------------
    // Initialize new NN with random weights
    case MANTIS_ARG_NN_INIT_NEW_NN:{

      display_freeram();

      testNN.initEmptyNN();        // empty nn allocated
      testNN.randomizeWeights(0);

      mantis_init_data_arrays();

      mantis_layer_to_add_idx = 0;  // Reset idx

      mantis_send_report(MANTIS_ARG_NN_INITIALIZED);

      break;
    }


    // ------------------------------------------
    // Initialize NN by loading it from EEPROM
    case MANTIS_ARG_NN_LOAD_FROM_EEPROM:{

      //testNN.initEmptyNN();        // empty nn allocated
      loadNNFromEEPROM();

      //mantis_init_data_arrays();

      mantis_send_report(MANTIS_ARG_NN_INITIALIZED);

      break;
    }


    // ------------------------------------------
    // Train
    case MANTIS_ARG_NN_TRAIN:{

      // Normalize and encode features and targets rows
      mantis_encode_X();
      mantis_encode_Y();

      //Serial.print(F("ARD RawX:"));
      //print_row_to_serial(MantisX_Raw.getArrPtr()[0], MantisX_Raw.getColsCnt());

      //Serial.print(F("ARD EncX:"));
      //print_row_to_serial(MantisX_Enc.getArrPtr()[0], MantisX_Enc.getColsCnt());

      //Serial.print(F("ARD RawY:"));
      //print_row_to_serial(MantisY_Raw.getArrPtr()[0], MantisY_Raw.getColsCnt());

      //Serial.print(F("ARD EncY:"));
      //print_row_to_serial(MantisY_Enc.getArrPtr()[0], MantisY_Enc.getColsCnt());      

      // Train NN
      testNN.single_train(MantisX_Enc.getArrPtr()[0], MantisY_Enc.getArrPtr()[0]);  // Only one row with idx = 0

      // Send message that training is finished
      mantis_send_report(MANTIS_ARG_NN_PROC_FINISHED);

      break;
    }


    // ------------------------------------------
    // Send predictions
    case MANTIS_ARG_NN_RETURN_PREDICTIONS:{

      // denormalize/decode outputs
      mantis_decode_O();

      //Serial.print(F("ARD RawO:"));
      //print_nn_raw_out();

      //Serial.print(F("ARD DecO:"));
      //print_row_to_serial(MantisO_Dec.getArrPtr()[0], MantisO_Dec.getColsCnt());      

      // Send predictions
      mantis_send_out_predictions();

      // Send message that predictions have been sent
      mantis_send_report(MANTIS_ARG_NN_REPORT_END);

      break;
    }


    // ------------------------------------------
    // Predict
    case MANTIS_ARG_NN_PREDICT:{

      // Normalize and encode features
      mantis_encode_X();

      
      //Serial.print(F("ARD RawX:"));
      //print_row_to_serial(MantisX_Raw.getArrPtr()[0], MantisX_Raw.getColsCnt());

      //Serial.print(F("ARD EncX:"));
      //print_row_to_serial(MantisX_Enc.getArrPtr()[0], MantisX_Enc.getColsCnt());

      // Predict
      testNN.propagate_network(MantisX_Enc.getArrPtr()[0]);

      // Send message that prediction process is finished
      mantis_send_report(MANTIS_ARG_NN_PROC_FINISHED);

      break;
    }


    // ------------------------------------------
    // Save NN to EEPROM
    case MANTIS_ARG_NN_SAVE_TO_EEPROM:{

      saveNNToEEPROM();
      mantis_send_report(MANTIS_ARG_NN_SAVED);
      

      break;
    }


    // ------------------------------------------
    // Print NN weights via serial
    case MANTIS_ARG_NN_PRINT_TO_SERIAL:{

      testNN.disp_NN();
      display_freeram();
      mantis_send_report(MANTIS_ARG_NN_PROC_FINISHED);

      break;
    }


    // ------------------------------------------
    default:{

      break;                          
    }    
    
  }// end switch
  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_init_data_arrays(){

  // Raw features and targets
  MantisX_Raw.init(1, testNN.getCntN(0));                       // Rows: 1; Columns: as many NN input layer (idx = 0) nodes
  MantisY_Raw.init(1, testNN.getCntN(testNN.getCntL() - 1));    // Rows: 1; Columns: as many NN output layer (idx = mantis_nn_layers_cnt - 1) nodes
  
  // Encoded features and targets
  MantisX_Enc.init(1, testNN.getCntN(0));                       // Same as raw X
  MantisY_Enc.init(1, testNN.getCntN(testNN.getCntL() - 1));    // Same as raw Y
  
  // features and targets Metadata
  MantisX_MD.init(testNN.getCntN(0), mantis_metadata_cols_cnt);                        // Rows: as many NN input layer (idx = 0) nodes, columns: 2
  MantisY_MD.init(testNN.getCntN(testNN.getCntL() - 1), mantis_metadata_cols_cnt);     // Rows: as many NN output layer (idx = mantis_nn_layers_cnt - 1) nodes, columns: 2
  
  // Decoded output
  MantisO_Dec.init(1, testNN.getCntN(testNN.getCntL() - 1));    // As Y
  
}

// ------------------------------------------------------------------------------------------------------------
void mantis_send_report(char report_code_char){

  commProtocol.setParsedLbl(MANTIS_LBL_NN_REPORT);
  commProtocol.setParsedType(RBS_TYPE_AT);
  commProtocol.setParsedArgArr(report_code_char);
  commProtocol.transmitARQ();
  //commProtocol.commSendParsedFrame(); 
  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_send_ready(){

  commProtocol.transmitRdy();
  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_encode_X(){
  
  for(int i = 0; i < MantisX_Raw.getRowsCnt(); i++){
    for(int j = 0; j < MantisX_Raw.getColsCnt(); j++){
      
      // Scale using NN map function
      MantisX_Enc.getArrPtr()[i][j] = testNN.fun_map(MantisX_Raw.getArrPtr()[i][j],   // Raw value 
                                                     MantisX_MD.getArrPtr()[j][0],    // Raw value range min
                                                     MantisX_MD.getArrPtr()[j][1],    // Raw value range max
                                                     0,                               // Scaled range min
                                                     1);                              // Scaled range max
    }
  }  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_encode_Y(){


  for(int i = 0; i < MantisY_Raw.getRowsCnt(); i++){
    for(int j = 0; j < MantisY_Raw.getColsCnt(); j++){
      


      // Scale using NN map function
      MantisY_Enc.getArrPtr()[i][j] = testNN.fun_map(MantisY_Raw.getArrPtr()[i][j],   // Raw value 
                                                     MantisY_MD.getArrPtr()[j][0],    // Raw value range min
                                                     MantisY_MD.getArrPtr()[j][1],    // Raw value range max
                                                     0,                               // Scaled range min
                                                     1);                              // Scaled range max      
    }
  }  
}


// ------------------------------------------------------------------------------------------------------------
void mantis_decode_O(){

  double tmp = 0;
  for(int o_idx = 0; o_idx < testNN.getCntN(testNN.getCntL() - 1); o_idx++){

    // Scale from the output activation function domain into the raw value range
    tmp = testNN.fun_map(testNN.getA(testNN.getCntL() - 1, o_idx),  // NN output
                         0,                                         // Scaled range min
                         1,                                         // Scaled range min
                         MantisY_MD.getVal(o_idx, 0),               // Raw value range min 
                         MantisY_MD.getVal(o_idx, 1));              // Raw value range max

    // Save the raw value to the decoded outputs array
    MantisO_Dec.setVal(0, o_idx, tmp);
    
  }

}


// ------------------------------------------------------------------------------------------------------------
void mantis_send_out_predictions(){

  // Only one row with idx = 0
  for(int out_idx = 0; out_idx < MantisO_Dec.getColsCnt(); out_idx++){

    commProtocol.setParsedLbl(MANTIS_LBL_CURSOR_ROW_IDX);
    commProtocol.setParsedType(RBS_TYPE_SET);
    commProtocol.intToArgArr(0);                // only one row, Row idx always = 0    
    commProtocol.transmitARQ();
    //commProtocol.commSendParsedFrame(); 

    commProtocol.setParsedLbl(MANTIS_LBL_CURSOR_COL_IDX);
    commProtocol.setParsedType(RBS_TYPE_SET);
    commProtocol.intToArgArr(out_idx);                
    commProtocol.transmitARQ();
    //commProtocol.commSendParsedFrame(); 

    commProtocol.setParsedLbl(MANTIS_LBL_ARR_PREDICTIONS);
    commProtocol.setParsedType(RBS_TYPE_SET);
    commProtocol.dblToArgArr(MantisO_Dec.getVal(0,out_idx));   // only one row, Row idx always = 0             
    commProtocol.transmitARQ();
    //commProtocol.commSendParsedFrame(); 
        
  } 
}

// ------------------------------------------------------------------------------------------------------------
void print_row_to_serial(double* Row, int cols_cnt){

  for(int j = 0; j < cols_cnt; j++){
    Serial.print(Row[j]);
    Serial.print(F(";"));
  }
  Serial.println();
  
}

// ------------------------------------------------------------------------------------------------------------
void print_nn_raw_out(){

  for(int j = 0; j < testNN.getCntN(testNN.getCntL() - 1); j++){
    Serial.print(testNN.getA(testNN.getCntL() - 1, j));
    Serial.print(F(";"));
  }
  Serial.println();
  
}


// ------------------------------------------------------------------------------------------------------------
void display_freeram() {
  #ifdef MIN_REPORT_MODE
    Serial.print(F(" - SRAM left: "));
    Serial.println(freeRam());
  #endif
}

int freeRam() {
  extern int __heap_start,*__brkval;
  int v;
  return (int)&v - (__brkval == 0  ? (int)&__heap_start : (int) __brkval);  
}



// ------------------------------------------------------------------------------------------------------------
int saveToEEPROM_double2D(double** Arr, int r_cnt, int c_cnt, int add){
  
  //
  // Save 2D Array passed as double pointer to EEPROM
  // Based on Arduino documentation on EEPROM
  // https://docs.arduino.cc/learn/programming/eeprom-guide
  // 
  // Arguments:
  // - double** Arr - 2D array as double pointer
  // - int r_cnt - number of rows
  // - int c_cnt - number of columns
  // - int add - EEPROM address to start with
  // 
  // Return:
  // - int add - next EEPROM address just after the saved array
  // 
  // Depends/Updates
  //  - library <EEPROM.h>
  // 
  //
  for(int r = 0; r < r_cnt; r++){
    for(int c = 0; c < c_cnt; c++){
      EEPROM.put(add, Arr[r][c]);
      add += sizeof(double);
    }
  } 

  return add;
}

// ------------------------------------------------------------------------------------------------------------
int readFromEEPROM_double2D(double** Arr, int r_cnt, int c_cnt, int add){

  // Read data from EEPROM into 2D Array (passed as double pointer)
  // Based on Arduino documentation on EEPROM
  // https://docs.arduino.cc/learn/programming/eeprom-guide
  // 
  // Arguments:
  // - double** Arr - 2D array as double pointer
  // - int r_cnt - number of rows
  // - int c_cnt - number of columns
  // - int add - EEPROM address to start with
  // 
  // Return:
  // - int add - next EEPROM address after finishing reading array Arr
  // 
  // Depends/Updates
  //  - library <EEPROM.h>
  //
   
  for(int r = 0; r < r_cnt; r++){
    for(int c = 0; c < c_cnt; c++){
      EEPROM.get(add, Arr[r][c]);
      add += sizeof(double);
    }
  } 

  return add;
}

// ------------------------------------------------------------------------------------------------------------
int saveNNToEEPROM(){

  // Save the robot's NN weights and some related data to EEPROM

  // reset starting address
  int eeprom_addr = 0; 

  // Save control bytes */
  EEPROM.put(eeprom_addr, eepromControl1);
  eeprom_addr += sizeof(byte);
  EEPROM.put(eeprom_addr, eepromControl2);
  eeprom_addr += sizeof(byte);
  EEPROM.put(eeprom_addr, eepromControl3);
  eeprom_addr += sizeof(byte);
  EEPROM.put(eeprom_addr, eepromControl4);
  eeprom_addr += sizeof(byte);

  // Save each layer nodes biases, bias weights and input weights (excluding input layer)   
  // for each layer (excluding input layer
  for(byte l_idx = 1; l_idx < testNN.getCntL(); l_idx++){
    // for each node
    for(byte n = 0; n < testNN.getCntN(l_idx); n++){
      // save biases
      EEPROM.put(eeprom_addr, testNN.getB(l_idx, n));
      eeprom_addr += sizeof(double);  
        
      // save biases weights
      EEPROM.put(eeprom_addr, testNN.getWb(l_idx, n));
      eeprom_addr += sizeof(double);  

      // for each input weight
      for(byte w = 0; w < testNN.getCntW(l_idx); w++){
        // save inputs weights
        EEPROM.put(eeprom_addr, testNN.getW(l_idx, n , w));
        eeprom_addr += sizeof(double);    
      } // end looping input weights  
    } // end looping nodes    
  } // end looping layers
   
        
  return eeprom_addr;  
}

int loadNNFromEEPROM(){

  // Loads the robot's NN weights and some related data from EEPROM
  // Arguments:
  // - unsigned int cnt_alerts - counter, stores the quantity of obstacles encountered by the robot
  // - unsigned int cnt_learn - counter, stores the quantity of individual learning events
  // 
  // Return:
  // - int eeprom_addr - next EEPROM address after finishing reading NN data

  // set starting address
  int eeprom_addr = 0; 

  // temp variable
  double temp = 0;

  // Load EEPROM control bytes and set the success flag if they are valid
  byte controlCheck1;
  byte controlCheck2;
  byte controlCheck3;
  byte controlCheck4;
  EEPROM.get(eeprom_addr, controlCheck1);
  eeprom_addr += sizeof(byte);
  EEPROM.get(eeprom_addr, controlCheck2);
  eeprom_addr += sizeof(byte);
  EEPROM.get(eeprom_addr, controlCheck3);
  eeprom_addr += sizeof(byte);
  EEPROM.get(eeprom_addr, controlCheck4);
  eeprom_addr += sizeof(byte);

  if((controlCheck1==eepromControl1) && (controlCheck2==eepromControl2) && (controlCheck3==eepromControl3) && (controlCheck4==eepromControl4)){
     isNNLoadedFromEEPROM = true;
  }
  else{
     isNNLoadedFromEEPROM = false;
  }

  // Load each layer nodes biases, bias weights and input weights (excluding input layer)   
  // for each layer (excluding input layer
  for(byte l_idx = 1; l_idx < testNN.getCntL(); l_idx++){
    // for each node
    for(byte n = 0; n < testNN.getCntN(l_idx); n++){
      // load biases
      EEPROM.get(eeprom_addr, temp);
      testNN.setB(temp, l_idx, n);
      eeprom_addr += sizeof(double);
        
      // load biases weights
      EEPROM.get(eeprom_addr, temp);
      testNN.setWb(temp, l_idx, n);
      eeprom_addr += sizeof(double);

      // for each input weight
      for(byte w = 0; w < testNN.getCntW(l_idx); w++){
        // load inputs weights
        EEPROM.get(eeprom_addr, temp);
        testNN.setW(temp, l_idx, n, w);
        eeprom_addr += sizeof(double);            
      } // end looping weights   
    } // end looping nodes   
  } // end looping layers
  
  return eeprom_addr;  
}
