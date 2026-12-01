#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later

Function AveragePerMouse(wave ROIData)
	
	variable nROI = dimsize(ROIData,0)
	variable nCol = dimsize(ROIData,1)
	variable nMousePosition = 0
	wavestats/q/rmd=[][nMousePosition] ROIData
	Duplicate/free/r=[][nMousePosition] ROIData, AllMice
	FindDuplicates/RN=AllnMice AllMice
	
	variable nMice = dimsize(AllnMice,0)
	variable i,j
	make/N=(nMice,nCol) ROIDataMouse
	
	string ROIDataString = Nameofwave(ROIData)
	
	for(i=0;i<nMice;i+=1)
		variable thisMouse =  AllnMice[i]
		
		for(j=0;j<nROI;j+=1)
			variable nMouse = ROIData[j][nMousePosition]
			if(thisMouse == nMouse)
				duplicate/free/r=[j][] ROIData, thisROI
				concatenate/np=0 {thisROI}, thisMouseData
			endif
		endfor
		
		matrixop thisMouseAvg = averageCols(thisMouseData)
		
		ROIDataMouse[i][] = thisMouseAvg[0][q]
		killwaves thisMouseData, thisMouseAvg
		
	endfor
	
	string FinalName = ROIDataString + "_Mouse"
	
	Rename ROIDataMouse, $FinalName
	killwaves AllnMice
	
END	

Function AveragePerFOV(wave ROIData)
	
	variable nROI = dimsize(ROIData,0)
	variable nCol = dimsize(ROIData,1)
	variable nFOVPosition = 3
	wavestats/q/rmd=[][nFOVPosition] ROIData
	Duplicate/free/r=[][nFOVPosition] ROIData, AllCodesFOV
	FindDuplicates/RN=AllnFOV AllCodesFOV
	
	variable nFOV = dimsize(AllnFOV,0)
	variable i,j
	Duplicate/o ROIData, ROIDataFOV
	redimension/N=(nFOV,nCol) ROIDataFOV
	ROIDataFOV = 0
	
	string ROIDataString = Nameofwave(ROIData)
	
	for(i=0;i<nFOV;i+=1)
		variable thisFOV =  AllnFOV[i]
		
		for(j=0;j<nROI;j+=1)
			variable codeFOV = ROIData[j][nFOVPosition]
			if(thisFOV == codeFOV)
				duplicate/free/r=[j][] ROIData, thisROI
				concatenate/np=0 {thisROI}, thisFOVData
			endif
		endfor
		
		matrixop thisFOVAvg = averageCols(thisFOVData)
		
		ROIDataFOV[i][] = thisFOVAvg[0][q]
		killwaves thisFOVData, thisFOVAvg
		
	endfor
	
	string FinalName = ROIDataString + "_FOV"
	
	Rename ROIDataFOV, $FinalName
	killwaves AllnFOV
	
END	