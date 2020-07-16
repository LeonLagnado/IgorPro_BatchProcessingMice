#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.


//This procedure transform the csv file coming from python sent by arduino serial.
//Plotting the values of x y and vecsum.

Function PlotSpheLoco ()
LoadWave/J/D/W/N/O/ENCG=1/K=0 "C:Users:anton:Desktop:test_data6.csv"
rename wave0, timewave
rename wave1, variableswave


wave timewave
wave variableswave

wavetransform zapnans timewave
wavetransform zapnans variableswave

variable i
variable NumData = 6
variable length = dimsize(timewave, 0)
make/o/n=(length/NumData) x_wave
make/o/n=(length/NumData) y_wave
make/o/n=(length/NumData) vecsum
make/o/n=(length/NumData) x2_wave
make/o/n=(length/NumData) y2_wave
make/o/n=(length/NumData) vecsum2

make/o/n=(length/NumData) timewave2
variable h=0, count = 0

// Loop over all the rows and divide them in waves depending on their order
for(i=0;i<length;i+=1)

	if(h == 0)
		x_wave[count] = variableswave[i]
		timewave2[count] = timewave[i]
		
	elseif( h == 1)
		y_wave[count] = variableswave[i]
		
	elseif( h == 2)
		vecsum[count] = variableswave[i]
		
	elseif( h == 3)
		x2_wave[count] = variableswave[i]
		
	elseif( h == 4)
		y2_wave[count] = variableswave[i]
		
	elseif( h == 5)
		vecsum2[count] = variableswave[i]
		
	endif
//Changing conditions for next loop			
	h += 1
	variable DataPoint = (i+1)/NumData
	if(DataPoint==trunc(DataPoint))
		count += 1
		h=0
	endif
endfor

end