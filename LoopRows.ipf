#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Loop through a wave's rows and select data based on a given criterion.
//This specific case is for averaging AI of the same day.

Function AverageSameDate(wave ROIData, wave LocoData)
variable i,j, nFOV =dimsize(ROIData, 0)
variable h=0
make/free/o/n=(1,6) FOVAvg ={{0},{0},{0},{0},{0},{0}}

for(i=0;i<nFOV;i+=1)
		Variable Year = ROIData[i][0]
		Variable Month = ROIData[i][1]
		Variable Day = ROIData[i][2]
		Variable FOV = ROIData[i][3]
		Variable AI= ROIData[i][16]
		Variable AIOpto= ROIData[i][11]
	if(h == 0)
		Variable Month2 = Month
		Variable Day2 = Day
		Variable AI2= AI
		Variable AIOpto2 = AIOpto2
		h += 1
	
	elseif (Month != Month2 || Day != Day2)
		
		FOVAvg[0][0]= Year
		FOVAvg[0][1]= Month2
		FOVAvg[0][2]= Day2
		FOVAvg[0][3]= AI2/h
		FOVAvg[0][4]= AIOpto2/h
		Concatenate/np=0 {FOVAvg}, FOVAvgWave
	//Reset the counting	and start a new one
		h = 0
		Month2 = Month
		Day2 = Day
		AI2= AI
		AIOpto2 = AIOpto
		h += 1
	else
		AI2 += AI
		AIOpto2 += AIOpto
		h += 1
	endif
	
//Gather Loco data for that day
	Variable NumLocoSes = dimsize(LocoData, 0)
	for(j=0;j<NumLocoSes;j+=1)
		variable YearLoco = LocoData[j][0]
		variable MonthLoco = LocoData[j][1]
		variable DayLoco = LocoData[j][2]
		variable FOVLoco = LocoData[j][3]
		if(Year == YearLoco && MonthLoco == Month && DayLoco == Day && FOVLoco == FOV)
			Variable LocoValue = LocoData[j][4]
			Variable 
			FOVAvgWave[i][6]= AIOpto2
			
		endif	
		
	endfor
endfor

//For the last value
	FOVAvg[0][0]= Year
	FOVAvg[0][1]= Month2
	FOVAvg[0][2]= Day2
	FOVAvg[0][3]= AI2/h
	FOVAvg[0][4]= LocoValue
	Concatenate/np=0 {FOVAvg}, FOVAvgWave

end