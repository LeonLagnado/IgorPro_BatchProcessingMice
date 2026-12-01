#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function searchs for waves containing a name in all the folders of an experiment.
//Then calculates the average response trial of all the waves containing a certain string


Function LoopDataQAAvg()
    // EDIT THESE SETTINGS. A prefix selects a family of root-level folders.
    String FolderNameContains = "root:Sess6_20261106_RevOptoPV5"
    Variable ExactFolder = 0 // 1 = this folder only; 0 = folder prefix/family
    String WaveNameContains1 = "QA_Norx2_AvgLoco*" // Exact QA name or wildcard
    String CellFilter = "Pos" // "Pos", "Neg", "NS", or "All"
    Variable MLFactor = 1
    Variable OptoCondition = 1 // 1 = split Control and Opto; 0 = original responses

    DFREF originalDFR = GetDataFolderDFR()
    DFREF startingDFR = root:
    String QAPrefix = "QA_Norx2_AvgLoco"
    String folderPath, folderTarget, dfName, waveNames, qaName, suffix, respPath
    Variable i, k, c, nFolders, nCols, nRows, oldCols, delta=NaN, keepCell
    Variable samplesPerTrial=0, lastControlSample, lastSample

    if (!(cmpstr(CellFilter,"All")==0 || cmpstr(CellFilter,"Pos")==0 || cmpstr(CellFilter,"Neg")==0 || cmpstr(CellFilter,"NS")==0))
        Abort "CellFilter must be Pos, Neg, NS, or All."
    endif

    folderTarget = FolderNameContains
    if (strlen(folderTarget)>0)
        if (cmpstr(folderTarget[strlen(folderTarget)-1],":")==0)
            folderTarget = folderTarget[0,strlen(folderTarget)-2]
        endif
    endif

    Make/FREE/D/N=(0,0) pooledQA
    nFolders = CountObjectsDFR(startingDFR,4)
    Make/FREE/T/N=(nFolders) folders
    Variable nSelected=0

    for (i=0; i<nFolders; i+=1)
        dfName = GetIndexedObjNameDFR(startingDFR,4,i)
        DFREF candidateDFR = startingDFR:$dfName
        folderPath = GetDataFolder(1,candidateDFR)
        if ((ExactFolder && cmpstr(folderPath,folderTarget+":")==0) || (!ExactFolder && strsearch(folderPath,folderTarget,0)==0))
            folders[nSelected]=folderPath
            nSelected+=1
        endif
    endfor
    Redimension/N=(nSelected) folders
    Sort/A=1 folders,folders

    for (i=0; i<nSelected; i+=1)
        folderPath=folders[i]
        SetDataFolder $folderPath
        waveNames=SortList(WaveList(WaveNameContains1,";",""),";",16)

        for (k=0; k<ItemsInList(waveNames); k+=1)
            qaName=StringFromList(k,waveNames)
            Wave/Z sourceQA=$qaName
            if (!WaveExists(sourceQA))
                continue
            endif
            if (WaveDims(sourceQA)!=2)
                SetDataFolder originalDFR
                Abort "Expected a time-by-ROI matrix: "+folderPath+qaName
            endif

            nCols=DimSize(sourceQA,1)
            // All bypasses the responsivity requirement.
            if (cmpstr(CellFilter,"All")!=0)
                if (strsearch(qaName,QAPrefix,0)!=0 || strlen(qaName)<=strlen(QAPrefix))
                    SetDataFolder originalDFR
                    Abort "Cannot extract responsivity suffix from "+qaName
                endif
                suffix=qaName[strlen(QAPrefix),inf]
                respPath=folderPath+"Responsivity_ori"+suffix
                Wave/T/Z responsivity=$respPath
                if (!WaveExists(responsivity))
                    SetDataFolder originalDFR
                    Abort "Missing text wave: "+respPath
                endif
                if (WaveDims(responsivity)!=1 || numpnts(responsivity)!=nCols)
                    SetDataFolder originalDFR
                    Abort "Responsivity length must match QA columns: "+respPath
                endif
            endif

            Duplicate/FREE sourceQA, workQA
            // Legacy alignment correction, without changing the source wave.
            if (DimSize(workQA,0)==365)
                Duplicate/FREE/R=[183][0,*] workQA, previousRow
                InsertPoints 183,1,workQA
                workQA[183][]=previousRow[0][q]
            endif

            nRows=DimSize(workQA,0)
            for (c=0; c<nCols; c+=1)
                keepCell=1
                if (cmpstr(CellFilter,"All")!=0)
                    keepCell=(cmpstr(responsivity[c],CellFilter)==0)
                endif
                if (!keepCell)
                    continue
                endif

                oldCols=DimSize(pooledQA,1)
                if (oldCols==0)
                    delta=DimDelta(sourceQA,0)
                elseif (DimSize(pooledQA,0)!=nRows || abs(DimDelta(sourceQA,0)-delta)>1e-9*max(1,abs(delta)))
                    SetDataFolder originalDFR
                    Abort "Selected QA waves have incompatible time dimensions/scales."
                endif
                Redimension/N=(nRows,oldCols+1) pooledQA
                pooledQA[][oldCols]=workQA[p][c]
            endfor
        endfor
    endfor

    SetDataFolder originalDFR
    if (DimSize(pooledQA,1)==0)
        Abort "No cells matched. Existing outputs were left unchanged."
    endif

    RemoveNaNsColumns(pooledQA)
    if (DimSize(pooledQA,1)==0)
        Abort "No cells remain after removing NaN columns. Existing outputs were left unchanged."
    endif

    if (OptoCondition)
        nRows=DimSize(pooledQA,0)
        if (nRows<2 || mod(nRows,2)!=0)
            Abort "Expected equal Control and Opto halves. Existing outputs were left unchanged."
        endif
        samplesPerTrial=nRows/2
        lastControlSample=samplesPerTrial-1
        lastSample=nRows-1
    endif

    // Save the original concatenated outputs.
    NewDataFolder/O root:AllDataLoco
    Duplicate/O pooledQA, root:AllDataLoco:QA_Norx2_AvgAll
    Wave pooledOut=root:AllDataLoco:QA_Norx2_AvgAll

    MatrixOp/O root:AllDataLoco:QA_Nor_AvgSess = (averageCols(pooledOut^t))^t
    MatrixOp/O root:AllDataLoco:QA_Nor_SEMSess = (sqrt(varCols(pooledOut^t))/sqrt(numrows(pooledOut^t)))^t
    Wave avgOut=root:AllDataLoco:QA_Nor_AvgSess
    Wave semOut=root:AllDataLoco:QA_Nor_SEMSess
    SetScale/P x,0,delta,avgOut,semOut

    pooledOut*=MLFactor
    avgOut*=MLFactor
    semOut*=MLFactor

    if (OptoCondition)
        // First half = Control; second half = Opto. Same cells in both.
        Duplicate/O/R=[0,lastControlSample][0,*] pooledOut, root:AllDataLoco:QA_Norx2_AvgAll_Control
        Duplicate/O/R=[samplesPerTrial,lastSample][0,*] pooledOut, root:AllDataLoco:QA_Norx2_AvgAll_Opto

        Duplicate/O/R=[0,lastControlSample] avgOut, root:AllDataLoco:QA_Nor_AvgSess_Control
        Duplicate/O/R=[samplesPerTrial,lastSample] avgOut, root:AllDataLoco:QA_Nor_AvgSess_Opto
        Duplicate/O/R=[0,lastControlSample] semOut, root:AllDataLoco:QA_Nor_SEMSess_Control
        Duplicate/O/R=[samplesPerTrial,lastSample] semOut, root:AllDataLoco:QA_Nor_SEMSess_Opto

        // Reset both time axes to zero so the trials can be overlaid.
        SetScale/P x,0,delta,root:AllDataLoco:QA_Norx2_AvgAll_Control,root:AllDataLoco:QA_Norx2_AvgAll_Opto
        SetScale/P x,0,delta,root:AllDataLoco:QA_Nor_AvgSess_Control,root:AllDataLoco:QA_Nor_AvgSess_Opto
        SetScale/P x,0,delta,root:AllDataLoco:QA_Nor_SEMSess_Control,root:AllDataLoco:QA_Nor_SEMSess_Opto
    endif

    Print "LoopDataQAAvg: "+CellFilter+", "+num2str(DimSize(pooledOut,1))+" cells pooled."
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
    String FolderNameContains = "root:session5"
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
    String FolderNameContains = "root:session1_mouse_4360"
    String WaveNameContains1 = "AreaPupil"//"QA_Norx2_AvgLoco*"
    String WaveNameContains2 = "timex_ori"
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
			String PathWavetimex = Folder + WaveNameContains2
			wave tempPupil = $CompletePathWave				//Wave you want to act on
			wave timex = $PathWavetimex
			
			/////////////////////////////
			wave avg_time
			wave timewave_ori
			variable timeDim = dimsize(timewave_ori,0)
			Interpolate2/T=1/N=(timeDim)/Y=tempPupil_L/FREE tempPupil
			variable delta = dimdelta(timewave_ori,0)
			setscale/P x,0,delta, tempPupil_L
			
			FilterResponsiveROIQASD(tempPupil_L,timex, timex,avg_time,10,10, 0)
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
	
	
		
	//MoveWave PupilMice_Sess, root:AllDataLoco:
	//MoveWave PupilAvg_Sess, root:AllDataLoco:
	//MoveWave PupilSEM_Sess, root:AllDataLoco:
	

End

Function LoopDataPupilLoco()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k, l
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:Sess1_K20231009_SST"
    String WaveNameContains1 = "AreaPupil"//"QA_Norx2_AvgLoco*"
    String StringtimexL0 = "timex_L0O0_*"
    String StringtimexL1 = "timex_L1O0_*"

 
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
		wave avg_time
		wave timewave_ori
		//NoLoco
		String PreROIDataListL0 = wavelist(StringtimexL0, ";", "")
		String ROIDataListL0 = SortList(PreROIDataListL0, ";", 16)
		Variable numWavesL0 = ItemsInList(ROIDataListL0)
	
		
		for(k=0; k<numWavesL0; k+=1)
		
			String StringWaveL0 = StringFromList(k, ROIDataListL0)
			Variable NumberPosition =  strlen(StringWaveL0)
			string NumberFOV = StringWaveL0[NumberPosition-1]
			String PupilPathWaveL0 = Folder + WaveNameContains1 + NumberFOV
			String TimexPathWaveL0 = Folder + StringWaveL0
			wave tempPupil = $PupilPathWaveL0				//Wave you want to act on
			wave timexL0 = $TimexPathWaveL0
			
			/////////////////////////////
			variable timeDim = dimsize(timewave_ori,0)
			variable PupilDimL0 = dimsize(tempPupil,0)
			if(PupilDimL0 > timeDim || PupilDimL0 < timeDim)
				Interpolate2/T=1/N=(timeDim)/Y=tempPupil_L/FREE tempPupil
				variable delta = dimdelta(timewave_ori,0)
				setscale/P x,0,delta, tempPupil_L
			elseif(PupilDimL0 == timeDim)
				duplicate/o tempPupil, tempPupil_L
			endif
			
			FilterResponsiveROIQASD(tempPupil_L,timexL0, timexL0,avg_time,10,10, 0)
			wave AVGTrial_QA
			setscale/P x,0,delta, AVGTrial_QA
			
			String NewName = "Pupil_Avg" + "_NoLoco" + NumberFOV
			rename AVGTrial_QA, $NewName
			
			////////////////////////////
			
		endfor
		
		//Loco
		String PreROIDataListL1 = wavelist(StringtimexL1, ";", "")
		String ROIDataListL1 = SortList(PreROIDataListL1, ";", 16)
		Variable numWavesL1 = ItemsInList(ROIDataListL1)
		
		for(l=0; l<numWavesL1; l+=1)
		
			String StringWaveL1 = StringFromList(l, ROIDataListL1)
			variable NumberPosition2 =  strlen(StringWaveL1)
			string NumberFOV2 = StringWaveL1[NumberPosition2-1]
			String PupilPathWaveL1 = Folder + WaveNameContains1 + NumberFOV2
			String TimexPathWaveL1 = Folder + StringWaveL1
			wave tempPupilL1 = $PupilPathWaveL1			//Wave you want to act on
			wave timexL1 = $TimexPathWaveL1
			
			/////////////////////////////
			variable timeDimL1 = dimsize(timewave_ori,0)
			variable PupilDimL1 = dimsize(tempPupilL1,0)
			if(PupilDimL1 > timeDiml1 || PupilDimL1 < timeDiml1)
				Interpolate2/T=1/N=(timeDimL1)/Y=tempPupil_L1/FREE tempPupilL1
				delta = dimdelta(timewave_ori,0)
				setscale/P x,0,delta, tempPupil_L1
			elseif(PupilDimL1 == timeDiml1)
				duplicate/o tempPupilL1, tempPupil_L1
			endif
			
			FilterResponsiveROIQASD(tempPupil_L1,timexL1, timexL1,avg_time,10,10, 0)
			wave AVGTrial_QA
			setscale/P x,0,delta, AVGTrial_QA
			
			String NewName2 = "Pupil_Avg" + "_Loco" + NumberFOV2
			rename AVGTrial_QA, $NewName2
	
		endfor
		wave tempQA
		killwaves tempQA
	endfor

End

Function LoopDataPupilReward()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k, l
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:session1_mouse_4360"
    String WaveNameContains1 = "AreaPupil"//"QA_Norx2_AvgLoco*"
    String StringtimexL0 = "timex_ori*"

 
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
		wave avg_time
		//NoLoco
		String PreROIDataListL0 = wavelist(StringtimexL0, ";", "")
		String ROIDataListL0 = SortList(PreROIDataListL0, ";", 16)
		Variable numWavesL0 = ItemsInList(ROIDataListL0)
	
		
		for(k=0; k<numWavesL0; k+=1)
		
			String StringWaveL0 = StringFromList(k, ROIDataListL0)
			Variable NumberPosition =  strlen(StringWaveL0)
			string NumberFOV = StringWaveL0[NumberPosition-1]
			String PupilPathWaveL0 = Folder + WaveNameContains1 + NumberFOV
			String TimexPathWaveL0 = Folder + StringWaveL0
			String timewave_String = "timewave_ori" + NumberFOV
			wave tempPupil = $PupilPathWaveL0				//Wave you want to act on
			wave timexL0 = $TimexPathWaveL0
			wave timewave = $timewave_String
			
			/////////////////////////////
			variable timeDim = dimsize(timewave,0)
			variable PupilDimL0 = dimsize(tempPupil,0)
			if(PupilDimL0 > timeDim)
				Interpolate2/T=1/N=(timeDim)/Y=tempPupil_L/FREE tempPupil
				variable delta = dimdelta(timewave,0)
				setscale/P x,0,delta, tempPupil_L
			elseif(PupilDimL0 == timeDim)
				duplicate/o tempPupil, tempPupil_L
			endif
			
			FilterResponsiveROIQASD(tempPupil_L,timexL0, timexL0,avg_time,10,10, 0)
			wave AVGTrial_QA
			setscale/P x,0,delta, AVGTrial_QA
			
			String NewName = "Pupil_Avg" + NumberFOV
			rename AVGTrial_QA, $NewName
			
			////////////////////////////
			
		endfor
		
	endfor

End