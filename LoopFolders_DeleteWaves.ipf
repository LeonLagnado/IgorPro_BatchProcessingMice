#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function searchs for waves containing a name in all the folders of an experiment.


Function LoopDataDelete()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess6"
    String WNameC1 = "ExpConditions"
    String WNameC2 = "Loco_ori*"
    String WNameC3 = "QA_Nor_ori*"
    String WNameC4 = "ROIMask_ori*"
    String WNameC5 = "timewave_ori*"
    String WNameC6 = "timex_ori*"
    String WNameC7 = "trimQA_Nor_ori*"
 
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
		
		SetDataFolder Folder
//Delete all variables in this folder
		KillVariables/A
		
		//Loop through all waves
		String PreROIDataList = wavelist("*", ";", "")
		String ROIDataList = SortList(PreROIDataList, ";", 16)
		Variable numWaves = ItemsInList(ROIDataList)
		
		for(k=0; k<numWaves; k+=1)
		
			String waveName1 = StringFromList(k, ROIDataList)
			String CompletePathWave = Folder + waveName1
			wave tempQA_Avg = $CompletePathWave				//Wave you want to act on
			
			///////////////////////////// Calculation on individual waves
			if(stringmatch(waveName1, WNameC1)== 0 && stringmatch(waveName1, WNameC2)==0 && stringmatch(waveName1, WNameC3)==0 && stringmatch(waveName1, WNameC4)==0 && stringmatch(waveName1, WNameC5)==0 && stringmatch(waveName1, WNameC6)==0 && stringmatch(waveName1, WNameC7)==0)
				
				Killwaves tempQA_Avg
				
			endif
			////////////////////////////
		endfor
		////////////////////////////Calculation on all the waves in a folder

		////////////////////////////
	endfor
	//////////////////////////Calculation on all the folders
	/////////////////////////
End
