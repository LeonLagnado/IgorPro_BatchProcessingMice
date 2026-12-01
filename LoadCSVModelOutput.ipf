#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later

Function LoadModelSolutions()
	
	LoadWave/J/D/W/A/Q "C:Users:Antonio:Dropbox:POSTDOC:INFORMATION:GitHub:Python:CortexModel-Learning:Fitting:Reward_Sess6:good_fits_RS6.csv"
	
	killwaves/z ID,RMSE_full,RMSE_full_stim,ampl,ampl_1,ampl_1_init,ampl_init,base,base_init,base_sigm,base_sigm_init,chisqr,decay,decay_f,decay_f_init,decay_ff,decay_ff_init,decay_init,decay_s,decay_s_init,delay_1,delay_1_init,delay_2,delay_2_init,delay_3,delay_3_init,i_0,i_0_init,i_1
	killwaves/z s_start_init,tau_0,tau_0_init,tau_1,tau_1_init,tau_2,tau_2_init,tau_3,tau_3_init,threshold,threshold_init,w_0_init,w_10_init,w_11_init,w_12_init,w_13_init,w_14_init,w_15_init,w_16_init,w_17_init,w_18_init,w_1_init,w_2_init,w_3_init,w_4_init,w_5_init,w_6_init,w_7_init,w_8_init,w_9_init
	killwaves/z qW,i_1_init,i_2,i_2_init,i_3,i_3_init,k_init,power,power_init,q,q_init,r_1,r_1_init,s_start, w_d_5_init, w_d_4_init, w_d_3_init, w_d_2_init, w_d_1_init, w_d_0_init, i_d_0, i_d_0_init
	killwaves/z i_4,i_4_init, w_19_init, w_20_init, w_21_init, w_22_init, w_23_init
	
	
END


Function makehistograms()
	
	
	variable i, numWeights = 24
	
	for(i=0; i<numWeights;i+=1)
		
		string weightstr =  "w_" + num2str(i)
		string histostr = weightstr + "_Hist"
		wave weightwave = $weightstr
		
		Make/N=30/O histowave;DelayUpdate
		Histogram/P/B=1 weightwave,histowave;DelayUpdate
		//Display histowave
		duplicate/o histowave, $histostr
		killwaves histowave
		
	endfor

END
	