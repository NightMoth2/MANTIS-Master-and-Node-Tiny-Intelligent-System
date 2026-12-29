//==============================================================================================
// Library with functions to

// connect and control NN on MCU
// Ver 01 - 2026-10-02


//==============================================================================================
Init_lib_Mantis_Protocol:

// Sub to keep all related variables in separate file
// RBS_INIT must be called in the main program

// RBS Protocol frame Labels and arguments
// specific for MANTIS 


MANTIS_LBL_ARR_FEATURES = "X"
MANTIS_LBL_ARR_FEATURES_METADATA = "F"
MANTIS_LBL_ARR_PREDICTIONS = "O"
MANTIS_LBL_ARR_TARGETS = "Y"
MANTIS_LBL_ARR_TARGETS_METADATA = "T"

MANTIS_LBL_CURSOR_COL_IDX = "j"
MANTIS_LBL_CURSOR_ROW_IDX = "i"

MANTIS_LBL_NN_ADD_LAYER = "N"
MANTIS_LBL_NN_COMMAND = "C"
MANTIS_LBL_NN_LAYERS_CNT = "L"
MANTIS_LBL_NN_PARAM = "S"
MANTIS_LBL_NN_REPORT = "R"

MANTIS_ARG_NN_INIT_NEW_NN = "I"
MANTIS_ARG_NN_INITIALIZED = "i"
MANTIS_ARG_NN_LOAD_FROM_EEPROM = "L"
MANTIS_ARG_NN_LOADED = "l"
MANTIS_ARG_NN_PREDICT = "P"
MANTIS_ARG_NN_PRINT_TO_SERIAL = "D"
MANTIS_ARG_NN_PROC_FINISHED = "f"
MANTIS_ARG_NN_REPORT_END = "E"
MANTIS_ARG_NN_RETURN_PREDICTIONS = "O"
MANTIS_ARG_NN_SAVE_TO_EEPROM = "S"
MANTIS_ARG_NN_SAVED = "s"
MANTIS_ARG_NN_TRAIN = "T"
MANTIS_ARG_NN_READY = "r"



// Default values (may be updated by user via GUI)
// NEURAL NET ARCHITECTURE
MANTIS_nn_definition_str =  "4,12,1"
Dim MANTIS_NN_Definition[1,3]
mFromString MANTIS_NN_Definition, MANTIS_nn_definition_str ,","  // default NN definition 
MANTIS_nn_layers_cnt = MaxDim(MANTIS_NN_Definition)  // default number of layers
MANTIS_nn_inputs_cnt = 4    // default
MANTIS_nn_outputs_cnt = 1    // default
// ESTIMATED NEURAL NET SIZE
MANTIS_nn_estimated_size_bytes = 0
MANTIS_nn_element_size = 4 // bytes
// TRAINING
MANTIS_epochs_cnt = 20
MANTIS_training_cycles_cnt = 1
MANTIS_trainings_total = MANTIS_epochs_cnt*MANTIS_training_cycles_cnt
MANTIS_tests_total = 1
MANTIS_trainings_counter = 0
MANTIS_tests_counter = 0
MANTIS_crossval_k = 5

// FLAGS
MANTIS_is_nn_ready = false
MANTIS_is_nn_initialized = false
MANTIS_is_training_finished = false
MANTIS_is_test_finished = false
MANTIS_is_nn_loaded_from_eeprom = false
MANTIS_is_nn_saved_to_eeprom = false
MANTIS_is_metadata_sent_to_nn = false
MANTIS_is_nn_printed_to_serial = false

// Misc
MANTIS_nn_report_max_wait_time_ms = 10000 

Return

//==============================================================================================
Sub MANTIS_init_predictions_array(rows_cnt, cols_cnt)

   Call LOG_write("MANTIS: START FUNCTION MANTIS_init_predictions_array()")

   // Array with predictions for one row input
   Dim MANTIS_Predictions[rows_cnt, cols_cnt]
   
   Call LOG_write("Array MANTIS_Predictions[" + ToString(rows_cnt) + "," + ToString(cols_cnt) + "] Initialized")

Return


// ==================================================================================================
Sub MANTIS_send_number_of_nn_layers(layers_cnt)

    Call LOG_write("MANTIS: START FUNCTION MANTIS_send_number_of_nn_layers()")
    Call LOG_write("Number of layers: " + ToString(layers_cnt))

    // num of rows for targets metadata = num of cols for targets data
    _RBS_parsed_lbl = _MANTIS_LBL_NN_LAYERS_CNT
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = layers_cnt
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //Call LOG_write("Sending result: " + ToString(RBS_commSendParsedFrame__Result))
    Call LOG_write("Sending result: " + ToString(RBS_transmitARQ__Result))
//Return RBS_commSendParsedFrame__Result
Return RBS_transmitARQ__Result

// ==================================================================================================
Sub MANTIS_send_add_nn_layer_command(nodes_cnt)

    Call LOG_write("MANTIS: START FUNCTION MANTIS_send_add_nn_layer_command()")
    Call LOG_write("Number of nodes in the layer: " + ToString(nodes_cnt))

    // num of rows for targets metadata = num of cols for targets data
    _RBS_parsed_lbl = _MANTIS_LBL_NN_ADD_LAYER
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = nodes_cnt
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //Call LOG_write("Sending result: " + ToString(RBS_commSendParsedFrame__Result))
    Call LOG_write("Sending result: " + ToString(RBS_transmitARQ__Result))

//Return RBS_commSendParsedFrame__Result
Return RBS_transmitARQ__Result

// ==================================================================================================
Sub MANTIS_send_data_value_to_nn(cursor_i, cursor_j, x, data_array_label)

    // Can send Features, Targets, Its metadata
    // cursor_i - receiving table row idx
    // cursor_j - receiving table column idx
    // x - value to send
    // data_array_label - specifies destination data array (features, targets, metadate etc)
    
    Call LOG_write("MANTIS: START FUNCTION MANTIS_send_data_value_to_nn()")
    Call LOG_write("Array codename: " + ToString(data_array_label) + "[" + ToString(cursor_i) + "," + ToString(cursor_j) + "] = " + ToString(x))    
    
    sending_result = 0
    
    // Set cursor - ROW    
    _RBS_parsed_lbl = _MANTIS_LBL_CURSOR_ROW_IDX
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = ToString(cursor_i)
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //if RBS_commSendParsedFrame__Result == true
    if RBS_transmitARQ__Result == true
       sending_result += 1            // Binary: 001
    endif
    
    Call MANTIS_receive_ready()
    
    // Set cursor - COLUMN
    _RBS_parsed_lbl = _MANTIS_LBL_CURSOR_COL_IDX
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = ToString(cursor_j)
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //if RBS_commSendParsedFrame__Result == true
    if RBS_transmitARQ__Result == true
       sending_result += 2            // Binary: 010
    endif
    
    Call MANTIS_receive_ready()
    
    // Send data
    _RBS_parsed_lbl = data_array_label
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = ToString(x)
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //if RBS_commSendParsedFrame__Result == true
    if RBS_transmitARQ__Result == true
       sending_result += 4            //  Binary: 100
    endif
    
    Call MANTIS_receive_ready()
    
    Call LOG_write("Sending result (must be decimal 7 or binary 111): " + ToString(sending_result))

Return sending_result



// ==================================================================================================
Sub MANTIS_send_command_to_nn(command_argument)

    // command_argument - train, predict, init...etc
    
    Call LOG_write("MANTIS: START FUNCTION MANTIS_send_command_to_nn()")
    Call LOG_write("Command code: " + ToString(command_argument))

    _RBS_parsed_lbl = _MANTIS_LBL_NN_COMMAND
    _RBS_parsed_type = _RBS_TYPE_SET
    _RBS_parsed_arg_str = command_argument
    //Call RBS_commSendParsedFrame()
    Call RBS_transmitARQ()
    
    //Call LOG_write("Sending result: " + ToString(RBS_commSendParsedFrame__Result))
    Call LOG_write("Sending result: " + ToString(RBS_transmitARQ__Result))
    
//Return RBS_commSendParsedFrame__Result
Return RBS_transmitARQ__Result


// ==================================================================================================
Sub MANTIS_receive_prediction()

    Call LOG_write("MANTIS: START FUNCTION MANTIS_receive_prediction()")
    
    // Receive report
    row_idx = 0
    col_idx = 0
    prediction_received = false
    
    start_time = Timer()
    // Try until report received or max wait time elapsed
    while (prediction_received == false) AND (Timer() - start_time < _MANTIS_nn_report_max_wait_time_ms)
    
      // Receive serial data
      
      Call RBS_commReceive()
      //Call RBS_receiveARQ()
      Call LOG_write("SER IN: " + ToString(_RBS_RAW_IN))
      _RBS_RAW_IN = ""
      
      // Check received data and proceed
      //if RBS_receiveARQ__Result == true
      if RBS_commReceive__Result == true
      
         // if cursor row
         if _RBS_parsed_lbl == _MANTIS_LBL_CURSOR_ROW_IDX && _RBS_parsed_type == _RBS_TYPE_SET
            row_idx = ToNumber(_RBS_parsed_arg_str)
            Call LOG_write("Received row_idx = " + ToString(row_idx))
         
         // if cursor column
         elseif _RBS_parsed_lbl == _MANTIS_LBL_CURSOR_COL_IDX && _RBS_parsed_type == _RBS_TYPE_SET
            col_idx = ToNumber(_RBS_parsed_arg_str)
            Call LOG_write("Received col_idx = " + ToString(col_idx))
         
         // if value
         elseif _RBS_parsed_lbl == _MANTIS_LBL_ARR_PREDICTIONS && _RBS_parsed_type == _RBS_TYPE_SET
           MANTIS_Predictions[row_idx,col_idx] = ToNumber(_RBS_parsed_arg_str)
           Call LOG_write("Received predicted val = " + ToString(_RBS_parsed_arg_str)) 
           Call LOG_write("MANTIS_Predictions[" + ToString(row_idx) + "," + ToString(col_idx) + "] = " + ToString(_RBS_parsed_arg_str)) 
                      
         // if end of report
         elseif _RBS_parsed_lbl == _MANTIS_LBL_NN_REPORT && ToString(_RBS_parsed_arg_str) == _MANTIS_ARG_NN_REPORT_END
           prediction_received = true
           Call LOG_write("Received prediction finished flag = " + ToString(prediction_received)) 
         
         else
         endif
      
      endif
    
    wend
    
    Call LOG_write("Receiving result: " + ToString(prediction_received))
    
Return prediction_received

// ==================================================================================================
Sub MANTIS_init_nn()

   // The MANTIS_NN_Definition array must be updated somewhere in the main program
   // (Or used default as is)
   
   Call LOG_write("MANTIS: START FUNCTION MANTIS_init_nn()")
   
   _MANTIS_nn_layers_cnt = MaxDim(MANTIS_NN_Definition)  // number of layers
   _MANTIS_nn_inputs_cnt = MANTIS_NN_Definition[0]
   _MANTIS_nn_outputs_cnt = MANTIS_NN_Definition[_MANTIS_nn_layers_cnt - 1]
   
   // INIT array for predictions
   Call MANTIS_init_predictions_array(1, MANTIS_NN_Definition[_MANTIS_nn_layers_cnt - 1])   // num of cols same as num of nodes in last layer
   Call MANTIS_receive_ready()    // ANALYSIS : NECESSARY CRITICAL???? 
   
   // INIT NN
   // Set num of layers
   Call MANTIS_send_number_of_nn_layers(_MANTIS_nn_layers_cnt)
   Call MANTIS_receive_ready()
   
   // Set each layer
   for i = 0 to _MANTIS_nn_layers_cnt - 1   
       Call MANTIS_send_add_nn_layer_command(MANTIS_NN_Definition[i])
       Call MANTIS_receive_ready()
   Next
   
   // Initialise weights
   Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_INIT_NEW_NN)
   //Call MANTIS_receive_ready()   // ANALYSIS : DONT NEED CRITICAL????    YES
         
   Call LOG_write("Init result: " + ToString(_MANTIS_is_nn_initialized))
       
Return

// ==================================================================================================
Sub MANTIS_load_nn_from_eeprom()

    Call LOG_write("MANTIS: START FUNCTION MANTIS_load_nn_from_eeprom()")

    Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_LOAD_FROM_EEPROM)

    
    Call LOG_write("Loading result: " + ToString(_MANTIS_is_nn_loaded_from_eeprom))

Return

// ==================================================================================================
Sub MANTIS_save_nn_to_eeprom()

    Call LOG_write("MANTIS: START FUNCTION MANTIS_save_nn_to_eeprom()")

    Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_SAVE_TO_EEPROM)
   
    Call LOG_write("Saving result: " + ToString(_MANTIS_is_nn_loaded_from_eeprom))

Return

// ==================================================================================================
Sub MANTIS_receive_nn_confirmation(confirmation_code)

    Call LOG_write("MANTIS: START FUNCTION MANTIS_receive_nn_confirmation()")
    Call LOG_write("Wait for confirmation code: " + ToString(confirmation_code))

    confirmation_received = false
    
    start_time = Timer()
    //ClearSerBuffer 1
    while (confirmation_received == false) AND (Timer() - start_time < _MANTIS_nn_report_max_wait_time_ms)    
      // Receive serial data
      
      Call RBS_commReceive()
      //Call RBS_receiveARQ()
      Call LOG_write("SER IN: " + ToString(_RBS_RAW_IN))
      _RBS_RAW_IN = ""
      
      // Check received data and proceed
      //if RBS_receiveARQ__Result == true
      if RBS_commReceive__Result == true          
         // If the NN is initialized
         if _RBS_parsed_lbl == _MANTIS_LBL_NN_REPORT && ToString(_RBS_parsed_arg_str) == confirmation_code
           confirmation_received = true
         endif
      endif
   wend
   
   Call LOG_write("Receiving result: " + ToString(confirmation_received))
   
Return confirmation_received

// ==================================================================================================
// ==================================================================================================
Sub MANTIS_receive_ready()

    // Copilot comment: This function waits for an application-level RDY frame; an RBS ARQ acknowledgment only confirms frame reception.
    // This function is to receive READY confirmation:
    // It means that the NN is not busy and is ready to receive new data or a command
    // (Not the same as RBS ARQ protocol AKN.
    // An AKN only confirms receipt of a frame, but does not confirm that the receiver is ready.

    Call LOG_write("MANTIS: START FUNCTION MANTIS_receive_ready()")
    Call LOG_write("Wait RBS handshake RDY: " + ToString(_RBS_ARG_RDY))

    _MANTIS_is_nn_ready = false
    
    start_time = Timer()
    //ClearSerBuffer 1
    while (_MANTIS_is_nn_ready == false) AND (Timer() - start_time < _MANTIS_nn_report_max_wait_time_ms)    
      // Receive serial data
      //Call RBS_commReceive()
      //Call RBS_receiveARQ()
      
      Call RBS_receiveFrame()
      Call LOG_write("SER IN: " + ToString(_RBS_RAW_IN))
      _RBS_RAW_IN = ""
      
      // Check received data and proceed
      //if RBS_receiveARQ__Result == true
      //if RBS_commReceive__Result == true
      if RBS_receiveFrame__Result == true          
         // If the NN is initialized
         //if _RBS_parsed_lbl == _MANTIS_LBL_NN_REPORT && ToString(_RBS_parsed_arg_str) == _MANTIS_ARG_NN_READY
         if _RBS_parsed_lbl == _RBS_LBL_HDS && ToString(_RBS_parsed_arg_str) == _RBS_ARG_RDY
         
           _MANTIS_is_nn_ready = true
           //ClearSerBuffer
           break
         endif
      endif
   wend
   
   Call LOG_write("Ready received: " + ToString(_MANTIS_is_nn_ready))
   
Return _MANTIS_is_nn_ready


// ==================================================================================================
Sub MANTIS_print_nn_to_serial()

    Call LOG_write("MANTIS: START FUNCTION MANTIS_print_nn_to_serial()")

    Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_PRINT_TO_SERIAL)
   
    Call LOG_write("Result: " + ToString(_MANTIS_is_nn_loaded_from_eeprom))

Return

// ==================================================================================================
Sub MANTIS_calc_nn_estimated_size_bytes()
 
   // Copilot comment: This is an estimated memory value. Actual usage can differ because of type sizes, padding, and runtime allocations.
   _MANTIS_nn_layers_cnt = MaxDim(MANTIS_NN_Definition)  // number of layers
   
   est_size = 0
   
   for i = 0 to  _MANTIS_nn_layers_cnt - 1
   
       est_size += 13                // some layer technical variables
   
       if IsNumber(MANTIS_NN_Definition[i]) == false
          MANTIS_NN_Definition[i] = 0
       endif 
   
       if i == 0      
          est_size += MANTIS_NN_Definition[i]*_MANTIS_nn_element_size         // add size of nodes of input layer
          est_size += MANTIS_NN_Definition[i]*1*_MANTIS_nn_element_size       // only one weight per node for input layer
       else
          // Copilot comment: This branch uses NN_Definition[i-1]; verify whether this is a declared alias of MANTIS_NN_Definition because a missing or mismatched variable would invalidate the estimate.
          // 2026-12-28 Fixed
          if IsNumber(MANTIS_NN_Definition[i-1]) == false
            MANTIS_NN_Definition[i-1] = 0
          endif 
          est_size += 2*_MANTIS_nn_element_size                            // some technical variables     
          est_size += MANTIS_NN_Definition[i]*_MANTIS_nn_element_size         // add size of nodes of hidden/output layer
          est_size += MANTIS_NN_Definition[i]*_MANTIS_nn_element_size         // add size of biases
          est_size += MANTIS_NN_Definition[i]*_MANTIS_nn_element_size         // add size of bias weights
          est_size += MANTIS_NN_Definition[i]*_MANTIS_nn_element_size         // add size of deltas
          est_size += MANTIS_NN_Definition[i]*MANTIS_NN_Definition[i-1]*_MANTIS_nn_element_size  // add size of input weights
       endif
   
   next

Return est_size
