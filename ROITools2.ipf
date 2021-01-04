#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Set of functions to find data of the same ROI across several sessions.

//Function to loop over all ROIData tables and gather data from the same ROI across sessions.

Function FindSameROIs(wave ROIDataAll, wave EquivalentROIs, wave FOVoriEquivalence)
	
	variable numROIs = dimsize(ROIDataAll, 0)
	variable dataColumn = 11
	variable dataColumn2 = 16
	variable numROIind = dimsize(EquivalentROIs,0)
	variable numSess = dimsize(EquivalentROIs, 1)
	variable numFOV = dimsize(FOVoriEquivalence,0)
	make/o/free/n=(5) SessionDay = {13,15,17,21,23,26}
	variable i,j,j2, k
	
	duplicate/o/R=()() EquivalentROIs, AISess
	duplicate/o/R=()() EquivalentROIs, DeltaAISess
	
	AISess[][1,*] = nan
	DeltaAISess[][1,*] = nan
	
	for(i=0;i<numROIind;i+=1)										//loop for each ROI
		duplicate/free/r=(i)() EquivalentROIs, thisROI
		variable FOVVal = thisROI(0)(0)
		
		for(j2=0;j2<numFOV;j2+=1)									//find the equivalent ori for each FOV
			variable FOVori = FOVoriEquivalence(j2)(0)
			
			if(FOVori == FOVVal)
				duplicate/free/r=(j2)() FOVoriEquivalence, thisFOV
			endif
												
		endfor
		
		for(j=1;j<numSess;j+=1)										//loop for each session
			variable ROIVal = thisROI(0)(j)
			variable oriVal = thisFOV(0)(j)
			
			
			
			
			variable DayVal = SessionDay(j-1)
			
			for(k=0;k<numROIs;k+=1)									//loop to search for value in ROIData
				variable quROI = ROIDataAll(k)(19)
				variable quDay = ROIDataAll(k)(2)
				variable quori = ROIDataAll(k)(3)
				
				if(quROI == ROIVal && quDay == DayVal && quori == oriVal)		//Get the data from ROIDataAll
					
					variable TraceVariable = ROIDataAll(k)(dataColumn)-ROIDataAll(k)(dataColumn2)
					variable TraceVariable2 = ROIDataAll(k)(dataColumn2)
					DeltaAISess[i][j] = TraceVariable
					AISess[i][j] = TraceVariable2
					
				endif
				
			endfor
		endfor
	endfor
	
END
	
//Calculate slope of the change in a given variable across sessions/time.
	
Function CalculateSlope(wave ROIData)

	variable Cellnum = dimsize(ROIData, 0)
	duplicate/free/r=[][1,5] ROIData, AllSessions
	variable i
	
	make/o/n=(Cellnum) SlopeSess = nan
	
	for(i=0;i<Cellnum;i+=1)
		duplicate/o/free/r=[i][] AllSessions, thisROI
		MatrixTranspose thisROI
		redimension/n=-1 thisROI
		duplicate/o/free thisROI, ROINoNan
		wavetransform zapNaNs ROINoNan
		variable nonanNum = dimsize(ROINoNan,0)
		
		if(nonanNum >= 3)
			CurveFit/q line thisROI /D 
			wave W_coef
			SlopeSess[i] = W_Coef[1]
		endif
	endfor

END

//Just a procedure to remove NaNs when one of the two waves has a value that doesn´t have an
//equivalent in the other wave.

Function RemoveUnmatched(wave wave1, wave wave2)
	variable WaveLength1 = dimsize(wave1,0)
	variable WaveLength2 = dimsize(wave2,0)
	variable i
	
	duplicate wave1, NoNaNs1
	duplicate wave2, NoNaNs2
	
	for(i=0;i<WaveLength1;i+=1)
	
		variable WavePoint1 = Wave1[i]
		variable WavePoint2 = Wave2[i]
		
		if(numtype(WavePoint1) == 2 && numtype(WavePoint2) != 2)
		
			NoNaNs2[i] = nan
			
		elseif (numtype(WavePoint2) == 2 && numtype(WavePoint1) != 2)
			
			NoNaNs1[i] =nan
			
		endif
		
	endfor
	
	WaveTransform zapNaNs, NoNaNs1
	WaveTransform zapNaNs, NoNaNs2
	
	
END


//This function plots a variable to its position in the ROIMask

Function MappingROIMask(wave ROIMask, wave ROIData)
	variable ROINum = dimsize(ROIData,0)
	variable xMask = dimsize(ROIMask,0)
	variable yMask = dimsize(ROIMask, 1)
	
	duplicate/o ROIMask, ROIMask_AI
	
	variable i,j,k
	
	for(k=0;k<ROINum;k+=1)
	
		variable MappedVar = ROIData[k][14]
		
		for(i=0;i<xMask;i+=1)
			for(j=0;j<yMask;j+=1)
				variable thispixel = ROIMask[i][j]
				if(thispixel == -k)
					ROIMask_AI[i][j] = MappedVar
					if (numtype(MappedVar) == 2)
						ROIMask_AI[i][j] = NaN
					endif
				elseif(thispixel == 1)
				
					ROIMask_AI[i][j] = NaN
					
				endif
			endfor
		endfor
	endfor

END	