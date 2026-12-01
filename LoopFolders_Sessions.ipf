#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.


Function SessAverage()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:AllDataLoco"
    String WaveNameContains1 = "ROIDataSess*"
    
 
//Loop through all data folders and save their names  
	for(i=0; i<numDataFolders; i+=1)
       String dfName = GetIndexedObjNameDFR(startingDFR, 4, i)
       
       if (strlen(dfName) == 0)
           break
       endif
       
       DFREF dfr = startingDFR:$dfName
       String path = GetDataFolder(1, dfr)
       if(strsearch(path, FolderNameContains, 0) == 0)
       	ExperimentFolders[h] = path
       	h+=1
       endif
  
	endfor
	Deletepoints h, numDataFolders-h, ExperimentFolders
	Sort/A=1 ExperimentFolders, ExperimentFolders
	
//Loop through all the data folders to gather data
	for(j=0; j<h; j+=1)
		String Folder = ExperimentFolders[j]
		DFREF testdfr = $Folder
		
		SetDataFolder Folder

//Loop through all waves
		String PreROIDataList = wavelist(WaveNameContains1, ";", "")
		String ROIDataList = SortList(PreROIDataList, ";", 16)
		Variable numWaves = ItemsInList(ROIDataList)
		
		for(k=0; k<numWaves; k+=1)
		
			String waveName1 = StringFromList(k, ROIDataList)
			String CompletePathWave = Folder + waveName1
			wave tempROI_Data = $CompletePathWave				//Wave you want to act on
			
			wave ROIDataAvgSess, ROIDataSEMSess
			///////////////////////////// Calculation on individual waves
//		//Calculate deltas and concatenate in ROIData
//			variable ColumnNum = dimsize(tempROI_Data,1)
//			InsertPoints/M=1  ColumnNum, 3, tempROI_Data
//			tempROI_Data[][ColumnNum] = tempROI_Data[p][7]-tempROI_Data[p][13] //7 13
//			tempROI_Data[][ColumnNum+1] = tempROI_Data[p][9]-tempROI_Data[p][15]//9 15
//			tempROI_Data[][ColumnNum+2] = tempROI_Data[p][12]-tempROI_Data[p][18]//12 18	
//			
//			
//			SetDimLabel 1, ColumnNum, DeltaIniAmp, tempROI_Data
//			SetDimLabel 1, ColumnNum+1, DeltaFinAmp, tempROI_Data
//			SetDimLabel 1, ColumnNum+2, DeltaAI, tempROI_Data	
			
		//Calculate Avg and SEM of the Session
			
			matrixop/o ROIDataAvgSess = (averageCols(tempROI_Data))
			matrixop/o ROIDataSEMSess = (sqrt(varCols(tempROI_Data))/sqrt(numrows(tempROI_Data)))
			
			concatenate/np=0 {ROIDataAvgSess}, ROIDataAvgSessAll
			concatenate/np=0 {ROIDataSEMSess}, ROIDataSEMSessAll
			////////////////////////////
		endfor
		////////////////////////////Calculation on all the waves in a folder
		CopyDimLabels $CompletePathWave, ROIDataAvgSessAll
		CopyDimLabels $CompletePathWave, ROIDataSEMSessAll

		
		killwaves ROIDataAvgSess, ROIDataSEMSess
		////////////////////////////
	endfor
	//////////////////////////Calculation on all the folders
	/////////////////////////
End



Function LoopDataMice()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess6"
    String WaveNameContains1 = "QA_Norx2_AvgAll*"
    
 
//Loop through all data folders and save their names  
	for(i=0; i<numDataFolders; i+=1)
       String dfName = GetIndexedObjNameDFR(startingDFR, 4, i)
       
       if (strlen(dfName) == 0)
           break
       endif
       
       DFREF dfr = startingDFR:$dfName
       String path = GetDataFolder(1, dfr)
       if(strsearch(path, FolderNameContains, 0) == 0)
       	ExperimentFolders[h] = path
       	h+=1
       endif
  
	endfor
	Deletepoints h, numDataFolders-h, ExperimentFolders
	Sort/A=1 ExperimentFolders, ExperimentFolders
	
//Loop through all the data folders to gather data
	for(j=0; j<h; j+=1)
		String Folder = ExperimentFolders[j]
		DFREF testdfr = $Folder
		
		SetDataFolder Folder

//Loop through all waves
		String PreROIDataList = wavelist(WaveNameContains1, ";", "")
		String ROIDataList = SortList(PreROIDataList, ";", 16)
		Variable numWaves = ItemsInList(ROIDataList)
		
		for(k=0; k<numWaves; k+=1)
		
			String waveName1 = StringFromList(k, ROIDataList)
			String CompletePathWave = Folder + waveName1
			wave tempQA_Avg = $CompletePathWave				//Wave you want to act on
			
			/////////////////////////////
			//Concatenate to make average of Session
			concatenate/np=1 {tempQA_Avg}, QA_Norx2_AvgAllX
			////////////////////////////
		endfor
	endfor
	////////////////////////////
	wave QA_Nor_AvgSessX, QA_Nor_SEMSessX	
	matrixop/o QA_Nor_AvgSessX = (averageCols(QA_Norx2_AvgAllX^t))^t
	matrixop/o QA_Nor_SEMSessX = (sqrt(varCols(QA_Norx2_AvgAllX^t))/sqrt(numrows(QA_Norx2_AvgAllX^t)))^t
	variable delta = dimdelta(tempQA_Avg,0)
	setscale/P x,0,delta, QA_Nor_AvgSessX
	setscale/P x,0,delta, QA_Nor_AvgSessX
	
	
	MoveWave QA_Norx2_AvgAllX, root:AllDataLoco:
	MoveWave QA_Nor_AvgSessX, root:AllDataLoco:
	MoveWave QA_Nor_SEMSessX, root:AllDataLoco:
	////////////////////////////
End