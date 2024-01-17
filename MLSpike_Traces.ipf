#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later

//This function sets the wave QA_spiketics_P from MLSpike in the same format as the original QA wave
//from Calcium traces. It overcomes two steps of change in ROI number: fractioning the wave because
//MLSpike gets stucked and removing the Rois with no response.

Function RecreateWaveMLSpike( wave ROIinout, wave QA_spike, wave QA_ori, variable IniROI, variable finalROI)
	
	variable ROInumSub = dimsize(ROIinout,1)
	variable ROInumOri = dimsize(QA_ori,1)
	variable length = dimsize(QA_ORI, 0)
	variable i, j=0
	
	make/o/n=(length, ROInumOri) QA_spi_ori = nan
	
	for(i=IniROI-1; i<=finalROI-1; i+=1)
		variable IncROI = ROIinout[0][i-(IniROI-1)]
		
		if(IncROI == 1)
			QA_spi_ori[][i] = QA_spike[p][j]
			
			j+=1
		endif
	
	endfor
	variable delta = dimdelta(QA_ori,0)
	setscale/P x,0,delta, QA_spi_ori

END

//This function separates a wave in two types of ROIs. In this case PVs with different decay constant.

Function SeparateTypes(wave QA, wave Type)

	variable ROInum = dimsize(QA,1)
	variable i
	duplicate/o QA, QA_FastDecay 
	duplicate/o QA, QA_SlowDecay
	QA_FastDecay = nan
	QA_SlowDecay = nan
	
	for(i=0;i<ROInum;i+=1)
		variable ROIType = Type[i]
		
		if(ROIType == 1)
		
			QA_FastDecay[][i] = QA[p][i]
			
		elseif(ROIType == 2)
		
			QA_SlowDecay[][i] = QA[p][i]
		
		endif	
		
	endfor
	

END