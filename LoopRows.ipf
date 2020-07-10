#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Loop through a wave's rows and select data based on a given criterion.
//This specific case is for averaging AI of the same day.

Function AverageSameDate(wave MouseData)
variable i, nFOV =dimsize(MouseData, 0)
variable h=0
make/free/o/n=(1,5) FOVAvg ={{0},{0},{0},{0},{0}}

for(i=0;i<nFOV;i+=1)
		Variable Year = MouseData[i][0]
		Variable Month = MouseData[i][1]
		Variable Day = MouseData[i][2]
		Variable Mouse = MouseData[i][3]
		Variable AI= MouseData[i][4]
	if(h == 0)
		Variable Month2 = Month
		Variable Day2 = Day
		Variable AI2= AI
		h += 1
	
	elseif (Month != Month2 || Day != Day2)
		
		FOVAvg[0][0]= Year
		FOVAvg[0][1]= Month2
		FOVAvg[0][2]= Day2
		FOVAvg[0][3]= Mouse
		FOVAvg[0][4]= AI2/h
		Concatenate/np=0 {FOVAvg}, FOVAvgWave
	//Reset the counting	and start a new one
		h = 0
		Month2 = Month
		Day2 = Day
		AI2= AI
		h += 1
	else
		AI2 += AI
		h += 1
	endif
endfor

//For the last value
	FOVAvg[0][0]= Year
	FOVAvg[0][1]= Month2
	FOVAvg[0][2]= Day2
	FOVAvg[0][3]= Mouse
	FOVAvg[0][4]= AI2/h
	Concatenate/np=0 {FOVAvg}, FOVAvgWave

end