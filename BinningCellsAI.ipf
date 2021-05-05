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
		
		