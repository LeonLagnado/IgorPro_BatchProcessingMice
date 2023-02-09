#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function searchs for waves containing a name in all the folders of an experiment.
//Then calculates the average response trial of all the waves containing a certain string


Function LoopDataQAAvg()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess6"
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
			variable QAAvg_length = dimsize(tempQA_Avg,0)
			
			if (QAAvg_length == 365)
				duplicate/free/o/r=[183][] tempQA_Avg, previousrow
				InsertPoints 183,1, tempQA_Avg
				tempQA_Avg[183][] = previousrow[0][q]
				
			endif
			//Concatenate to make average of Session
			concatenate/np=1 {tempQA_Avg}, QA_Norx2_AvgAll
			////////////////////////////
		endfor
	endfor
		RemoveNaNsColumns(QA_Norx2_AvgAll)
		wave QANoNaNs
	
	matrixop/o QA_Nor_AvgSess = (averageCols(QANoNaNs^t))^t
	matrixop/o QA_Nor_SEMSess = (sqrt(varCols(QANoNaNs^t))/sqrt(numrows(QANoNaNs^t)))^t
	variable delta = dimdelta(tempQA_Avg,0)
	setscale/P x,0,delta, QA_Nor_AvgSess
	setscale/P x,0,delta, QA_Nor_AvgSess
		
	Killwaves QA_Norx2_AvgAll
	Rename QANoNaNs, QA_Norx2_AvgAll
	MoveWave QA_Norx2_AvgAll, root:AllDataLoco:
	MoveWave QA_Nor_AvgSess, root:AllDataLoco:
	MoveWave QA_Nor_SEMSess, root:AllDataLoco:
End


//This function searchs for waves containing a name in all the folders of an experiment.
//Then quantifies the number of responsive cells per FOV.


Function LoopDataResponsive()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess6"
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
	//////////////
	make/o/N=(0) NumRespFOV
	/////////////
		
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
			variable ROInum = dimsize(tempQA_Avg,1)
			MatrixOp/o AvgColQA = (averageCols(tempQA_Avg))^t
			variable l
			variable NumResp = 0
			for(l=0;l<ROInum;l+=1)
				variable thisROI = AvgColQA[l]
				variable IsNan = numtype(thisROI)
				if(IsNan == 0)
					NumResp += 1
				endif
			endfor
			Redimension/N=(dimsize(NumRespFOV, 0)+1) NumRespFOV
			NumRespFOV[dimsize(NumRespFOV,0)-1] = NumResp	
			////////////////////////////
		endfor
		killwaves AvgColQA
	endfor
	
	MoveWave NumRespFOV, root:AllDataLoco:
	SetDataFolder root:AllDataLoco:
	wavestats/q NumRespFOV
	make/o/n=(1,2) tempAvgResp ={{V_avg}, {V_sem}}
	concatenate/np=0 {tempAvgResp}, NumRespSess
	setdimlabel 1,0,AvgResp,NumRespSess
	setdimLabel 1,1,SEM,NumRespSess
	
End
