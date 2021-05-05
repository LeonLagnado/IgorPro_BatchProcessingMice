#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3		// Use modern global access method and strict wave access.

//Function to extract information position of the ROIs in a Field of View. Then this data can be used
//in the following function.

Function IdentifySameROI(wave ROIMask)

string MaskString = nameofwave(ROIMask)
string PosString = MaskString + "_Pos"
wavestats/q ROIMask
variable nROIs = (V_min*(-1)+1) 		//nROIs is the minimum negative value in the mask. Starting at 0.
variable nx = dimsize(ROIMask,0)
variable ny = dimsize(ROIMask,1)
variable i, j, ROInum

Make/O/free/N=(nROIs) ROInPixels
Make/O/N=(nROIs, 2)  ROIcentres=0

//Find the center of mass of each ROI

ROInPixels=0
	for (i=0; i< nx; i+=1)
		for (j=0; j< ny; j+=1)
			ROInum = ROIMask[i][j] *-1
			if(ROInum >= 0)
				ROInPixels[ROInum]+=1	
				ROIcentres[ROInum][0]+=i
				ROIcentres[ROInum][1]+=j
			endif
		endfor
	endfor

	for (i=0;i<nROIs;i+=1)	
		ROIcentres[i][]/=ROInPixels[i]
	endfor
Rename ROICentres, $PosString
	
END

//This function aims at identifying automatically which ROIs are the same in two fields of view that
//are the same but shifted. However in practice is not good as is not precise and can find more than
//one ROI in the same region. So in the end I did it manually.

Function FindSameROI (wave ROICentres1, wave ROICentres2)
	
	variable i
	variable numROI1 = dimsize(ROICentres1,0)
	variable numROI2 = dimsize(ROICentres2,0)
	variable permissivity = 10
	make/o/n=(numROI1) EquiROIs
	
	for(i=0;i<numROI1;i+=1)
		variable thisROIx = ROICentres1[i][0]
		variable thisROIy = ROICentres1[i][1]
		FindValue/RMD=[][0]/T=(Permissivity)/V=(thisROIx)/Z ROICentres2
		Variable SameROIx = V_value
		FindValue/RMD=[][1]/T=(Permissivity)/V=(thisROIy)/Z ROICentres2
		Variable SameROIy = V_value-numROI2
		if(SameROIy == SameROIx && SameROIx >= 0)
			EquiROIs[i] = SameROIx
		else
			EquiROIs[i] = NaN
		endif
	endfor
END


//Copied from Sarfia QuickAnal procedure
//Modified for Suite2P masks where background is 1 and values are negative.
//I used this to put the number of ROI in the Mask's graph.

function DrawROINumbersAH(roiwave0, windowname,[fontsize])
wave roiwave0
string windowname
variable fontsize
duplicate/o/free roiwave0, roiwave
roiwave += -1									//AH Substructed -1 because it was not picking the ROI 0.

variable xdim, ydim, xcount = 0, ycount = 0, minval, maxval

if (paramisdefault(fontsize))
	fontsize = 10
endif

xdim = dimsize(roiwave, 0)
ydim = dimsize(roiwave, 1)



minval = roiwave[0][0]
maxval = roiwave[0][0]

//getting min/max values

do
	ycount = 0
	do
	if (roiwave[xcount][ycount] < minval)
		minval = roiwave[xcount][ycount]
	elseif (roiwave[xcount][ycount] > maxval)
		maxval = roiwave[xcount][ycount]
	endif
	ycount +=1
	while (ycount < ydim)
xcount +=1
while (xcount < xdim)


variable roinumber = -minval
if (roinumber == 0)
	return -1
endif

make /o /c /n=(roinumber) roistartwave = -1

ycount = 0
do
	xcount = 0
	do
	
		if((roiwave[xcount][ycount] < 0))// & (roistartwave[(roiwave[xcount][ycount])] != -1))
			roistartwave[-(roiwave[xcount][ycount])-1] = cmplx(xcount,ycount)
		endif
	
	xcount +=1
	while (xcount < xdim)
ycount +=1
while (ycount < ydim)

variable counter = 0, xpos, ypos


for (counter=0;counter<roinumber;counter+=1)
	xpos = real(roistartwave[counter]) / xdim
	ypos = (1-imag(roistartwave[counter]) / ydim)//-0.03		//remove '1-' for reverse y axis
	
	
	setdrawEnv /w=$windowname textRGB=(0,0,65535), fstyle = 0, fsize = fontsize, fname="Arial"
	
	drawtext /w=$windowname xpos,ypos, num2str(counter)

endfor


killwaves /z roistartwave

end