#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Set of functions to loop through ROIs in QA waves (columns)


//This one removes Columns that are NaNs. For one dimension waves use wavetransform
Function RemoveNaNsColumns(Wave QA)
Variable i
Variable nROI = dimsize(QA,1)


//For loop going backwards not to change the number of column when deleting one.
For(i=nROI-1;i>=0;i+=-1)

	Duplicate/free/o/r=[][i] QA, Column
	Variable average = mean(Column)
	
	if(average == 0 || numtype(average) == 2)
		deletePoints/M=1 i, 1, QA
	endif
endfor
END

//This one removes Rows that are NaNs. For one dimension waves use wavetransform
Function RemoveNaNsRows(Wave QA)
Variable i
Variable nRows = dimsize(QA,0)

//For loop going backwards not to change the number of row when deleting one.
For(i=nRows-1;i>=0;i+=-1)

	Duplicate/free/o/r=[i][] QA, row
	Variable average = mean(row)
	
	if(average == 0 || numtype(average) == 2)
		deletePoints/M=0 i, 1, QA
	endif
endfor
END


//This function calculates Average of traces and normalize the average.
//Also calculates the SEM trace.
Function NormalizeAndCalculateSEM(Wave QA)

	Variable i
	Variable nROI = dimsize(QA,1)
	Variable nTimepoints = dimsize(QA,0)
	//Variable deltat = dimdelta(QA,0)
	//Calculate Average waveform
	MatrixOp QA_AvgNorm = sumrows(QA)/ numCols(QA)
	//setscale/P x,0,deltat, QA_AvgNorm
	wavestats QA_AvgNorm
	QA_AvgNorm -= V_min
	wavestats QA_AvgNorm
	variable MaxNorm = V_max
	QA_AvgNorm /= MaxNorm
	
	//Calculate SEM waveform
	make/o/N=(nTimepoints) QA_SEM
	
	for(i=0; i<nTimepoints; i+=1)
	
		duplicate/o/r=[i][] QA, TimePoint
		wavestats/Q Timepoint
		QA_SEM[i] = V_SEM
		
	endfor
	QA_SEM /= MaxNorm
	
END

Function SelectDesensitizing(wave QA, wave AI)

Variable i
Variable nROI = dimsize(AI, 0)
Variable threshold = 0.01
duplicate/o QA, QADesensitizing
duplicate/o QA, QASensitizing
duplicate/o QA, QANonAdapting

for(i=nROI-1;i>=0;i+=-1)
	Variable AIROI = AI[i]
	if(AIROI >= threshold)
		deletepoints/M=1 i, 1, QASensitizing
		deletepoints/M=1 i, 1, QANonAdapting
	elseif(AIROI <= -threshold)
		deletepoints/M=1 i, 1, QAdesensitizing
		deletepoints/M=1 i, 1, QANonAdapting
	else
		deletepoints/M=1 i, 1, QAdesensitizing
		deletepoints/M=1 i, 1, QASensitizing		
	endif
endfor

END


//This function normalizes the individual traces and calculates average and SEM of them

Function NormalizeROIs (wave QA_All, wave avg_time)
	variable ROINum = dimsize(QA_All,1)
	variable length = dimsize(QA_All,0)
	variable i
	times(avg_time)
	wave timex0
	variable startStim = x2pnt(avg_time, timex0[0])
	variable stopStim = x2pnt(avg_time, timex0[1])
	
	duplicate QA_All, QA_AllNorm
	
	//Normalize
	for(i=0;i<ROINum;i+=1)
		
		wavestats/q/RMD=[startStim, stopStim][i] QA_All
		QA_AllNorm[][i] /= V_max
		
	endfor
	//Calculate Avg and SEM traces
	matrixop/o QANorm_AvgSessX = (averageCols(QA_AllNorm^t))^t
	matrixop/o QANorm_SEMSessX = (sqrt(varCols(QA_AllNorm^t))/sqrt(numrows(QA_AllNorm^t)))^t
	variable delta = dimdelta(QA_All,0)
	setscale/P x,0,delta, QANorm_AvgSessX
	setscale/P x,0,delta, QANorm_SEMSessX
	
	
	
END


Function SelectThreshold(wave VariableWave, wave AI)

Variable i
Variable nROI = dimsize(AI, 0)
Variable threshold = -0.02

for(i=0;i<nROI;i+=1)
	Variable VarROI = AI[i]
	if(VarROI > threshold)
		VariableWave[i] = nan
	endif
endfor

END


//Remove the NaNs ROIs from two waves including the same number of cells from the corresponding ROIs.

Function RemoveNaNsSameCells(wave QA_Loco, wave QA_NoLoco, wave ROIData_Loco, wave ROIData_NoLoco)

variable i, nROI = dimsize(QA_Loco,1)

for(i=0;i<nROI;i+=1)
	Duplicate/free/o/r=[i][] ROIData_Loco, thisROI_Loco
	Variable ROIAvg_Loco = mean(thisROI_Loco)
	
	if(numtype(ROIAvg_Loco) == 2)
		QA_NoLoco[][i] = NaN
		ROIData_Loco[i][] = NaN
		ROIData_NoLoco[i][] = NaN
	endif
	Duplicate/free/o/r=[i][] ROIData_NoLoco, thisROI_NoLoco
	Variable ROIAvg_NoLoco = mean(thisROI_NoLoco)
		
	if(numtype(ROIAvg_NoLoco) == 2)
		QA_Loco[][i] = NaN
		ROIData_Loco[i][] = NaN
		ROIData_NoLoco[i][] = NaN
	endif
endfor
	
END