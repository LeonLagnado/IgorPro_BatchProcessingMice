#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function searchs for waves containing a name in all the folders of an experiment.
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
	String FolderNameContains = "root:session1"
    String WaveNameContains1 = "ROIData_oriLoco*"
    Variable FilterSize = 20, FilterContrast = 1, FilterLED = 0, FilterDate = date2secs(2020,02,06)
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
	
//Loop through all the data folders to gather data
	for(j=0; j<h; j+=1)
		String Folder = ExperimentFolders[j]
		variable Mouse = j+1
		DFREF testdfr = $Folder
		
		SetDataFolder Folder
		//AnalysisHabituation()//AnalysisSSTChr() //AnalysisHabituation()
		
		//Gather speed
		Variable strDa = strlen(Folder)
		make/free/n=(0) NumberOriLoco
		
		//Gather Z position
		String ZposString = Folder + "X_Z"
		//wave Zpos = $ZposString
		
		
		//Loop through all waves
		String PreROIDataList = wavelist(WaveNameContains1, ";", "")
		String ROIDataList = SortList(PreROIDataList, ";", 16)
		Variable numWaves = ItemsInList(ROIDataList)
		for(k=0; k<numWaves; k+=1)
			String waveName1 = StringFromList(k, ROIDataList)
			variable FOV = k+1
		//Find ROIData and gather all the data
			String CompletePathWave = Folder + waveName1
			wave tempROIData = $CompletePathWave
			Variable Size = tempROIData[0][ColumnSize]
			Variable Contrast = tempROIData[0][ColumnContrast]
			Variable LED = tempROIData[0][ColumnLED]
		//Z position
			variable NumOri =str2num(waveName1[strlen(WaveNameContains1)-1,strlen(WaveName1)-1])
			//variable thisZpos = Zpos[NumOri-1]
			
			//if(Size == FilterSize && Contrast >= FilterContrast)								//Filter
				variable l
				variable ROIDataSize = dimsize(tempROIData,0)
				
				//Loop through all rows
				for(l=0; l<ROIDataSize; l+=1)
				
					Variable AINoOpto = tempROIData[l][14]
					
					if(numtype(AINoOpto)!=2)
						duplicate/free/r=(l)() tempROIData, tempROI
						//Change date in seconds to separate year month and day
						variable Speed = tempROI[0][0]
						Deletepoints/M=1 0, 1, tempROI
						InsertPoints/M=1 0, 3, tempROI
						variable nFOV= tempROI[0][3]
						tempROI[0][0] = Mouse
						tempROI[0][1] = 0
						tempROI[0][2] = Speed
						tempROI[0][3] = Mouse*100 + nFOV
						

						concatenate/np=0 {tempROI}, FilteredROIData
						
					endif
				endfor
				
			
		//Gather numbers of Oris and AI No Opto
			Redimension/N=(dimsize(NumberOriLoco, 0)+1) NumberOriLoco
			NumberOriLoco[dimsize(NumberOriLoco,0)-1] = NumOri
			
			
			//endif																										//Filter
		

		endfor
	
	endfor
	
	
//Save in a new folder and name file
	SetDimLabel 1, 0, Mouse, FilteredROIData
	SetDimLabel 1, 1, Z, FilteredROIData
	SetDimLabel 1, 2, Speed, FilteredROIData
	SetDimLabel 1, 3, FOV, FilteredROIData

	if(DataFolderExists("root:AllDataLoco") == 0)
		NewDataFolder root:AllDataLoco
	endif
	MoveWave FilteredROIData, root:AllDataLoco:
	String FileName = "ROIDataSess"
	Rename root:AllDataLoco:FilteredROIData, $Filename
	SetDataFolder root:
End



Function GatherROIDataSpeed()
    DFREF startingDFR = root:
    
    Variable level = 1
    Variable i, h=0, j, k
    Variable numDataFolders = CountObjectsDFR(startingDFR, 4)
    make/free/t/n=(numDataFolders) ExperimentFolders
    
//Name of folders and waves you want to find
	String FolderNameContains = "root:Sess1"
    String WaveNameContains1 = "ROIData_Speed*"
    
 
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
		variable Mouse = j+1
		DFREF testdfr = $Folder
		
		SetDataFolder Folder
		//AnalysisHabituation()
		
		
		//Loop through all waves
		String PreROIDataList = wavelist(WaveNameContains1, ";", "")
		String ROIDataList = SortList(PreROIDataList, ";", 16)
		Variable numWaves = ItemsInList(ROIDataList)
		for(k=0; k<numWaves; k+=1)
			String waveName1 = StringFromList(k, ROIDataList)
			variable FOV = k+1
		//Find ROIData and gather all the data
			String CompletePathWave = Folder + waveName1
			wave tempROIData = $CompletePathWave
			
				variable l
				variable ROIDataSize = dimsize(tempROIData,0)
				
				//Loop through all rows
				for(l=0; l<ROIDataSize; l+=1)
				
					Variable AINoOpto = tempROIData[l][14]
					
					if(numtype(AINoOpto)!=2)
						duplicate/free/r=(l)() tempROIData, tempROI
						
						concatenate/np=0 {tempROI}, FilteredROIData
						
					endif
				endfor
		endfor
	
	endfor
	
	


	if(DataFolderExists("root:AllDataLoco") == 0)
		NewDataFolder root:AllDataLoco
	endif
	MoveWave FilteredROIData, root:AllDataLoco:
	String FileName = "ROIDataSess"
	Rename root:AllDataLoco:FilteredROIData, $Filename
	SetDataFolder root:
End


Function GatherROIData_Pos()

    // SETTINGS
    String folderPrefix = "root:Sess6"
    Variable runAnalysis = 1
    String roiPrefix = "ROIData_oriLoco"
    String outputFolder = "root:AllDataLoco"
    String outputPath = outputFolder + ":ROIDataSess"

    String oldDF = GetDataFolder(1)
    DFREF startingDFR = root:
    Variable numFolders = CountObjectsDFR(startingDFR, 4)
    Make/FREE/T/N=(numFolders) experimentFolders

    Variable i, j, k, l, h=0, nGathered=0
    Variable oriNumber, speed
    String dfName, folderPath, waveName, oriText, dataList

    // Find session folders, following the original prefix selection.
    for(i=0; i<numFolders; i+=1)
        dfName = GetIndexedObjNameDFR(startingDFR, 4, i)
        DFREF dfr = startingDFR:$dfName
        folderPath = GetDataFolder(1, dfr)

        if(strsearch(folderPath, folderPrefix, 0)==0)
            experimentFolders[h] = folderPath
            h+=1
        endif
    endfor

    Redimension/N=(h) experimentFolders
    Sort/A=1 experimentFolders, experimentFolders

    if(h==0)
        Print "No folders matched " + folderPrefix
        return -1
    endif

    NewDataFolder/O $outputFolder

    for(j=0; j<h; j+=1)
        folderPath = experimentFolders[j]
        SetDataFolder $folderPath

        if(runAnalysis)
            AnalysisHabituation()
            SetDataFolder $folderPath
        endif

        dataList = SortList(WaveList(roiPrefix+"*", ";", ""), ";", 16)

        for(k=0; k<ItemsInList(dataList); k+=1)
            waveName = StringFromList(k, dataList)
            oriText = waveName[strlen(roiPrefix), strlen(waveName)-1]
            oriNumber = str2num(oriText)

            if(numtype(oriNumber)!=0)
                continue
            endif

            Wave data = $(folderPath+waveName)
            Wave/T/Z labels = $(folderPath+"Responsivity_ori"+oriText)

            if(!WaveExists(labels))
                Print "Skipped: missing Responsivity_ori" + oriText + " in " + folderPath
                continue
            endif

            if(WaveDims(data)!=2 || DimSize(data,1)<2 || numpnts(labels)!=DimSize(data,0))
                Print "Skipped: dimensions disagree for " + folderPath+waveName
                continue
            endif

            for(l=0; l<DimSize(data,0); l+=1)

                // Select Pos directly; no finite-AI filter.
                if(cmpstr(labels[l], "Pos")!=0)
                    continue
                endif

                Duplicate/FREE/R=(l)() data, tempROI
                speed = tempROI[0][0]

                // Preserve the original output layout.
                DeletePoints/M=1 0, 1, tempROI
                InsertPoints/M=1 0, 3, tempROI

                tempROI[0][0] = j+1
                tempROI[0][1] = 0
                tempROI[0][2] = speed
                tempROI[0][3] = (j+1)*100 + oriNumber

                if(nGathered==0)
                    Duplicate/O tempROI, $outputPath
                else
                    Concatenate/NP=0 {tempROI}, $outputPath
                endif

                nGathered+=1
            endfor
        endfor
    endfor

    if(nGathered>0)
        Wave gathered = $outputPath
        SetDimLabel 1, 0, Mouse, gathered
        SetDimLabel 1, 1, Z, gathered
        SetDimLabel 1, 2, Speed, gathered
        SetDimLabel 1, 3, FOV, gathered
        Print "Pos cells gathered: ", nGathered
        Print "Saved in " + outputPath
    else
        Wave/Z previous = $outputPath
        if(WaveExists(previous))
            Redimension/N=(0,-1) previous
        endif
        Print "No Pos cells gathered."
    endif

    SetDataFolder $oldDF
    return nGathered
End