// MANTIS (Master And Slave Tiny Intelligent System)
// Master side
// Copilot comment: This program coordinates the master workflow, serial protocol, logging, data exchange, and cross-validation.
//
// Version 02 - 2026-10-16
// - Cross validation added
//
// Version 01 - 2026-10-10
// - Basic version


// ==================================================================================================
// INCLUDE
#include "LOGGING_01.BAS"   // Logging purposes
#include "GENERAL_02.BAS"   // date string, functions for coordinate system and vector transformations
#include "RBSERIAL_02.BAS"  // serial ARQ protocol
#include "MANTIS_PROTOCOL.BAS"   // Functions to communicate with Node over RBSERIAL lib protocol 

// ==================================================================================================
// LOGGING
TMR_PROG_START = Timer()                    // Log timer
LOG_WRITE_FLAG = true                       // write log flag

Call GEN_makeDateTimeString()
strDateTime = GEN_makeDateTimeString__Result    // DateTime string to label log filename

LOG_FN = "Logs and outputs\" + strDateTime + " - " + "LOG.txt"    // log file name
LOG_FH = Filecreate(LOG_FN)                 // log file handler 

// ==================================================================================================
// Reporting
NN_REPORT_FN = "Logs and outputs\" + strDateTime + " - " + "NN_REPORT.txt"    // log file name
NN_REPORT_FH = FileCreate(NN_REPORT_FN)
FileClose(NN_REPORT_FH)                // Create and close file

// ==================================================================================================
// SERIAL
UART_FLAG_CONNECTED = 0
UART_BAUD_RATE = br115200
// ==================================================================================================


// ==================================================================================================
// DATA
// Default values (may be updated by user via GUI or automatically)
data_file_name = "Plane text datasets\Iris_shuffled_subset_numeric_class_030_rows.data"
data_file_separator = ";"
raw_data_rows_cnt = 150
raw_data_cols_cnt = 5
target_cols_cnt = 1
feature_cols_cnt = raw_data_cols_cnt - target_cols_cnt
meta_data_cols_cnt = 2
meta_data_items_total_cnt =  target_cols_cnt + feature_cols_cnt
meta_data_items_sent_cnt = 0
cursor_i = 0
cursor_j = 0
is_data_loaded = false


// Misc
empty_str = "          "


// ==================================================================================================
// ==================================================================================================
MainProgramm:
    
  // "Libraries"
  gosub Init_lib_RBS             // Init communication protocol variables (from #include "RBSERIAL_02.BAS")
  gosub Init_lib_GEN             // Init general library (from #include "GENERAL_02.BAS")
  gosub Init_lib_Mantis_Protocol      // Init lib for connections with NN
    
  // Terminal screen
  Call InitGUI()               // Place GUI elements

  // event handlers
  OnError eHandler                // error handler
  onbutton bHandler               // GUI button pressed interrupt
  OnAbort abortHandler            // on abort handler
  OnEdit edtHandler


  Call MANTIS_calc_nn_estimated_size_bytes()
  _MANTIS_nn_estimated_size_bytes = MANTIS_calc_nn_estimated_size_bytes__Result

  Call UpdateSCR()
  
  // main loop
  FSM_run = true
  while FSM_run
    
    // Always check whether the NN is ready
    //Call MANTIS_receive_ready()
    Call UpdateSCR()

  wend
  
  FileClose(_LOG_FH) // Close LOG file 
  //SetCommPort 0      // Close serial connection    

END
// ==================================================================================================
// ==================================================================================================
Sub InitGUI()

    // GUI UART related
    addbutton "Connect to UART",10,10               // Click on this button to connect to Uart
    SerPorts vs_PortsList                           // List of available COM ports
    addlistbox "COMList", 130,10, 100, vs_PortsList // Select COM port to connect here
    
    xyText 470,10, "NN busy/ready"
    
    Line 10,45,550,45,2,black
    
    // Data file
    addbutton "Select data file",10,55 
        
    AddEdit "Cols cnt" ,10,85
    IntegerEdit "Cols cnt",true
    SetEdit "Cols cnt",_raw_data_cols_cnt
    xyText 120,85, "Number of data columns"
    
    AddEdit "Delimiter",10,115
    SetEdit "Delimiter", _data_file_separator
    xyText 120,115, "separator/delimiter"
    
    AddEdit "Target columns",10,145
    SetEdit "Target columns","4"
    xyText 120,145, "indeces of target columns (start with 0), separate with comma"
    
    addbutton "Load data",40,175
    
    Line 10,205,550,205,2,black  
    
    AddEdit "Neural Net", 10, 215 
    SetEdit "Neural Net",_MANTIS_nn_definition_str           
    xyText 120,215, "NN Layers, separate number of nodes with comma"
    
    addbutton "Init New NN",40,245
    addbutton "Load NN from EEPROM",40,270
    addbutton "Send Metadata to NN",40,295
    
    Line 10,330,550,330,2,black   
    
    AddEdit "Num of Epochs", 10, 335
    IntegerEdit "Num of Epochs",true 
    SetEdit "Num of Epochs",_MANTIS_epochs_cnt           
    xyText 120,335, "Number of Epochs"
    
    AddEdit "Crossval k", 300, 335
    IntegerEdit "Crossval k",true 
    SetEdit "Crossval k",_MANTIS_crossval_k           
    xyText 405,335, "Number of crossval subsets"    
    
    AddEdit "Num of Training Cycles", 10, 365
    IntegerEdit "Num of Training Cycles",true  
    SetEdit "Num of Training Cycles","1"           
    xyText 120,365, "Number of training cycles (trainigs per data row)"
    
    addbutton "Train",40,395
    addbutton "Save NN to EEPROM",40,425
    addbutton "Print NN to Serial", 250, 425
    
    Line 10,455,550,455,2,black 
    
    addbutton "Test",40,460
    
    Line 10,495,550,495,2,black 
    
    xyText 10,520, "(1)Connect to serial -> (2)Load training data -> (3)Initialize NN ->"
    xyText 10,540, "->(4)Load NN (optional) -> (5)Send metadata to NN -> (5)Train NN ->"
    xyText 10,560, "->(6)Save NN (optional) -> (7)Load test data -> (8)Test NN ->" 
    xyText 10,580, "->(9)Check Report and Log files" 
       
return

// ==================================================================================================
Sub UpdateSCR()

    // INDICATOR - UART connection status        
    if(_UART_FLAG_CONNECTED==0)
        Circle 240,10,260,30,,Red
    else
        Circle 240,10,260,30,,Green
    endif
    
    // INDICATOR - NN is ready (not busy)       
    if(_MANTIS_is_nn_ready==0)
        Circle 440,10,460,30,,Red
    else
        Circle 440,10,460,30,,Green
    endif    

    // INDICATOR - Data loaded   
    if(_is_data_loaded == false)
        Circle 10,175,30,195,,Red
    else
        Circle 10,175,30,195,,Green
    endif    
    
    // INDICATOR - NN initialized     
    if(_MANTIS_is_nn_initialized == false)
        Circle 10,245,30,265,,Red
    else
        Circle 10,245,30,265,,Green
    endif
    
    // INDICATOR - NN Loaded from eeprom   
    if(_MANTIS_is_nn_loaded_from_eeprom == false)
        Circle 10,270,30,290,,Red
    else
        Circle 10,270,30,290,,Green
    endif
    
    // INDICATOR - Metadata sent   
    if(_MANTIS_is_metadata_sent_to_nn == false)
        Circle 10,295,30,315,,Red
    else
        Circle 10,295,30,315,,Green
    endif

    // INDICATOR - NN Trained     
    if(_MANTIS_is_training_finished == false)
        Circle 10,395,30,415,,Red
    else
        Circle 10,395,30,415,,Green
    endif  
    
    // INDICATOR - NN saved to eeprom    
    if(_MANTIS_is_nn_saved_to_eeprom == false)
        Circle 10,425,30,445,,Red
    else
        Circle 10,425,30,445,,Green
    endif  
    
    // INDICATOR - NN saved to eeprom    
    if(_MANTIS_is_nn_printed_to_serial == false)
        Circle 220,425,240,445,,Red
    else
        Circle 220,425,240,445,,Green
    endif   
    
    // INDICATOR - NN Test finished   
    if(_MANTIS_is_test_finished == false)
        Circle 10,460,30,480,,Red
    else
        Circle 10,460,30,480,,Green
    endif        

    xyText 120,55, "Selected: " + ToString(_data_file_name)
    
    xyText 120,175, "Total trainings: " + _empty_str
    xyText 120,175, "Rows: " + ToString(_raw_data_rows_cnt) + "; Features: " + ToString(_feature_cols_cnt)+ "; Targets: " + ToString(_target_cols_cnt) + ";  "
    
    
    xyText 120,245, "Estimated NN size, bytes: " + _empty_str
    xyText 120,245, "Estimated NN size, bytes: " + ToString(_MANTIS_nn_estimated_size_bytes)
    
    md_sent_percent = 100*_meta_data_items_sent_cnt/_meta_data_items_total_cnt
    xyText 200,295, "Metadata items sent: " + ToString(_meta_data_items_sent_cnt) + " of " + ToString(_meta_data_items_total_cnt) + " (" +  ToString(md_sent_percent) + "%)"

    if _MANTIS_trainings_total == 0 then _MANTIS_trainings_total = 1
    trn_percent = 100*_MANTIS_trainings_counter/_MANTIS_trainings_total
    xyText 120,395, "Training: " + ToString(_MANTIS_trainings_counter) + " of " + ToString(_MANTIS_trainings_total) + " (" +  ToString(trn_percent) + "%)" 
    
    if _MANTIS_tests_total == 0 then _MANTIS_tests_total = 1
    tst_percent = 100*_MANTIS_tests_counter/_MANTIS_tests_total
    xyText 120,460, "Test: " + ToString(_MANTIS_tests_counter) + " of " + ToString(_MANTIS_tests_total) + " (" +  ToString(tst_percent) + "%)" 
    // Status
    //xyText 10,450, "Data File: " + ToString(_data_file_name)
    //xyText 10,470, "Num of rows: " + ToString(_raw_data_rows_cnt)
    //xyText 10,490, "Num of cols: " + ToString(_raw_data_cols_cnt)
    //xyText 10,510, "Separator: " + ToString(_data_file_separator)
    //xyText 10,530, "Num of target cols: " + ToString(_target_cols_cnt)
    //xyText 10,550, "Num of features: " + ToString(_feature_cols_cnt)
    

Return

// ==================================================================================================
Sub connectToUART(portNo,baudRate)
 
    // Last update: 2025-06-10, 13:20
    //
    // Connect to COM port
    //
    // Arguments:
    // - portNo - integer, COM port number
    // - baudRate - baud rate
    // Return:
    // - 0 if unsuccessful, 1 if successful
    //
    // Calls/depends on these functions/global variables
    // UART_FLAG_CONNECTED
    // LOG_write()
        
    if IsNumber(portNo)

         if _UART_FLAG_CONNECTED == 0
            
            setcommport portNo,baudRate,8,pNone,sbOne,fcNone
            //SetTimeOut _RBS_SER_TIMEOUT
            
            ClearSerBuffer 1
            ClearSerBuffer 2
         
            _UART_FLAG_CONNECTED = 1
            SetButtonCaption "Connect to UART", "Disconnect"
            Call LOG_write("Connected to UART")
         else
            setcommport 0
            _UART_FLAG_CONNECTED = 0
            SetButtonCaption "Connect to UART", "Connect to UART"
            Call LOG_write("Disconnected from UART")

         endif
    else
    
        setcommport 0
        _UART_FLAG_CONNECTED = 0
        Call LOG_write("Wrong port number")    
    endif
    
Return


// ==================================================================================================
eHandler:

    GetError vn_ErrNo, vs_ErrMessage, vn_LineNo

    if vn_ErrNo == 79   // OBSTACLE COLLISION
        Call LOG_write("ERROR #" + ToString(vn_ErrNo))
        Call LOG_write("ERROR MSG:" + ToString(vs_ErrMessage))
    elseif vn_ErrNo == 93  // SERIAL
        UART_FLAG_CONNECTED = 0
        ErrMsg("No serial connection","Error",MB_ERROR)    
    else
        WriteScr  _strDateTime + " - " + "SCR_ERROR.bmp"
        ErrMsg("ERROR #" + ToString(vn_ErrNo) + " " + ToString(vs_ErrMessage) + " Line#" + ToString(vn_LineNo))        
        Terminate
    endif

    OnError eHandler

Return


// ==================================================================================================
abortHandler:


    //Call LOG_write("FSTART: abortHandler()")
    
    WriteScr "Logs and outputs\" + _strDateTime + " - " + "SCR_ABORT.bmp"            
    FileClose(_LOG_FH) // Close LOG file
    SetCommPort 0      // Close serial connection  
            
    Terminate          // Terminate program
         
    OnAbort abortHandler

Return
// ==================================================================================================
bHandler:

    
    //Call LOG_write("Button has been pressed")
    //Call LOG_write("FSTART: bHandler()")

    lb = LastButton()   //must be done at least once before returning
    
    //Call LOG_write("Last button code = " + ToString(lb))
    
    // Connect to com port selected in drop box
    if lb ==  "Connect to UART"
        comPortNo = GetListBoxText("COMList")
        Call connectToUART(ToNumber(comPortNo),_UART_BAUD_RATE)
        delay(300)
    endif
    
    if lb == "Select data file"
        _data_file_name = FilePrompt(1)
        _is_data_loaded = false
        Call UpdateSCR() 
    endif
    
    if lb == "Load data"
       // upd arrays and related vars 
       Call init_data_arrays()
       
    endif
    
    // proceed only if connection established
    if _UART_FLAG_CONNECTED
        
        if lb == "Init New NN"
             Call MANTIS_receive_ready()
             if _MANTIS_is_nn_ready == true
                _MANTIS_is_nn_initialized = false
                Call UpdateSCR()
                Call MANTIS_init_nn()
                Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_INITIALIZED)
                _MANTIS_is_nn_initialized = MANTIS_receive_nn_confirmation__Result
             endif
        endif
        
        if lb == "Train"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true
              _MANTIS_trainings_counter = 0
              _MANTIS_is_training_finished = false
              Call UpdateSCR()
              //Call nn_train()
              Call nn_train_crossval()
           endif  
        endif
        
        if lb == "Test"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true
              _MANTIS_tests_total = raw_data_rows_cnt
              _MANTIS_tests_counter = 0
              _MANTIS_is_test_finished = false
              Call UpdateSCR()
              Call nn_test()
           endif   
        endif
        
        if lb == "Load NN from EEPROM"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true
              _MANTIS_is_nn_loaded_from_eeprom = false
              Call UpdateSCR()
              Call MANTIS_load_nn_from_eeprom()
              Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_INITIALIZED)
              _MANTIS_is_nn_loaded_from_eeprom = MANTIS_receive_nn_confirmation__Result 
           endif
        endif
        
        if lb == "Save NN to EEPROM"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true
              _MANTIS_is_nn_saved_to_eeprom = false
              Call UpdateSCR()
              Call MANTIS_save_nn_to_eeprom()
              Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_SAVED)
              _MANTIS_is_nn_saved_to_eeprom = MANTIS_receive_nn_confirmation__Result 
           endif
        endif
        
        if lb == "Send Metadata to NN"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true
              _meta_data_items_sent_cnt = 0
              _MANTIS_is_metadata_sent_to_nn = false
              Call UpdateSCR()
              Call serial_send_features_metadata()
              Call serial_send_targets_metadata()
              Call MANTIS_receive_ready()
              _MANTIS_is_metadata_sent_to_nn = true
              Call UpdateSCR()
           endif
        endif
        
        if lb == "Print NN to Serial"
           Call MANTIS_receive_ready()
           if _MANTIS_is_nn_ready == true        
              _MANTIS_is_nn_printed_to_serial = false
              Call MANTIS_print_nn_to_serial()
              Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_PROC_FINISHED)
              _MANTIS_is_nn_printed_to_serial = MANTIS_receive_nn_confirmation__Result
           endif
        endif
               
    // end if "connected to UART"        
    endif
                          
    onbutton bHandler

Return

// ==================================================================================================
edtHandler:

   le = lastedit()
   
   edited_txt = GetEdit(le)
   
   if le == "Cols cnt"
      _raw_data_cols_cnt = ToNumber(edited_txt)
   elseif le == "Delimiter"
      _data_file_separator = edited_txt
   elseif le == "Target columns"
      mFromString Indeces_Of_Target_Cols, edited_txt,","
      _target_cols_cnt = MaxDim(Indeces_Of_Target_Cols)
      _feature_cols_cnt = _raw_data_cols_cnt - _target_cols_cnt
   elseif le == "Neural Net"
      mFromString MANTIS_NN_Definition, GetEdit("Neural Net") ,","  // upd NN definition
      Call MANTIS_calc_nn_estimated_size_bytes() 
      _MANTIS_nn_estimated_size_bytes = MANTIS_calc_nn_estimated_size_bytes__Result
   elseif le == "Num of Epochs"
      _MANTIS_epochs_cnt = ToNumber(GetEdit("Num of Epochs"))
      if IsNumber(_MANTIS_epochs_cnt)
         test_subset_size = Round(_raw_data_rows_cnt/_MANTIS_crossval_k)    
         _MANTIS_trainings_total = _MANTIS_epochs_cnt*_MANTIS_training_cycles_cnt*(_raw_data_rows_cnt - test_subset_size)
         _MANTIS_tests_total = _MANTIS_epochs_cnt*test_subset_size
      endif
   elseif le == "Num of Training Cycles"
      _MANTIS_training_cycles_cnt = ToNumber(GetEdit("Num of Training Cycles"))
      if IsNumber(_MANTIS_training_cycles_cnt)
         test_subset_size = Round(_raw_data_rows_cnt/_MANTIS_crossval_k)    
         _MANTIS_trainings_total = _MANTIS_epochs_cnt*_MANTIS_training_cycles_cnt*(_raw_data_rows_cnt - test_subset_size)
         _MANTIS_tests_total = _MANTIS_epochs_cnt*test_subset_size
      endif       
   elseif le == "Crossval k"
      _MANTIS_crossval_k = ToNumber(GetEdit("Crossval k"))
      if IsNumber(_MANTIS_crossval_k)
         test_subset_size = Round(_raw_data_rows_cnt/_MANTIS_crossval_k)    
         _MANTIS_trainings_total = _MANTIS_epochs_cnt*_MANTIS_training_cycles_cnt*(_raw_data_rows_cnt - test_subset_size)
         _MANTIS_tests_total = _MANTIS_epochs_cnt*test_subset_size
      else
         test_subset_size = _raw_data_rows_cnt   
         _MANTIS_trainings_total = _MANTIS_epochs_cnt*_MANTIS_training_cycles_cnt*(_raw_data_rows_cnt - test_subset_size)
         _MANTIS_tests_total = _MANTIS_epochs_cnt*test_subset_size                 
      endif       
   else   
   endif

   OnEdit edtHandler

Return

// ==================================================================================================
Sub init_data_arrays()

   Call LOG_write("MAIN: START FUNCTION init_data_arrays()")

   // Read plane text into array (each elemrnt = text row)
   mTextFR Raw_Text_Data, _data_file_name
   _raw_data_rows_cnt = MaxDim(Raw_Text_Data) //- 1  // update number of data rows
   Call LOG_write("Data file: " + ToString(_data_file_name))
   Call LOG_write("Loaded into Raw_Text_Data array, total rows: " + ToString(_raw_data_rows_cnt))
   
   // Define metadata array (to store min and max values for each column)
   Dim Meta_Data[_raw_data_cols_cnt,_meta_data_cols_cnt]
   
   // Create array with indeces of traget columns (target columns listed in the EditBox)
   mFromString Indeces_Of_Target_Cols, GetEdit("Target columns"),","   
   _target_cols_cnt = MaxDim(Indeces_Of_Target_Cols)  // number of target columns
   _feature_cols_cnt = _raw_data_cols_cnt - _target_cols_cnt // number of features columns
   _meta_data_items_total_cnt = _target_cols_cnt + _feature_cols_cnt
   Call LOG_write("Indeces of taret columns: " + ToString(GetEdit("Target columns")))
   Call LOG_write("Number of features: " + ToString(_feature_cols_cnt))
   Call LOG_write("Number of targets: " + ToString(_target_cols_cnt))

   // Define array for parced raw data
   Dim Raw_Data[_raw_data_rows_cnt,_raw_data_cols_cnt]
   Call LOG_write("Empty array for raw data Raw_Data[" + ToString(_raw_data_rows_cnt) + "," + ToString(_raw_data_cols_cnt) + "] - Created")
   
   // Define aux array to temporary store column data
   Dim Raw_Data_Tmp_Column[_raw_data_rows_cnt,1]
   Call LOG_write("Temporary array for calculations Raw_Data_Tmp_Column[" + ToString(_raw_data_rows_cnt) + "," + ToString(1) + "] - Created")
   
   // Array for features
   Dim Features[_raw_data_rows_cnt,_feature_cols_cnt]
   Call LOG_write("Empty array Features[" + ToString(_raw_data_rows_cnt) + "," + ToString(_feature_cols_cnt) + "] - Created")
   Dim Features_Metadata[_feature_cols_cnt, _meta_data_cols_cnt]
   Call LOG_write("Empty array Features_Metadata[" + ToString(_feature_cols_cnt) + "," + ToString(_meta_data_cols_cnt) + "] - Created")
   
   // Array for targets
   Dim Targets[_raw_data_rows_cnt,_target_cols_cnt]
   Call LOG_write("Empty array Targets[" + ToString(_raw_data_rows_cnt) + "," + ToString(_target_cols_cnt) + "] - Created")
   Dim Targets_Metadata[_target_cols_cnt, _meta_data_cols_cnt]
   Call LOG_write("Empty array Targets_Metadata[" + ToString(_target_cols_cnt) + "," + ToString(_meta_data_cols_cnt) + "] - Created")
 
   // Array for predictions
   // Managed and updated by NN via serial
   // becsuse of this it is defined in MANTIS_PROTOCOL.BAS

                    
   // Populate arrays
   Call populate_raw_data_array()   
   Call write_raw_data_array_to_log()  
   Call populate_meta_data_array()  
   Call write_meta_data_array_to_log()
   Call populate_features_and_targets_arrays()
   Call write_features_array_to_log()
   Call write_targets_array_to_log()
   Call populate_features_and_targets_metadata()
   Call write_features_meta_data_array_to_log()
   Call write_targets_meta_data_array_to_log()
   
   _is_data_loaded = true

Return



// ==================================================================================================
Sub populate_raw_data_array()

  Call LOG_write("MAIN: START FUNCTION populate_raw_data_array()")

  for i = 0 to _raw_data_rows_cnt - 1
  
     tmp_str = Raw_Text_Data[i,0]
     
     For j = 0 to _raw_data_cols_cnt - 1
     
         tmp_val = Extract(tmp_str,_data_file_separator,j+1)
         Raw_Data[i,j] = ToNumber(tmp_val)      

     next
  next    

Return

// ==================================================================================================
Sub check_is_target_idx(test_idx)
  
  is_target_idx = false
  
  for i = 0 to _target_cols_cnt - 1
  
      if Indeces_Of_Target_Cols[i] == test_idx
         is_target_idx = true
      endif
  
  next 


Return is_target_idx

// ==================================================================================================
Sub populate_features_and_targets_arrays()
  
  Call LOG_write("MAIN: START FUNCTION populate_features_and_targets_arrays()")
  ftr_col_idx = 0
  tgt_col_idx = 0

  // loop raw data rows
  for i = 0 to _raw_data_rows_cnt - 1
    // Loop raw data columns
    for j = 0 to _raw_data_cols_cnt - 1
    
        // Check whether the current column is a target column
        Call check_is_target_idx(j)
        
        if check_is_target_idx__Result == true
           // if yes - save value to target array and update column index in targets array
           Targets[i,tgt_col_idx] = Raw_Data[i,j]
           tgt_col_idx++
        else
           // if yes - save value to features array and update column index in features array
           Features[i,ftr_col_idx] = Raw_Data[i,j]
           ftr_col_idx++
        endif 
    
    next
  
    // Reset column indexes of target and feature arrays for the next row
    ftr_col_idx = 0
    tgt_col_idx = 0
      
  next


Return

// ==================================================================================================
Sub populate_meta_data_array()

  Call LOG_write("MAIN: START FUNCTION populate_meta_data_array()")
  // For wach column
  for j = 0 to _raw_data_cols_cnt - 1
      
      // Copy column values to temporary column
      For i = 0 to _raw_data_rows_cnt - 1
         tmp_var = Raw_Data[i,j]
         
         Raw_Data_Tmp_Column[i,0] = ToNumber(tmp_var, 0)
                  
      next
      
      //Call write_tmp_column_array_to_log()
      
      Call find_tmp_column_min_val()
      Call find_tmp_column_max_val()
      
     
      // Save min and max values to Meta_Data array 
      Meta_Data[j,0] = find_tmp_column_min_val__Result 
      Meta_Data[j,1] = find_tmp_column_max_val__Result          
  next    

Return

// ==================================================================================================
Sub populate_features_and_targets_metadata()

  Call LOG_write("MAIN: START FUNCTION populate_features_and_targets_metadata()")
  // Features metadata
  // For wach column
  for j = 0 to _feature_cols_cnt - 1
      
      // Copy column values to temporary column
      For i = 0 to _raw_data_rows_cnt - 1
         tmp_var = Features[i,j]
         
         Raw_Data_Tmp_Column[i,0] = ToNumber(tmp_var, 0)
                  
      next
      
      //Call write_tmp_column_array_to_log()
      
      Call find_tmp_column_min_val()
      Call find_tmp_column_max_val()
      
     
      // Save min and max values to Meta_Data array 
      Features_Metadata[j,0] = find_tmp_column_min_val__Result 
      Features_Metadata[j,1] = find_tmp_column_max_val__Result          
  next 

  // Targets metadata
  // For wach column
  for j = 0 to _target_cols_cnt - 1
      
      // Copy column values to temporary column
      For i = 0 to _raw_data_rows_cnt - 1
         tmp_var = Targets[i,j]
         
         Raw_Data_Tmp_Column[i,0] = ToNumber(tmp_var, 0)
                  
      next
      
      //Call write_tmp_column_array_to_log()
      
      Call find_tmp_column_min_val()
      Call find_tmp_column_max_val()
      
     
      // Save min and max values to Meta_Data array 
      Targets_Metadata[j,0] = find_tmp_column_min_val__Result 
      Targets_Metadata[j,1] = find_tmp_column_max_val__Result          
  next 

Return

// ==================================================================================================
Sub write_raw_data_array_to_log()

  Call LOG_write("===Raw Data Array===")
  
  tmp_row = ""
    
  for i = 0 to _raw_data_rows_cnt - 1
     For j = 0 to _raw_data_cols_cnt - 1   

         tmp_row += ToString(Raw_Data[i,j])
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next
  
Return

// ==================================================================================================
Sub write_features_array_to_log()

  Call LOG_write("===Features Array===")
  
  tmp_row = ""
  
  for i = 0 to _raw_data_rows_cnt - 1
     For j = 0 to _feature_cols_cnt - 1   

         tmp_row += ToString(Features[i,j])
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next  

Return


// ==================================================================================================
Sub write_targets_array_to_log()

  Call LOG_write("===Targets Array===")
  
  tmp_row = ""
  
  for i = 0 to _raw_data_rows_cnt - 1
     For j = 0 to _target_cols_cnt - 1   

         tmp_row += ToString(Targets[i,j])
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next  

Return

// ==================================================================================================
Sub write_meta_data_array_to_log()
     

  Call LOG_write("===Meta Data Array===")

  
  tmp_row = ""
    
  for i = 0 to _raw_data_cols_cnt - 1
     For j = 0 to _meta_data_cols_cnt - 1   

         tmp_row += ToString(Meta_Data[i,j]) 
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next
  
Return

// ==================================================================================================
Sub write_tmp_column_array_to_log()

  Call LOG_write("===TMP Column===")
  
  tmp_row = ""
  
  for i = 0 to _raw_data_rows_cnt - 1
      tmp_row += ToString(Raw_Data_Tmp_Column[i,0]) 
      tmp_row += ";"
      Call LOG_write(tmp_row) 
      tmp_row = ""  
  next     
Return

// ==================================================================================================
Sub find_tmp_column_min_val()

  tmp_min = Raw_Data_Tmp_Column[0,0]

  for i = 0 to _raw_data_rows_cnt - 1
      if Raw_Data_Tmp_Column[i,0] < tmp_min
         tmp_min = Raw_Data_Tmp_Column[i,0]    
      endif
  next  

Return tmp_min

// ==================================================================================================
Sub find_tmp_column_max_val()

  tmp_max = Raw_Data_Tmp_Column[0,0]

  for i = 0 to _raw_data_rows_cnt - 1
      if Raw_Data_Tmp_Column[i,0] > tmp_max
         tmp_max = Raw_Data_Tmp_Column[i,0]    
      endif
  next  

Return tmp_max

// ==================================================================================================
Sub write_features_meta_data_array_to_log()
     

  Call LOG_write("===Features Meta Data Array===")

  
  tmp_row = ""
    
  for i = 0 to _feature_cols_cnt - 1
     For j = 0 to _meta_data_cols_cnt - 1   

         tmp_row += ToString(Features_Metadata[i,j]) 
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next
  
Return

// ==================================================================================================
Sub write_targets_meta_data_array_to_log()
     

  Call LOG_write("===Targets Meta Data Array===")

  
  tmp_row = ""
    
  for i = 0 to _target_cols_cnt - 1
     For j = 0 to _meta_data_cols_cnt - 1   

         tmp_row += ToString(Targets_Metadata[i,j]) 
         tmp_row += ";"   
     next
     Call LOG_write(tmp_row)
     tmp_row = ""
  next
  
Return



// ==================================================================================================
Sub serial_send_features_row(row_idx)
    Call LOG_write("MAIN: START FUNCTION serial_send_features_row()")
    Call LOG_write("Sending features row " + ToString(row_idx) + " to NN")
    
    features_max_idx = _feature_cols_cnt - 1

    x = 0 // Data to send

    // For each NN input
    for input_idx = 0 to _MANTIS_nn_inputs_cnt - 1
      // Check whether the NN input index exceeds the number of given features
      if input_idx <= features_max_idx
        // If all is OK
        x = Features[row_idx, input_idx]
        Call LOG_write("Sending Features[" + ToString(row_idx) + "," + ToString(input_idx) + "] = " + ToString(x) + " to NN input idx " + ToString(input_idx))                
      else
        // if there is not enough features - send 0
        x = 0
        Call LOG_write("No given feature for NN input idx " + ToString(input_idx) + " sending 0")
      endif
      
      
      Call MANTIS_send_data_value_to_nn(0,input_idx,x,_MANTIS_LBL_ARR_FEATURES) // cursor_i = 0. because only one row to be sent
      //Call MANTIS_receive_ready()   // ANALYSIS : NECESSARY (AFTER send data) 
    next

Return


// ==================================================================================================
Sub serial_send_targets_row(row_idx)

    Call LOG_write("MAIN: START FUNCTION serial_send_targets_row()")
    Call LOG_write("Sending targets row " + ToString(row_idx) + " to NN")
    
    targets_max_idx = _target_cols_cnt - 1
    
    x = 0  // Data to send

    for output_idx = 0 to _MANTIS_nn_outputs_cnt - 1
      // Check whether the NN target index exceeds the number of given targets
      if output_idx <= targets_max_idx
        // If all is OK
        x = Targets[row_idx, output_idx]
        Call LOG_write("Sending Targets[" + ToString(row_idx) + "," + ToString(output_idx) + "] = " + ToString(x) + " to NN output idx " + ToString(output_idx))
      else
        x = 0
        Call LOG_write("No given target for NN output idx " + ToString(output_idx) + " sending 0")
      endif
      
      
      Call MANTIS_send_data_value_to_nn(0,output_idx,x,_MANTIS_LBL_ARR_TARGETS)  // cursor_i = 0. because only one row to be sent
      //Call MANTIS_receive_ready()   // ANALYSIS : NECESSARY (AFTER send data) 
    next

Return

// ==================================================================================================
Sub nn_train_row(row_idx)

    Call LOG_write("Row Idx: " + ToString(row_idx))
        
    Call serial_send_features_row(row_idx)
    Call serial_send_targets_row(row_idx)
            
    for training_cycle_idx = 0 to _MANTIS_training_cycles_cnt - 1
        Call LOG_write("Trainig cycle Idx: " + ToString(training_cycle_idx))
                

        //Call MANTIS_receive_ready()      // ANALYSIS : DONT NEED
        Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_TRAIN)                
        Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_PROC_FINISHED)
                 
        _MANTIS_trainings_counter++
    Next
            
    Call MANTIS_receive_ready()
            
    Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_RETURN_PREDICTIONS)                     
    Call MANTIS_receive_prediction()
            
    
            
    Call UpdateSCR()
Return

// ==================================================================================================
Sub nn_train()

    Call LOG_write("MAIN: START FUNCTION train_nn()")

    for epoch_idx = 0 to _MANTIS_epochs_cnt - 1
    
        Call LOG_write("Epoch No: " + ToString(epoch_idx))
    
        for row_idx = 0 to _raw_data_rows_cnt - 1
        
            Call nn_train_row(row_idx)
            Call save_nn_report_to_file(epoch_idx,row_idx, "Train")
            
                
        next
    next
    
    _MANTIS_is_training_finished = true

Return

// ==================================================================================================
Sub nn_train_crossval()

    Call LOG_write("MAIN: START FUNCTION nn_train_crossval()")

    test_subset_size = Round(_raw_data_rows_cnt/_MANTIS_crossval_k)
    test_subset_counter = 0
    
    _MANTIS_trainings_total = _MANTIS_epochs_cnt*_MANTIS_training_cycles_cnt*(_raw_data_rows_cnt - test_subset_size)
    _MANTIS_tests_total = (_MANTIS_epochs_cnt + 1)*test_subset_size   // +1 for "dumb" test on untrained NN
    
    // Test on untrained NN (just to have starting zero point for learning curves)
    test_subset_idx_first = 0
    test_subset_idx_last = test_subset_size - 1
                                
    for row_idx = 0 to _raw_data_rows_cnt - 1
        
        Call LOG_write("Row Idx: " + ToString(row_idx))
            
        if ((row_idx >= test_subset_idx_first) AND (row_idx <= test_subset_idx_last))         
               
           Call nn_test_row(row_idx)
     
           // Epoch index = -1 is used to distinguish
           Call save_nn_report_to_file(-1,row_idx, "Test")
        endif
                                        
    next

    for epoch_idx = 0 to _MANTIS_epochs_cnt - 1
    
        // Define indeces of test subset
        test_subset_idx_first = test_subset_counter*test_subset_size
        test_subset_idx_last = test_subset_idx_first + (test_subset_size - 1)
        
        // Train all rows except rows in test subset
        Call LOG_write("Epoch No: " + ToString(epoch_idx))
    
        for row_idx = 0 to _raw_data_rows_cnt - 1
        
            Call LOG_write("Row Idx: " + ToString(row_idx))
            
            if NOT ((row_idx >= test_subset_idx_first) AND (row_idx <= test_subset_idx_last))         
               
               Call nn_train_row(row_idx)
               Call save_nn_report_to_file(epoch_idx,row_idx, "Train")
            endif
                
        next 
        
        // Test all rows in test subset                              
        for row_idx = 0 to _raw_data_rows_cnt - 1
        
            Call LOG_write("Row Idx: " + ToString(row_idx))
            
            if ((row_idx >= test_subset_idx_first) AND (row_idx <= test_subset_idx_last))         
               
               Call nn_test_row(row_idx)
               Call save_nn_report_to_file(epoch_idx,row_idx, "Test")
            endif
                                        
        next 
                
        // Update or reset test subsets counter
        test_subset_counter++
        if test_subset_counter >= _MANTIS_crossval_k
           test_subset_counter = 0
        endif 
        
    Next
    
    _MANTIS_is_training_finished = true


Return

// ==================================================================================================
Sub nn_test_row(row_idx)
        
        Call serial_send_features_row(row_idx)
        //Call serial_send_targets_row(row_idx)            
        Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_PREDICT)
        Call MANTIS_receive_nn_confirmation(_MANTIS_ARG_NN_PROC_FINISHED) 
        
        Call MANTIS_receive_ready()
                              

        Call MANTIS_send_command_to_nn(_MANTIS_ARG_NN_RETURN_PREDICTIONS)
        Call MANTIS_receive_prediction()
        
        
        
        
        _MANTIS_tests_counter++
        
        Call UpdateSCR()

Return

// ==================================================================================================
Sub nn_test()

    Call LOG_write("MAIN: START FUNCTION make_prediction()")
    
    for row_idx = 0 to _raw_data_rows_cnt - 1
        
        Call LOG_write("Row Idx: " + ToString(row_idx))
        
        Call nn_test_row(row_idx)
        Call save_nn_report_to_file(0,row_idx, "Test")

        
        //Call MANTIS_receive_ready()  // ANALYSIS : DONT NEED
    next
    
    _MANTIS_is_test_finished = true

Return

// ==================================================================================================
Sub save_nn_report_to_file(epoch_idx, row_idx, comment_str) 

  Call LOG_write("MAIN: START FUNCTION save_nn_report_to_file()")

  str_to_save = ""
  str_to_save += ToString(comment_str) + ";"
  str_to_save += ToString(epoch_idx) + ";"
  str_to_save += ToString(row_idx) + ";"
  
  // Features
  for col_idx = 0 to _feature_cols_cnt - 1
      str_to_save += ToString(Features[row_idx, col_idx]) + ";"   
  next          

  // Targets
  for col_idx = 0 to _target_cols_cnt - 1
      str_to_save += ToString(Targets[row_idx, col_idx]) + ";"  
  next
  
  // MANTIS_Predictions
  for col_idx = 0 to MaxDim(MANTIS_Predictions,2) - 1
      str_to_save += ToString(MANTIS_Predictions[0,col_idx]) + ";"  
  next
  
  // End of string
  str_to_save += CrLf()
  
  h = FileOpen(_NN_REPORT_FN,fo_ReadWrite)
  
  if h != -1
     FileSeek(h,fo_End,0)   // move cursor to the end of file
     is_eof = FileEnd(h)    // true if the cursor is at the end of the file
  
     if is_eof == true
        FileWrite(h,str_to_save)
     endif
  endif
  
  FileClose(h)
                                                      
Return

// ==================================================================================================
Sub serial_send_features_metadata()

    Call LOG_write("MAIN: START FUNCTION serial_send_features_metadata()")
    
    x = 0 // Data to send
    
    features_metadata_max_row_idx = _feature_cols_cnt - 1
    
    // The number of feature metadata rows equals the number of NN inputs
    for i = 0 to _MANTIS_nn_inputs_cnt - 1
    
        for j = 0 to _meta_data_cols_cnt - 1
            // Check whether the NN input index exceeds the number of given features
            if i <= features_metadata_max_row_idx
                x = Features_Metadata[i,j]
                Call LOG_write("Sending Features_Metadata[" + ToString(i) + "," + ToString(j) + "] = " + ToString(x) + " to NN features metadata")
            else
                x = 0
                Call LOG_write("No given metadata for NN feature idx " + ToString(i) + " sending 0")
            endif
            
            Call MANTIS_send_data_value_to_nn(i,j,x,_MANTIS_LBL_ARR_FEATURES_METADATA)
            //Call MANTIS_receive_ready()        
        next
        _meta_data_items_sent_cnt++
        Call UpdateSCR()         
    next

Return

// ==================================================================================================
Sub serial_send_targets_metadata()

    Call LOG_write("MAIN: START FUNCTION serial_send_targets_metadata()")
    
    x = 0 // Data to send
    
    targets_metadata_max_row_idx = _target_cols_cnt - 1
    
    // num of rows for targets metadata = num NN outputs
    for i = 0 to _MANTIS_nn_outputs_cnt - 1
            
        for j = 0 to _meta_data_cols_cnt - 1
            // Check whether the NN output index exceeds the number of given targets
            if i <= targets_metadata_max_row_idx 
                x = Targets_Metadata[i,j]
                Call LOG_write("Sending Targets_Metadata[" + ToString(i) + "," + ToString(j) + "] = " + ToString(x) + " to NN targets metadata")
            else
                x = 0
                Call LOG_write("No given metadata for NN target idx " + ToString(i) + " sending 0")
            endif
            
            Call MANTIS_send_data_value_to_nn(i,j,x,_MANTIS_LBL_ARR_TARGETS_METADATA)
            Call MANTIS_receive_ready()   // ANALYSIS :??? NECESSARY ? (SAME IS COMMENTED if sed features metadata())
     
        next
        
        _meta_data_items_sent_cnt++
        Call UpdateSCR()   
        
    next

Return



