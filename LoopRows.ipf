#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Loop through a wave's rows and select data based on a given criterion.
//This specific case is for averaging ROIData variables of the same Day.

Function AverageSameFOV(wave ROIData, wave LocoData)
String ROIDataName = NameofWave(ROIData)
variable i,j, nFOV =dimsize(ROIData, 0)
Variable nCOlROIData = dimsize(ROIData,1)

//Calculate deltas and concatenate in ROIData
duplicate/r=()(7) ROIData, AvgIni_Opto
duplicate/r=()(9) ROIData, AvgFin_Opto
duplicate/r=()(11) ROIData, AI_Opto
duplicate/r=()(12) ROIData, AvgIni_NoOpto
duplicate/r=()(14) ROIData, AvgFin_NoOpto
duplicate/r=()(16) ROIData, AI_NoOpto
duplicate/r=()(17) ROIData, SDBaseline
redimension/n=-1 AvgIni_Opto, AvgFin_Opto, AI_Opto, AvgIni_NoOpto, AvgFin_NoOpto, AvgFin_NoOpto, AvgFin_NoOpto, AI_NoOpto, SDBaseline
MatrixOp DeltaIniAmp = AvgIni_Opto - AvgIni_NoOpto
MatrixOp DeltaFinAmp = AvgFin_Opto - AvgFin_NoOpto
MatrixOp DeltaAI = AI_Opto - AI_NoOpto
MatrixOp SNRIni_Opto = AvgIni_Opto/SDBaseline
MatrixOp SNRFin_Opto = AvgFin_Opto/SDBaseline
MatrixOp SNRIni_NoOpto = AvgIni_NoOpto/SDBaseline
MatrixOp SNRFin_NoOpto = AvgFin_NoOpto/SDBaseline
MatrixOp DeltaSNRIni = SNRIni_Opto - SNRIni_NoOpto
MatrixOp DeltaSNRFin = SNRFin_Opto - SNRFin_NoOpto


Concatenate/NP=1 {ROIData, DeltaIniAmp, DeltaFinAmp, DeltaAi, SNRIni_Opto, SNRFin_Opto, SNRIni_NoOpto, SNRFin_NoOpto, DeltaSNRIni, DeltaSNRFin}, ROIData2
String ROIDataNewName = ROIDataName + "_Delta"
Rename ROIData2, $ROIDataNewName

SetDimLabel 1, nCOlROIData, DeltaIniAmp, ROIData2
SetDimLabel 1, nCOlROIData+1, DeltaFinAmp, ROIData2
SetDimLabel 1, nCOlROIData+2, DeltaAI, ROIData2
SetDimLabel 1, nCOlROIData+3, SNRIni_Opto, ROIData2
SetDimLabel 1, nCOlROIData+4, SNRFin_Opto, ROIData2
SetDimLabel 1, nCOlROIData+5, SNRIni_NoOpto, ROIData2
SetDimLabel 1, nCOlROIData+6, SNRFin_NoOpto, ROIData2
SetDimLabel 1, nCOlROIData+7, DeltaSNRIni, ROIData2
SetDimLabel 1, nCOlROIData+8, DeltaSNRFin, ROIData2


//Loop through rows and filter based on date and FOV.
make/n=(0) thisROIAvg
thisROIAvg = 0


for(i=0;i<nFOV;i+=1)
		Variable Year = ROIData2[i][0]
		Variable Month = ROIData2[i][1]
		Variable Day = ROIData2[i][2]
		Variable FOV = ROIData2[i][3]
		Variable nCOlROIData2 = dimsize(ROIData2, 1)
		duplicate/free/o/r=[i][7,nCOlROIData2] ROIData2, thisROIData
		Variable numROI = dimsize(thisROIAvg, 0)
		
	if(numROI == 0)
		Variable Year2 = Year
		Variable Month2 = Month
		Variable Day2 = Day
		Variable FOV2 = FOV
		killwaves thisROIAvg
		Concatenate/free/np=0 {thisROIData}, thisROIAvg
	
	elseif (Month != Month2 || Day != Day2)
	//Calculates averages and SD of the FOV
		MatrixOp/free/o thisFOVAvg = averageCols(thisROIAvg)
		duplicate/free/o/r=[i-1][0,6] ROIData2, ROIInfo
		Concatenate/free/o/np=1 {ROIInfo, thisFOVAvg}, thisFOVAvg2
		CopyDimLabels ROIData2, thisFOVAvg2
		Concatenate/np=0 {thisFOVAvg2}, FOVAvgWave
		//StDev Wave
		MatrixOp/free/o thisFOVSD = sqrt(varCols(thisROIAvg))
		Concatenate/free/o/np=1 {ROIInfo, thisFOVSD}, thisFOVSD2
		insertpoints/M=1/V=(numROI) nColROIData2, 1, thisFOVSD2
		CopyDimLabels ROIData2, thisFOVSD2
		Concatenate/np=0 {thisFOVSD2}, FOVSDWave
		
	//Reset the counting	and start a new one
		Year2 = Year
		Month2 = Month
		Day2 = Day
		FOV2 = FOV
		killwaves thisROIAvg
		Concatenate/free/np=1 {thisROIData}, thisROIAvg
	else
		Concatenate/free/np=0 {thisROIData}, thisROIAvg
	endif
endfor

//For the last value
//Calculates averages and SD of the FOV
	MatrixOp/free/o thisFOVAvg = averageCols(thisROIAvg)
	duplicate/o/r=(i-1)(0,6) ROIData2, ROIInfo
	Concatenate/free/o/np=1 {ROIInfo, thisFOVAvg}, thisFOVAvg2
	CopyDimLabels ROIData2, thisFOVAvg2
	Concatenate/np=0 {thisFOVAvg2}, FOVAvgWave
	//StDev Wave
	MatrixOp/free/o thisFOVSD = sqrt(varCols(thisROIAvg))
	Concatenate/free/o/np=1 {ROIInfo, thisFOVSD}, thisFOVSD2
	insertpoints/M=1/V=(numROI) nColROIData2, 1, thisFOVSD2
	CopyDimLabels ROIData2, thisFOVSD2
	Concatenate/np=0 {thisFOVSD2}, FOVSDWave
	SetDimLabel 1, nCOlROIData+9, NumCells, FOVSDWave
	
	Duplicate FOVSDWave, FOVSEMWave
	Variable k, numSess = dimsize(FOVSDWave,0)
	
	for(k=0;k<numSess;k+=1)
		variable thisNumCells = FOVSDWAve[k][nColROIData+9]
		FOVSEMWave[k][] *= 1/sqrt(thisNumCells)
	endfor
	
//Gather Loco data and add it to FOVAvgWave
	setscale/P x,0,1,FOVAvgWave
	setscale/P x,0,1,FOVSDWave
	setscale/P x,0,1,FOVSEMWave
	//duplicate/free/o/r=[][4] LocoData, tempLoco
	//Concatenate/NP=1 {tempLoco}, FOVAvgWave
	//SetDimLabel 1, nCOlROIData+5, AvgLoco, FOVAvgWave

end

Function CalculateAvgCol(wave ROIData)
	
	duplicate/free/r=[][14] ROIData, AIWave
	redimension/n=-1 AIWave
	WaveTransform zapNaNs AIWave
	variable AIMean = mean(AIWave)
	variable Depth = ROIData[0][16]
	if(exists("AIDepth") == 0)
		Make/n=(1,2) AIDepth ={{AIMean},{Depth}}
	elseif (exists("AIDepth") == 1)
		Redimension/N=(dimsize(AIDepth, 0)+1,2) AIDepth
		AIDepth[dimsize(AIDepth,0)-1][0] = AIMean
		AIDepth[dimsize(AIDepth,0)-1][1] = Depth
	endif
	
END