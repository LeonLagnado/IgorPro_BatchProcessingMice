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
    String FolderNameContains = "root:session6"
    String WaveNameContains1 = "QA_Norx2_AvgLoco*" //"QA_Nor_ori*"
    
 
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
	
	matrixop/o QA_Nor_AvgSess = (averageCols(QA_Norx2_AvgAll^t))^t
	matrixop/o QA_Nor_SEMSess = (sqrt(varCols(QA_Norx2_AvgAll^t))/sqrt(numrows(QA_Norx2_AvgAll^t)))^t
	variable delta = dimdelta(tempQA_Avg,0)
	setscale/P x,0,delta, QA_Nor_AvgSess
	setscale/P x,0,delta, QA_Nor_SEMSess
		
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
    String FolderNameContains = "root:Sess1M"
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


//This function searchs for waves containing a name in all the folders of an experiment.
//Then calculates the average response trial of all the waves containing a certain string


Function LoopDataMLSpikes(wave spiketics)
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:session1"
    String WaveNameContains1 = "QA_Nor_ori*"
    
 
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
	variable startROI = 0
	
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
			variable ROInum = dimsize(tempQA_Avg, 1)
			tempQA_Avg[][] = spiketics[p][q+startROI]
			
			startROI += ROINum
			
			////////////////////////////
		endfor
	endfor
		
End

//This function searchs for waves containing a name in all the folders of an experiment.
//Then calculates the average response trial of all the waves containing a certain string


Function LoopDataLoco()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:'20220530_Wendoline'"
    String WaveNameContains1 = "AreaPupil*"//"QA_Norx2_AvgLoco*"
    Make/o/N=0 MouseNum
 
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
			wave tempLoco = $CompletePathWave				//Wave you want to act on
			
			/////////////////////////////
			wave timex_ori
			wave avg_time
			FilterResponsiveROIQASD(tempLoco,timex_ori, timex_ori,avg_time,10,10, 0)
			wave AVGTrial_QA
			variable delta = dimdelta(tempLoco,0)
			setscale/P x,0,delta, AVGTrial_QA
			concatenate/np=1 {AVGTrial_QA}, Loco_all
			variable lengthMouseNum = dimsize(MouseNum,0)
			insertPoints/V=(j+1) lengthMouseNum, 1, MouseNum
			////////////////////////////
		endfor
	endfor
	
	matrixop/o Loco_AvgSess = (averageCols(Loco_All^t))^t
	matrixop/o Loco_SEMSess = (sqrt(varCols(Loco_All^t))/sqrt(numrows(Loco_All^t)))^t
	setscale/P x,0,delta, Loco_AvgSess
	setscale/P x,0,delta, Loco_SEMSess
		
	MoveWave Loco_All, root:AllDataLoco:
	MoveWave Loco_AvgSess, root:AllDataLoco:
	MoveWave Loco_SEMSess, root:AllDataLoco:
End


// This function takes a QA Wave and interpoltes each Ca wave along the time axis


Function InterpQATime(waveIn)

wave waveIn
String NameOut = NameofWave(WaveIn) + "_i"

variable InterpFactor = 4

variable nPnts = dimSize(waveIn, 0)
variable nROIs = dimSize(waveIn, 1)

Make/O/N=(InterpFactor*nPnts, nROIs) waveOut

variable i, j, k

for (i=0; i< nROIs; i+=1)
	Duplicate/O/R=[0, *][i] waveIn,  waveTemp
	Interpolate2/N=(interpFactor*nPnts)/Y=waveTempInterp waveTemp
	waveOut[][i]=waveTempInterp[p]
	
Endfor  //i

Duplicate/O waveOut, $NameOut
KillWaves waveOut, waveTemp, waveTempInterp


End

//This function searchs for waves containing a name in all the folders of an experiment.
//Then calculates the average response trial of all the waves containing a certain string

Function LoopDataPupil()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess6"
    String WaveNameContains1 = "AreaPupil*"//"QA_Norx2_AvgLoco*"
    Make/o/N=0 MouseNum
 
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
		wave Pupil_all
		killwaves Pupil_all
		
		for(k=0; k<numWaves; k+=1)
		
			String waveName1 = StringFromList(k, ROIDataList)
			String CompletePathWave = Folder + waveName1
			wave tempPupil = $CompletePathWave				//Wave you want to act on
			
			/////////////////////////////
			wave timex_ori
			wave avg_time
			wave timewave_ori
			variable timeDim = dimsize(timewave_ori,0)
			Interpolate2/T=1/N=(timeDim)/Y=tempPupil_L/FREE tempPupil
			variable delta = dimdelta(timewave_ori,0)
			setscale/P x,0,delta, tempPupil_L
			
			FilterResponsiveROIQASD(tempPupil_L,timex_ori, timex_ori,avg_time,10,10, 0)
			wave AVGTrial_QA
			setscale/P x,0,delta, AVGTrial_QA
			concatenate/np=1 {AVGTrial_QA}, Pupil_all
			variable lengthMouseNum = dimsize(MouseNum,0)
			insertPoints/V=(j+1) lengthMouseNum, 1, MouseNum
			////////////////////////////
		endfor
	
	matrixop/o Pupil_Avg = (averageCols(Pupil_All^t))^t
	matrixop/o Pupil_SEM = (sqrt(varCols(Pupil_All^t))/sqrt(numrows(Pupil_All^t)))^t
	setscale/P x,0,delta, Pupil_Avg
	setscale/P x,0,delta, Pupil_SEM
	
	concatenate/np=1 {Pupil_Avg}, PupilMice_Sess
	
	endfor
	
	matrixop/o PupilAvg_Sess = (averageCols(PupilMice_Sess^t))^t
	matrixop/o PupilSEM_Sess = (sqrt(varCols(PupilMice_Sess^t))/sqrt(numrows(PupilMice_Sess^t)))^t
	
	
		
	MoveWave PupilMice_Sess, root:AllDataLoco:
	MoveWave PupilAvg_Sess, root:AllDataLoco:
	MoveWave PupilSEM_Sess, root:AllDataLoco:
	

End