#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function searchs for waves containing a name in all the folders of an experiment.


Function LoopData()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:M"
    String WaveNameContains1 = "QA_Norx2_AvgLoco*"
    
 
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
			wave AVG_QANoLoco
			wave avg_time
			
			CalculateAmplitudeANDAI (tempQA_Avg, tempQA_Avg, avg_time)
			wave ROIDataLoco, ROIDataNoLoco
			
			killwaves ROIDataLoco, ROIDataNoLoco
			
			//Concatenate to make average of Session
			concatenate/np=1 {tempQA_Avg}, QA_Norx2_AvgAll
			////////////////////////////
		endfor
		wave QA_Norx2_AvgAll, QA_Nor_AvgSess, QA_Nor_SEMSess
		RemoveNaNsColumns(QA_Norx2_AvgAll)
		wave QANoNaNs
	
		
		matrixop/o QA_Nor_AvgSess = (averageCols(QANoNaNs^t))^t
		matrixop/o QA_Nor_SEMSess = (sqrt(varCols(QANoNaNs^t))/sqrt(numrows(QANoNaNs^t)))^t
		variable delta = dimdelta(tempQA_Avg,0)
		setscale/P x,0,delta, QA_Nor_AvgSess
		setscale/P x,0,delta, QA_Nor_AvgSess
		
		Killwaves QA_Norx2_AvgAll
		Rename QANoNaNs, QA_Norx2_AvgAll
	endfor
End
