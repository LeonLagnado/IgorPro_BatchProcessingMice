#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//This function Bins the cells by AI and applies it to another variable like Delta AI.
//Then it calculates the Mean and SD for that variable


Function BinAI(wave AI_NoOpto, wave BinnedVar)
	
	variable numcells = dimsize(AI_NoOpto,0)
	variable numBins = 20
	variable BinInc = 0.1
	variable i,j
	make/o/n=(numBins,4) AIBin_Var
	SetDimLabel 1,0,NumCells,AIBin_Var
	SetDimLabel 1,1,Avg,AIBin_Var
	SetDimLabel 1,2,SD,AIBin_Var
	SetDimLabel 1,3,SEM,AIBin_Var
	setscale/P x,-1,BinInc, AIBin_Var
	for(i=0;i<numBins;i+=1)
		variable binstart = i*BinInc-1
		variable binstop = (i+1)*BinInc-1
		make/o/free/n=0 BinVarWave
	
		for(j=0;j<numcells;j+=1)
			variable thisAI = AI_NoOpto[j]
			if(thisAI > binstart && thisAI < binstop)
				variable thisVar = BinnedVar[j]
				Redimension/N=(dimsize(BinVarWave, 0)+1) BinVarWave
				BinVarWave[dimsize(BinVarWave,0)-1] = thisVar
			endif
		endfor
		wavestats/z/q BinVarWave
			AIBin_Var[i][0] = V_npnts
			AIBin_Var[i][1] = V_avg
			AIBin_Var[i][2] = V_sdev
			AIBin_Var[i][3] = V_sdev/sqrt(V_npnts)
		if(i==5)
			Duplicate BinVarWave, Bin05Sen
		elseif(i == 15)
			Duplicate BinVarWave, Bin05Dep
		endif
	endfor
END


//This function divides traces depending on their AI in ROIData table
//Order must correspond between ROIData rows and TraceWave columns		

Function ClassifyTraces(wave AI_NoOpto, wave Traces)

variable numROIs = dimsize(AI_NoOpto, 0)
variable i

for(i=0;i<numROIs; i+=1)
	
	duplicate/free/o/r=[][i] Traces, thisTrace
	variable thisAI = AI_NoOpto[i]
	
	if(thisAI > 0)
		concatenate/np=1 {thisTrace}, DepressorTraces
	elseif (thisAI < 0)
		concatenate/np=1 {thisTrace}, SensitiserTraces
	endif
	
endfor

END


//This function divides values in a wave (i.e. Delta_AI) depending on their AI_NoOpto in ROIData table
//Order must correspond between AI_NoOpto and variable waves

Function ClassifyVariable(wave AI_NoOpto, wave VarWave)

variable numROIs = dimsize(AI_NoOpto, 0)
variable i
make/o/n=0 SenVar
make/o/n=0 DepVar

for(i=0;i<numROIs; i+=1)
	
	Variable thisVar = VarWave[i]
	variable thisAI = AI_NoOpto[i]
	
	if(thisAI > 0)
		Redimension/N=(dimsize(DepVar, 0)+1) DepVar
		DepVar[dimsize(DepVar,0)-1] = thisVar
	elseif (thisAI < 0)
		Redimension/N=(dimsize(SenVar, 0)+1) SenVar
		SenVar[dimsize(SenVar,0)-1] = thisVar
	endif
	
endfor

END