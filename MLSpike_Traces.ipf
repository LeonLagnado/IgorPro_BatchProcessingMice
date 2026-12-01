#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later

//This function sets the wave QA_spiketics_P from MLSpike in the same format as the original QA wave
//from Calcium traces. It overcomes two steps of change in ROI number: fractioning the wave because
//MLSpike gets stucked and removing the Rois with no response.

Function RecreateWaveMLSpike1( wave ROIinout, wave QA_spike, wave QA_ori, variable IniROI, variable finalROI)
	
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

//This function sets the wave QA_spiketics_P from MLSpike in the same format as the original QA wave
//from Calcium traces. It overcomes two steps of change in ROI number: fractioning the wave because
//MLSpike gets stucked and removing the Rois with no response.

Function RecreateWaveMLSpike2( wave ROIinout, wave QA_spike)
	
	
	variable ROInum = dimsize(QA_spike,1)
	variable i
	
	for(i=0; i<ROINum; i+=1)
		variable IncROI = ROIinout[0][i]
		
		if(IncROI == 0)
			
			QA_spike[][i] = nan

		endif
	
	endfor
	variable delta = 0.1647446457990115
	setscale/P x,0,delta, QA_spike

END



//To be used with parameters from MLSpike
Function RemoveNonDeconvolvedROIs( wave ROIinout, wave QA_params)
	
	
	variable ROInum = dimsize(QA_params,1)
	variable i
	
	for(i=0; i<ROINum; i+=1)
		variable IncROI = ROIinout[i]
		
		if(IncROI == 0)
			
			QA_params[][i] = nan

		endif
	
	endfor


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

// Process the results of the QA_Spike and ExtractQA functions in Matlab
//This necessary to correct QA waves ito remove the ROIs where MLSpike failed to fit
Function Process_MLSpike(QA_Ca, QA_Cafit, QA_spiketics, QA_params, ROIdone)
	Wave QA_Ca, QA_Cafit, QA_spiketics, QA_params, ROIDone
	//MLLoadWave /O/Q/M=2/Y=2/G/S=2 "D:\Dropbox\POSTDOC\INFORMATION\GitHub\MATLAB\MLSpike"
	
	
	variable i, j
	variable count = 0
	variable dt = 0.1647446457990115
	
	//Rename
	string Session = "_Sess5a"
	string Qa_Ca_String = nameofwave(QA_Ca) + Session
	string QA_Cafit_String = nameofwave(QA_Cafit) + Session
	string QA_spiketics_String = nameofwave(QA_spiketics) + Session
	string QA_params_String = nameofwave(QA_params) + Session
	string ROIDone_string = nameofwave(ROIDone) + Session
	rename QA_Ca, $Qa_Ca_String
	rename QA_Cafit, $QA_Cafit_String
	rename QA_spiketics, $QA_spiketics_String
	rename ROIDone, $ROIDone_string
	rename QA_params, $QA_params_string
	
	
	Matrixtranspose QA_Ca
	Matrixtranspose QA_Cafit
	Matrixtranspose QA_spiketics
	
	QA_Ca-=1			//Because MLSpike works on F/Fo rather than DF/Fo
	QA_Cafit-=1
	variable npnts = dimsize(QA_Ca,0)
	variable nROIs = dimsize(QA_Ca,1)
	
	SetScale/P x 0,dt,"", QA_spiketics,QA_Ca,QA_Cafit
	
	RecreateWaveMLSpike2( ROIdone, QA_spiketics)
	
//	Duplicate/O QA_Ca, QA_Ca_P
//	Duplicate/O QA_Cafit, QA_Cafit_P
//	Duplicate/O QA_spiketics, QA_spiketics_P
//	Duplicate/O QA_params, QA_params_P
//	Redimension/N=(-1,4) QA_params_P
//
//	for (i=0; i<nROIs; i+=1)
//			if(QA_params[i][2]>0)  //i.e an optimal Hill coeffient was assigned
//				QA_Ca_P[][count]=QA_Ca[p][i]
//				QA_Cafit_P[][count]=QA_Cafit[p][i]
//				QA_spiketics_P[][count]=QA_spiketics[p][i]
//				QA_params_P[count][0]=QA_params[i][0]
//				QA_params_P[count][1]=QA_params[i][1]
//				QA_params_P[count][2]=QA_params[i][2]
//				QA_params_P[count][3]=i						//Keep record of original ROI number before processing thru' MLSpike 
//				count+=1
//			endif
//	endfor
//	Make/O/N=(count+1) QA_amp, QA_tau, QA_hill
//	QA_amp[]=QA_params_P[p][0]
//	QA_tau[]=QA_params_P[p][1]
//	QA_hill[]=QA_params_P[p][2]
//	
//	DeletePoints/M=1 (count+1),(nROIs-count), QA_Ca_P
//	DeletePoints/M=1 (count+1),(nROIs-count), QA_Cafit_P
//	DeletePoints/M=1 (count+1),(nROIs-count), QA_spiketics_P
//	DeletePoints (count+1),(nROIs-count), QA_params_P
	
End

//This function trims QA waves so that they have the same lenght in the reward experiments 
//and they can be concatenated for analysis with MLSpike.

Function RewQAMLSpike(wave QA, wave timex)
	
	variable i
	variable nStim = dimsize(timex,0)
	variable delta=DimDelta(QA, 0)
	variable prepoststim = 5
	variable StimTime = 10
	variable NumTimexCond = 2
	variable halftime = round((2*prepostStim + StimTime)*1/delta)+1
	string QAName = NameofWave(QA)
	
	for (i=0; i<nStim; i+=NumTimexCond)
			//Cut trials
			variable start = x2pnt(QA, timex[i]-prepostStim)	
			variable stop = x2pnt(QA, timex[i+(NumTimexCond-1)]+prepostStim) 
			duplicate/o/R=[start, stop][] QA tempQA
			setscale/P x,0,delta, tempQA
			//num. of frames for a stim and the pre and poststim. To solve the trial average problem.
			variable tempQAlen = dimsize(tempQA,0)
			if(tempQAlen < halftime)
				insertpoints/V=(tempQA[tempQAlen-1]) tempQAlen, 1, tempQA
			elseif(tempQAlen > halftime)
				deletepoints tempQAlen-1, 1, tempQA
			endif
	
			concatenate/np=0  {tempQA}, AVG_QA
		endfor
		
		setscale/P x,0,delta, AVG_QA
		if(StringMatch(QAName, "timewave_ori*"))
			Rename AVG_QA, timewave_ori
			times(AVG_QA)
			wave timex0
			rename timex0, timex_ori
		else
			killwaves QA
			Rename AVG_QA, $QAName
		endif
		killwaves tempQA
	
END	