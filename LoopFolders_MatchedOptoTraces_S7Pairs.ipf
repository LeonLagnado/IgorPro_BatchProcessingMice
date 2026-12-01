#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3

// Select the ROOT containing S1_vs_S7 and S7_vs_S6 when prompted.
// Works with VIPArchT, PVArchT and SSTArchT S7 notebook exports.
// Open the source PXP in Igor before running GatherS7MatchedOptoTraces().
StrConstant kO7_TracePrefix = "QA_Norx2_AvgLoco"
StrConstant kO7_OutputRoot = "root:MatchedOptoTraces_S7Pairs"
Constant kO7_FrameRate = 6.07
// -1: auto (MLSpike in CSV path -> 6.07, otherwise 1). Set 1 for no conversion.
Constant kO7_TraceMultiplier = -1

Function GatherS7MatchedOptoTraces()
    String oldDF = GetDataFolder(1)
    NewPath/O O7RootPath
    if (V_flag != 0)
        return -1
    endif
    PathInfo O7RootPath
    String diskRoot = S_path
    NewDataFolder/O $(kO7_OutputRoot)
    Variable a = O7_ImportPair(diskRoot, 1, 7)
    Variable b = O7_ImportPair(diskRoot, 7, 6)
    SetDataFolder oldDF
    Print "Opto import return codes S1/S7, S7/S6: ", a, b
    return min(a,b)
End

Function O7_ImportPair(String diskRoot, Variable firstSession, Variable secondSession)
    String oldDF = GetDataFolder(1)
    String pairName = "S"+num2istr(firstSession)+"_vs_S"+num2istr(secondSession)
    String diskPath = diskRoot + pairName + ":"
    String outPath = kO7_OutputRoot + ":" + pairName
    NewPath/Q/O O7PairPath, diskPath
    if (V_flag != 0)
        Print "Cannot find comparison folder: " + diskPath
        return -1
    endif
    NewDataFolder/O $outPath
    SetDataFolder $outPath
    // Load all columns as TEXT, including flags, to avoid type guessing.
    // Keep imports in a dedicated folder; all calculations use str2num explicitly.
    NewDataFolder/O CSV
    SetDataFolder CSV
    LoadWave/Q/O/J/W/A/K=2/P=O7PairPath "matched_cell_opto_effects.csv"
    if (V_flag <= 0)
        SetDataFolder oldDF
        Print "Could not load matched_cell_opto_effects.csv in " + diskPath
        return -1
    endif
    String csvPath = GetDataFolder(1)
    String sf = "session"+num2istr(firstSession)
    String ss = "session"+num2istr(secondSession)
    String required = sf+"_folder;"+ss+"_folder;field_number_"+sf+";field_number_"+ss+";roi_data_row_"+sf+";roi_data_row_"+ss+";AI_delta_"+sf+";AI_delta_"+ss+";AvgAmp_delta_"+sf+";AvgAmp_delta_"+ss+";AI_analysis_included;AvgAmp_analysis_included;"
    Variable i
    for (i=0; i<ItemsInList(required); i+=1)
        Wave/T/Z check = $(StringFromList(i,required))
        if (!WaveExists(check))
            Print "Required CSV column missing: " + StringFromList(i,required)
            SetDataFolder oldDF
            return -1
        endif
    endfor
    Wave/T foldersF = $(sf+"_folder")
    Wave/T foldersS = $(ss+"_folder")
    Wave/T fieldsF = $("field_number_"+sf)
    Wave/T fieldsS = $("field_number_"+ss)
    Wave/T roisF = $("roi_data_row_"+sf)
    Wave/T roisS = $("roi_data_row_"+ss)
    Wave/T aiF = $("AI_delta_"+sf)
    Wave/T aiS = $("AI_delta_"+ss)
    Wave/T ampF = $("AvgAmp_delta_"+sf)
    Wave/T ampS = $("AvgAmp_delta_"+ss)
    Wave/T aiFlag = AI_analysis_included
    Wave/T ampFlag = AvgAmp_analysis_included
    Variable nRows = numpnts(foldersF)
    for (i=0; i<ItemsInList(required); i+=1)
        Wave/T check = $(StringFromList(i,required))
        if (numpnts(check) != nRows)
            Print "CSV columns have inconsistent lengths."
            SetDataFolder oldDF
            return -1
        endif
    endfor
    SetDataFolder $outPath
    Make/O/B/U/N=(nRows) EligibleForAI=0, EligibleForAvgAmp=0
    Make/O/T/N=(nRows) TraceImportNote=""
    Make/O/T/N=(nRows) TracePath_First="", TracePath_Second=""
    for (i=0; i<nRows; i+=1)
        EligibleForAI[i] = O7_True(aiFlag[i]) && numtype(str2num(aiF[i]))==0 && numtype(str2num(aiS[i]))==0
        EligibleForAvgAmp[i] = O7_True(ampFlag[i]) && numtype(str2num(ampF[i]))==0 && numtype(str2num(ampS[i]))==0
    endfor
    // Use Python's final eligibility flags, including Pos-both/Pos-either and QC.
    // Property import does not depend on trace availability.
    O7_Property(aiF, aiS, EligibleForAI, "MatchedAI", firstSession, secondSession)
    O7_Property(ampF, ampS, EligibleForAvgAmp, "MatchedAvgAmp", firstSession, secondSession)
    Variable/G Session_First = firstSession
    Variable/G Session_Second = secondSession
    Variable referenceSession = firstSession==7 ? secondSession : firstSession
    String/G ChangeDefinition = "Delta(S7) - Delta(S"+num2istr(referenceSession)+"); Delta = Opto - NoOpto. Values columns retain CSV session order."
    Variable mult = kO7_TraceMultiplier
    if (mult < 0)
        mult = strsearch(LowerStr(diskRoot),"mlspike",0)>=0 ? kO7_FrameRate : 1
    endif
    Variable/G AppliedTraceMultiplier = mult
    Variable nTime=0, rowF, rowS
    String pathF, pathS
    for (i=0; i<nRows; i+=1)
        if (!EligibleForAvgAmp[i])
            continue
        endif
        pathF=O7_SourcePath(foldersF[i],str2num(fieldsF[i]))
        pathS=O7_SourcePath(foldersS[i],str2num(fieldsS[i]))
        Wave/Z sourceF=$pathF
        Wave/Z sourceS=$pathS
        rowF=str2num(roisF[i]); rowS=str2num(roisS[i])
        if (O7_ValidSource(sourceF,rowF) && O7_ValidSource(sourceS,rowS))
            if (DimSize(sourceF,0)==DimSize(sourceS,0) && mod(DimSize(sourceF,0),2)==0)
                nTime=DimSize(sourceF,0)/2
                break
            endif
        endif
    endfor
    if (nTime<=0)
        // Clear previous generated trace values so failed imports cannot leave stale plots.
        O7_EmptyTraces(firstSession,secondSession)
        TraceImportNote = "No eligible complete source trace pair found; properties imported. Check source folders and QA waves."
        Print pairName+": properties imported; no eligible paired QA waves found."
        SetDataFolder oldDF
        return -1
    endif
    String cfName="ControlTraces_S"+num2istr(firstSession)
    String ofName="OptoTraces_S"+num2istr(firstSession)
    String csName="ControlTraces_S"+num2istr(secondSession)
    String osName="OptoTraces_S"+num2istr(secondSession)
    Make/O/D/N=(nTime,nRows) $cfName=NaN, $ofName=NaN, $csName=NaN, $osName=NaN
    Wave cf=$cfName, of=$ofName, cs=$csName, os=$osName
    Make/O/B/U/N=(nRows) IncludedInAverage=0
    Variable included=0, dt, t0, j, pairedFinite, scaleSet=0
    for (i=0; i<nRows; i+=1)
        if (!EligibleForAvgAmp[i])
            TraceImportNote[i]="Excluded by AvgAmp_analysis_included."
            continue
        endif
        pathF=O7_SourcePath(foldersF[i],str2num(fieldsF[i]))
        pathS=O7_SourcePath(foldersS[i],str2num(fieldsS[i]))
        TracePath_First[i]=pathF; TracePath_Second[i]=pathS
        Wave/Z sourceF=$pathF
        Wave/Z sourceS=$pathS
        rowF=str2num(roisF[i]); rowS=str2num(roisS[i])
        if (!O7_ValidSource(sourceF,rowF) || !O7_ValidSource(sourceS,rowS))
            TraceImportNote[i]="Missing QA wave or invalid ROI column."
            continue
        endif
        if (DimSize(sourceF,0)!=2*nTime || DimSize(sourceS,0)!=2*nTime)
            TraceImportNote[i]="Trace length differs from other cells in comparison."
            continue
        endif
        if (abs(DimDelta(sourceF,0)-DimDelta(sourceS,0))>1e-8 || abs(DimOffset(sourceF,0)-DimOffset(sourceS,0))>1e-8)
            TraceImportNote[i]="Session trace time scales differ."
            continue
        endif
        if (!scaleSet)
            dt=DimDelta(sourceF,0); t0=DimOffset(sourceF,0)
            SetScale/P x,t0,dt,WaveUnits(sourceF,0),cf,of,cs,os
            scaleSet=1
        endif
        if (abs(DimDelta(sourceF,0)-dt)>1e-8 || abs(DimOffset(sourceF,0)-t0)>1e-8)
            TraceImportNote[i]="Trace time scale differs from previous cells."
            continue
        endif
        pairedFinite=0
        for (j=0; j<nTime; j+=1)
            if (numtype(sourceF[j][rowF])==0 && numtype(sourceF[j+nTime][rowF])==0 && numtype(sourceS[j][rowS])==0 && numtype(sourceS[j+nTime][rowS])==0)
                cf[j][i]=sourceF[j][rowF]*mult
                of[j][i]=sourceF[j+nTime][rowF]*mult
                cs[j][i]=sourceS[j][rowS]*mult
                os[j][i]=sourceS[j+nTime][rowS]*mult
                pairedFinite+=1
            endif
        endfor
        if (pairedFinite>0)
            IncludedInAverage[i]=1; included+=1
        else
            TraceImportNote[i]="No finite samples shared by all four traces."
        endif
    endfor
    Make/O/I/N=(included) MatchedTrace_CSVRow
    Variable compact=0
    for (i=0; i<nRows; i+=1)
        if (IncludedInAverage[i])
            MatchedTrace_CSVRow[compact]=i; compact+=1
        endif
    endfor
    for (i=nRows-1; i>=0; i-=1)
        if (!IncludedInAverage[i])
            DeletePoints/M=1 i,1,cf,of,cs,os
        endif
    endfor
    O7_Average(cf,"MatchedAvg_Control_S"+num2istr(firstSession),"MatchedSEM_Control_S"+num2istr(firstSession))
    O7_Average(of,"MatchedAvg_Opto_S"+num2istr(firstSession),"MatchedSEM_Opto_S"+num2istr(firstSession))
    O7_Average(cs,"MatchedAvg_Control_S"+num2istr(secondSession),"MatchedSEM_Control_S"+num2istr(secondSession))
    O7_Average(os,"MatchedAvg_Opto_S"+num2istr(secondSession),"MatchedSEM_Opto_S"+num2istr(secondSession))
    Print pairName+": CSV rows / cells with all four traces / samples per condition / multiplier: ",nRows,included,nTime,mult
    Print "Saved in "+outPath
    SetDataFolder oldDF
    return 0
End

Function O7_True(String value)
    return cmpstr(LowerStr(value),"true")==0 || cmpstr(value,"1")==0 || cmpstr(value,"1.0")==0
End

Function/S O7_SourcePath(String folder, Variable field)
    // Use the exact session folder exported by Python; no naming convention is assumed.
    String base = folder
    if (cmpstr(base[0,4],"root:")!=0)
        base="root:"+base
    endif
    if (cmpstr(base[strlen(base)-1],":")!=0)
        base+=":"
    endif
    return base+kO7_TracePrefix+num2istr(round(field))
End

Function O7_ValidSource(Wave/Z source, Variable column)
    if (!WaveExists(source))
        return 0
    endif
    return WaveDims(source)==2 && numtype(column)==0 && column>=0 && column==round(column) && column<DimSize(source,1)
End

Function O7_Property(Wave/T first, Wave/T second, Wave eligible, String prefix, Variable sessionF, Variable sessionS)
    Variable i,j=0,n=0
    Variable referenceSession = sessionF==7 ? sessionS : sessionF
    Variable direction = sessionS==7 ? 1 : -1
    String explicitName = prefix+"_S7minusS"+num2istr(referenceSession)
    for (i=0;i<numpnts(first);i+=1)
        if (eligible[i])
            n+=1
        endif
    endfor
    Make/O/D/N=(n,2) $(prefix+"_Values")=NaN
    Make/O/I/N=(n) $(prefix+"_CSVRow")
    Make/O/D/N=(n) $(prefix+"_Change")=NaN
    Wave vals=$(prefix+"_Values"), rows=$(prefix+"_CSVRow"), change=$(prefix+"_Change")
    String f="Session"+num2istr(sessionF),s="Session"+num2istr(sessionS)
    SetDimLabel 1,0,$f,vals
    SetDimLabel 1,1,$s,vals
    for (i=0;i<numpnts(first);i+=1)
        if (eligible[i])
            vals[j][0]=str2num(first[i]); vals[j][1]=str2num(second[i])
            change[j]=direction*(vals[j][1]-vals[j][0]); rows[j]=i; j+=1
        endif
    endfor
    Make/O/D/N=2 $(prefix+"_Mean")=NaN, $(prefix+"_SEM")=NaN
    Make/O/I/N=2 $(prefix+"_N")=n
    Wave means=$(prefix+"_Mean"),sems=$(prefix+"_SEM")
    Variable c,total,totalSq,v
    for(c=0;c<2;c+=1)
        total=0;totalSq=0
        for(i=0;i<n;i+=1)
            total+=vals[i][c];totalSq+=vals[i][c]^2
        endfor
        if(n>0)
            means[c]=total/n
        endif
        if(n>1)
            v=max((totalSq-total^2/n)/(n-1),0);sems[c]=sqrt(v/n)
        endif
    endfor
    Duplicate/O change, $explicitName
    Note/K change, "Delta(S7)-Delta(S"+num2istr(referenceSession)+"); Delta=Opto-NoOpto"
    Note/K $explicitName, "Delta(S7)-Delta(S"+num2istr(referenceSession)+"); Delta=Opto-NoOpto"
    Print prefix+": paired cells included = ",n
End

Function O7_Average(Wave inputWave,String avgName,String semName)
    Variable nt=DimSize(inputWave,0),nc=DimSize(inputWave,1)
    Make/O/D/N=(nt) $avgName=NaN,$semName=NaN
    Wave avg=$avgName,sem=$semName
    Variable t,c,n,total,totalSq,v
    for(t=0;t<nt;t+=1)
        n=0;total=0;totalSq=0
        for(c=0;c<nc;c+=1)
            if(numtype(inputWave[t][c])==0)
                n+=1;total+=inputWave[t][c];totalSq+=inputWave[t][c]^2
            endif
        endfor
        if(n>0)
            avg[t]=total/n
        endif
        if(n>1)
            v=max((totalSq-total^2/n)/(n-1),0);sem[t]=sqrt(v/n)
        endif
    endfor
    SetScale/P x,DimOffset(inputWave,0),DimDelta(inputWave,0),WaveUnits(inputWave,0),avg,sem
End

Function O7_EmptyTraces(Variable first,Variable second)
    Variable i,s
    String suffix
    for(i=0;i<2;i+=1)
        s=i==0 ? first : second
        suffix="_S"+num2istr(s)
        Make/O/D/N=(0,0) $("ControlTraces"+suffix),$("OptoTraces"+suffix)
        Make/O/D/N=0 $("MatchedAvg_Control"+suffix),$("MatchedSEM_Control"+suffix),$("MatchedAvg_Opto"+suffix),$("MatchedSEM_Opto"+suffix)
    endfor
    Make/O/B/U/N=0 IncludedInAverage
    Make/O/I/N=0 MatchedTrace_CSVRow
End
