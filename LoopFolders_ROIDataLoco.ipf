#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function search for waves containing a name in all the folders of an experiment.
//Then it finds ROIDataLoco files with Amp and AI and concatenates them.
//Filter can change: now is size 20 and contrast 1, and only no NaNs.
//It also process in batch all the folders with AnalysisVIPFlip() function.
//Output: Concatenated wave named after the filters used.
			//Average Loco of No Opto bit.


Function GatherROIData()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
    String FolderNameContains = "root:E"
    String WaveNameContains1 = "ROIData_oriLoco"
    Variable FilterSize = 20, FilterContrast = 1, FilterLED = 4, FilterDate = date2secs(2020,02,06)
    Variable ColumnSize = 3, ColumnContrast = 4, ColumnLED = 2
    
 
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
	make/o/n=(0) AvgAINoOpto
	make/o/n=(0) AvgAIOpto
	make/o/n=(0) AvgIniAmpNoOpto
	make/o/n=(0) AvgIniAmpOpto
	make/o/n=(0) AvgFinAmpNoOpto
	make/o/n=(0) AvgFinAmpOpto
	
	
//Loop through all the data folders to gather data
	for(j=0; j<h; j+=1)
		String Folder = ExperimentFolders[j]
		DFREF testdfr = $Folder
		
		SetDataFolder Folder
		//AnalysisVIPFlip()
		SetDataFolder root:
		
		Variable numWaves = CountObjectsDFR(testdfr, 1)
		Variable/g Year = str2num(Folder[6,9]), Month = str2num(Folder[10,11]), Day = str2num(Folder[12,13])
		
		make/free/n=(0,3)	DateWave ={{Year},{Month},{Day}}
		make/free/n=(0) NumberOriLoco
		
		//Loop through all waves
		Variable Ori=0
		for(k=0; k<numWaves; k+=1)
			String waveName1 = GetIndexedObjNameDFR(testdfr, 1, k)
		//Find ROIData and gather all the data
		if(strsearch(waveName1, WaveNameContains1, 0) == 0)
			String CompletePathWave = Folder + waveName1
			wave tempROIData = $CompletePathWave
			make/free/n=(0) tempOriAINoOpto
			make/free/n=(0) tempOriAIOpto
			make/free/n=(0) tempOriIniAmpOpto
			make/free/n=(0) tempOriIniAmpNoOpto
			make/free/n=(0) tempOriFinAmpOpto
			make/free/n=(0) tempOriFinAmpNoOpto
			Variable Size = tempROIData[0][ColumnSize]
			Variable Contrast = tempROIData[0][ColumnContrast]
			Variable LED = tempROIData[0][ColumnLED]
			
			if( Size == FilterSize && Contrast == FilterContrast && LED >= FilterLED)			//Filter
				variable l
				variable ROIDataSize = dimsize(tempROIData,0)
				
				//Loop through all rows
				for(l=0; l<ROIDataSize; l+=1)
					
					Variable AINoOpto = tempROIData[l][14]
					Variable AIOpto = tempROIData[l][9]
					Variable IniAmpNoOpto = tempROIData[l][10]
					Variable IniAmpOpto = tempROIData[l][5]
					Variable FinAmpNoOpto = tempROIData[l][12]
					Variable FinAmpOpto = tempROIData[l][7]
					
					
					if(numtype(AINoOpto)!=2)
						duplicate/free/r=(l)() tempROIData, tempROI
						//Change date in seconds to separate year month and day
						Deletepoints/M=1 0, 1, tempROI
						InsertPoints/M=1 0, 3, tempROI
						tempROI[0][0] =Year
						tempROI[0][1] =Month
						tempROI[0][2] =Day
						//
						concatenate/np=0 {tempROI}, FilteredROIData
						concatenate/np=0 {DateWave}, DateWaveConc
						
						Redimension/N=(dimsize(tempOriAINoOpto, 0)+1) tempOriAINoOpto
						tempOriAINoOpto[dimsize(tempOriAINoOpto,0)-1] = AINoOpto
						Redimension/N=(dimsize(tempOriAIOpto, 0)+1) tempOriAIOpto
						tempOriAIOpto[dimsize(tempOriAIOpto,0)-1] = AIOpto
						
						Redimension/N=(dimsize(tempOriIniAmpNoOpto, 0)+1) tempOriIniAmpNoOpto
						tempOriIniAmpNoOpto[dimsize(tempOriIniAmpNoOpto,0)-1] = IniAmpNoOpto
						Redimension/N=(dimsize(tempOriIniAmpOpto, 0)+1) tempOriIniAmpOpto
						tempOriIniAmpOpto[dimsize(tempOriIniAmpOpto,0)-1] = IniAmpOpto
						
						Redimension/N=(dimsize(tempOriFinAmpNoOpto, 0)+1) tempOriFinAmpNoOpto
						tempOriFinAmpNoOpto[dimsize(tempOriFinAmpNoOpto,0)-1] = AINoOpto
						Redimension/N=(dimsize(tempOriFinAmpOpto, 0)+1) tempOriFinAmpOpto
						tempOriFinAmpOpto[dimsize(tempOriFinAmpOpto,0)-1] = FinAmpOpto
					endif
				endfor
			
		//Gather numbers of Oris and Variables
			variable NumOri =str2num(waveName1[strlen(WaveNameContains1),strlen(WaveName1)-1])
			Redimension/N=(dimsize(NumberOriLoco, 0)+1) NumberOriLoco
			NumberOriLoco[dimsize(NumberOriLoco,0)-1] = NumOri
			Variable AINoOptoAvg = mean(tempOriAINoOpto)
			Redimension/N=(dimsize(AvgAINoOpto, 0)+1) AvgAINoOpto
			AvgAINoOpto[dimsize(AvgAINoOpto,0)-1] = AINoOptoAvg
			
			Variable AIOptoAvg = mean(tempOriAIOpto)
			Redimension/N=(dimsize(AvgAIOpto, 0)+1) AvgAIOpto
			AvgAIOpto[dimsize(AvgAIOpto,0)-1] = AIOptoAvg
			
			Variable IniAmpNoOptoAvg = mean(tempOriIniAmpNoOpto)
			Redimension/N=(dimsize(AvgIniAmpNoOpto, 0)+1) AvgIniAmpNoOpto
			AvgIniAmpNoOpto[dimsize(AvgIniAmpNoOpto,0)-1] = IniAmpNoOptoAvg
			
			Variable IniAmpOptoAvg = mean(tempOriIniAmpOpto)
			Redimension/N=(dimsize(AvgIniAmpOpto, 0)+1) AvgIniAmpOpto
			AvgIniAmpOpto[dimsize(AvgIniAmpOpto,0)-1] = IniAmpOptoAvg
			
			Variable FinAmpNoOptoAvg = mean(tempOriFinAmpNoOpto)
			Redimension/N=(dimsize(AvgFinAmpNoOpto, 0)+1) AvgFinAmpNoOpto
			AvgFinAmpNoOpto[dimsize(AvgFinAmpNoOpto,0)-1] = FinAmpNoOptoAvg
			
			Variable FinAmpOptoAvg = mean(tempOriFinAmpOpto)
			Redimension/N=(dimsize(AvgFinAmpOpto, 0)+1) AvgFinAmpOpto
			AvgFinAmpOpto[dimsize(AvgFinAmpOpto,0)-1] = FinAmpOptoAvg
			
			
			endif																										//Filter
		endif
		

		endfor
		
		//Calculate locomotion average and get timex
		variable m
		for(m=0; m<dimsize(NumberOriLoco,0); m+=1)
			Variable numOri2 = NumberOriLoco[m]
			String LocoString = Folder + "Loco_ori" + num2str(numOri2)
			String TimexPath = Folder + "Timex_Loco" + num2str(numOri2)
			wave tempLoco = $LocoString
			wave tempTimex = $TimexPath
			variable n
			
			for(n=0; n<dimsize(tempTimex,0); n+=2)
				duplicate/free/R=(tempTimex[n], tempTimex[n+1]) tempLoco, trialLoco
				concatenate/free/np=0 {trialLoco}, AlltrialLoco
			endfor
			wavestats/q AlltrialLoco
			make/free/n=(1,2) , tempLocoData ={{Year},{Month},{Day},{numOri2}, {V_avg}}
			Concatenate/np=0 {tempLocoData}, LocoData
			
		endfor
	endfor
	
//Save in a new folder and name file


	if(DataFolderExists("root:AllDataLoco") == 0)
		NewDataFolder root:AllDataLoco
	endif
	MoveWave FilteredROIData, root:AllDataLoco:
	MoveWave LocoData, root:AllDataLoco:
	MoveWave AvgAIOpto, root:AllDataLoco:
	MoveWave AvgAINoOpto, root:AllDataLoco:
	MoveWave AvgIniAmpNoOpto, root:AllDataLoco:
	MoveWave AvgIniAmpOpto, root:AllDataLoco:
	MoveWave AvgFinAmpNoOpto, root:AllDataLoco:
	MoveWave AvgFinAmpOpto, root:AllDataLoco:
	String FileName = "Size" + num2str(FilterSize) + "Contrast" + num2str(FilterContrast)
	Rename root:AllDataLoco:FilteredROIData, $Filename
	killvariables Day, Month, Year
End
