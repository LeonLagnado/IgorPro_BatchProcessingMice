#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3

// Open the source PXP; run GatherMatchedSSTChrTraces(). Select the notebook's
// SSTChrimsonR_matched_cells_classes_and_opto_effects.csv when prompted.
// Matching is not rerun. The source experiment must be open in Igor.
// For mouse ratios, run ImportSSTChrRatios() and select the notebook's
// SSTChrimsonR_animal_class_ratios.csv.
// This procedure can coexist with the standard MRT importer.
StrConstant kMSC_TraceWavePrefix = "QA_Norx2_Avg"
Constant kMSC_SamplesPerCondition = 183
// Calcium trace units are left unchanged.

Function GatherMatchedSSTChrTraces()
    String oldDF = GetDataFolder(1)
    Variable fileRef
    Open/D/R/F="CSV files (*.csv):.csv;" fileRef
    if (strlen(S_fileName) == 0)
        return -1
    endif
    String csvPath = S_fileName
    NewDataFolder/O root:MatchedSSTChrTraces
    SetDataFolder root:MatchedSSTChrTraces
    // Reuse the dedicated folder, overwriting imported/generated waves only.
    LoadWave/O/J/D/W/A/K=0/Q csvPath
    if (V_flag <= 0)
        SetDataFolder $oldDF
        Abort "Could not import the selected CSV."
    endif
    String loadedColumns=S_waveNames
    String requiredColumns="session1_folder;session6_folder;field_number_session1;field_number_session6;roi_data_row_session1;roi_data_row_session6;responsivity_class_session1;responsivity_class_session6;cell_class_session1;cell_class_session6;extraction_status;AI_analysis_included;AvgAmp_analysis_included;AI_delta_session1;AI_delta_session6;AvgAmp_delta_session1;AvgAmp_delta_session6;"
    Variable columnIndex
    for (columnIndex=0; columnIndex<ItemsInList(requiredColumns); columnIndex+=1)
        if (WhichListItem(StringFromList(columnIndex,requiredColumns),loadedColumns)<0)
            SetDataFolder $oldDF
            Abort "The selected CSV lacks an Opto column: "+StringFromList(columnIndex,requiredColumns)
        endif
    endfor
    Wave/T/Z folders1 = session1_folder
    Wave/T/Z folders6 = session6_folder
    Wave/Z fields1 = field_number_session1
    Wave/Z fields6 = field_number_session6
    Wave/Z rois1 = roi_data_row_session1
    Wave/Z rois6 = roi_data_row_session6
    Wave/T/Z class1 = responsivity_class_session1
    Wave/T/Z class6 = responsivity_class_session6
    Wave/T/Z optoClass1 = cell_class_session1
    Wave/T/Z optoClass6 = cell_class_session6
    Wave/T/Z status = extraction_status
    // Boolean CSV columns may be imported as numeric OR text waves.
    Wave/Z aiFlagNum = AI_analysis_included
    Wave/T/Z aiFlagText = AI_analysis_included
    Wave/Z ampFlagNum = AvgAmp_analysis_included
    Wave/T/Z ampFlagText = AvgAmp_analysis_included
    Wave/Z ai1 = AI_delta_session1
    Wave/Z ai6 = AI_delta_session6
    Wave/Z amp1 = AvgAmp_delta_session1
    Wave/Z amp6 = AvgAmp_delta_session6
    if (!WaveExists(folders1) || !WaveExists(folders6) || !WaveExists(fields1) || !WaveExists(fields6) || !WaveExists(rois1) || !WaveExists(rois6) || !WaveExists(class1) || !WaveExists(class6) || !WaveExists(optoClass1) || !WaveExists(optoClass6) || !WaveExists(status) || (!WaveExists(aiFlagNum) && !WaveExists(aiFlagText)) || (!WaveExists(ampFlagNum) && !WaveExists(ampFlagText)) || !WaveExists(ai1) || !WaveExists(ai6) || !WaveExists(amp1) || !WaveExists(amp6))
        SetDataFolder $oldDF
        Abort "Missing SST-ChrimsonR CSV columns or unexpected column types."
    endif
    Variable nRows = numpnts(fields1)
    if (nRows == 0)
        SetDataFolder $oldDF
        Abort "CSV has no matched cells."
    endif
    if (numpnts(folders1)!=nRows || numpnts(folders6)!=nRows || numpnts(fields6)!=nRows || numpnts(rois1)!=nRows || numpnts(rois6)!=nRows || numpnts(class1)!=nRows || numpnts(class6)!=nRows || numpnts(status)!=nRows || numpnts(optoClass1)!=nRows || numpnts(optoClass6)!=nRows || numpnts(ai1)!=nRows || numpnts(ai6)!=nRows || numpnts(amp1)!=nRows || numpnts(amp6)!=nRows)
        SetDataFolder $oldDF
        Abort "CSV column lengths differ."
    endif
    if ((WaveExists(aiFlagNum) && numpnts(aiFlagNum)!=nRows) || (WaveExists(aiFlagText) && numpnts(aiFlagText)!=nRows) || (WaveExists(ampFlagNum) && numpnts(ampFlagNum)!=nRows) || (WaveExists(ampFlagText) && numpnts(ampFlagText)!=nRows))
        SetDataFolder $oldDF
        Abort "CSV flag column lengths differ."
    endif
    Make/O/B/U/N=(nRows) EligibleForAI = 0, EligibleForAvgAmp = 0
    Variable i, validLabels
    for (i=0; i<nRows; i+=1)
        validLabels = MSC_ValidClass(class1[i]) && MSC_ValidClass(class6[i]) && cmpstr(status[i],"ok")==0
        if (WaveExists(aiFlagText))
            EligibleForAI[i] = validLabels && MSC_TextFlagAt(aiFlagText,i)
        elseif (WaveExists(aiFlagNum))
            EligibleForAI[i] = validLabels && numtype(aiFlagNum[i])==0 && aiFlagNum[i]==1
        endif
        if (WaveExists(ampFlagText))
            EligibleForAvgAmp[i] = validLabels && MSC_TextFlagAt(ampFlagText,i)
        elseif (WaveExists(ampFlagNum))
            EligibleForAvgAmp[i] = validLabels && numtype(ampFlagNum[i])==0 && ampFlagNum[i]==1
        endif
    endfor
    // These are Opto-Control effects within each session, NOT raw AI/amplitude.
    // _Change = S6 effect minus S1 effect. Independent of trace availability.
    MSC_PairedProperty(ai1,ai6,EligibleForAI,"MatchedAI")
    MSC_PairedProperty(amp1,amp6,EligibleForAvgAmp,"MatchedAvgAmp")

    Variable nTime = kMSC_SamplesPerCondition
    Make/O/D/N=(nTime,nRows) ControlTraces_S1=NaN, OptoTraces_S1=NaN, ControlTraces_S6=NaN, OptoTraces_S6=NaN
    Make/O/B/U/N=(nRows) TraceIncluded=0
    Make/O/T/N=(nRows) TraceImportNote=""
    Variable found1, found6, t, samples, nIncluded=0
    Variable sourceStart=NaN, sourceStep=NaN
    // All four curves use the amplitude-analysis cohort and the same cells.
    for (i=0; i<nRows; i+=1)
        if (!EligibleForAvgAmp[i])
            TraceImportNote[i] = "Excluded by AvgAmp analysis-inclusion flag or invalid labels/status."
            continue
        endif
        found1 = MSC_CopyConditions(folders1[i],fields1[i],rois1[i],optoClass1[i],i,ControlTraces_S1,OptoTraces_S1,TraceImportNote,sourceStart,sourceStep)
        found6 = MSC_CopyConditions(folders6[i],fields6[i],rois6[i],optoClass6[i],i,ControlTraces_S6,OptoTraces_S6,TraceImportNote,sourceStart,sourceStep)
        samples = 0
        for (t=0; t<nTime; t+=1)
            if (found1 && found6 && numtype(ControlTraces_S1[t][i])==0 && numtype(OptoTraces_S1[t][i])==0 && numtype(ControlTraces_S6[t][i])==0 && numtype(OptoTraces_S6[t][i])==0)
                samples += 1
            else
                ControlTraces_S1[t][i]=NaN
                OptoTraces_S1[t][i]=NaN
                ControlTraces_S6[t][i]=NaN
                OptoTraces_S6[t][i]=NaN
            endif
        endfor
        if (samples>0)
            TraceIncluded[i]=1
            nIncluded+=1
        else
            TraceImportNote[i]+="No common finite samples across all four traces; "
        endif
    endfor
    Make/O/I/N=(nIncluded) MatchedTrace_CSVRow
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session1="", MatchedResponsivity_Session6=""
    Make/O/T/N=(nIncluded) MatchedOptoClass_Session1="", MatchedOptoClass_Session6=""
    Variable compact=0
    for (i=0; i<nRows; i+=1)
        if (TraceIncluded[i])
            MatchedTrace_CSVRow[compact]=i
            MatchedResponsivity_Session1[compact]=class1[i]
            MatchedResponsivity_Session6[compact]=class6[i]
            MatchedOptoClass_Session1[compact]=optoClass1[i]
            MatchedOptoClass_Session6[compact]=optoClass6[i]
            compact+=1
        endif
    endfor
    for (i=nRows-1; i>=0; i-=1)
        if (!TraceIncluded[i])
            DeletePoints/M=1 i,1,ControlTraces_S1,OptoTraces_S1,ControlTraces_S6,OptoTraces_S6
        endif
    endfor
    if (numtype(sourceStart)==0 && numtype(sourceStep)==0)
        // Opto uses the same relative time axis as Control; no trimming.
        SetScale/P x,sourceStart,sourceStep,"s",ControlTraces_S1,OptoTraces_S1,ControlTraces_S6,OptoTraces_S6
    endif
    MSC_AverageAndSEM(ControlTraces_S1,"MatchedAvg_Control_S1","MatchedSEM_Control_S1","N_Control_S1")
    MSC_AverageAndSEM(OptoTraces_S1,"MatchedAvg_Opto_S1","MatchedSEM_Opto_S1","N_Opto_S1")
    MSC_AverageAndSEM(ControlTraces_S6,"MatchedAvg_Control_S6","MatchedSEM_Control_S6","N_Control_S6")
    MSC_AverageAndSEM(OptoTraces_S6,"MatchedAvg_Opto_S6","MatchedSEM_Opto_S6","N_Opto_S6")
    String/G ImportedCSVPath=csvPath
    Print "SST-ChrimsonR import: CSV rows / cells with all four traces:",nRows,nIncluded
    Print "Saved in root:MatchedSSTChrTraces; MatchedAI/MatchedAvgAmp contain Opto-Control effects."
    SetDataFolder $oldDF
    return 0
End

Function MSC_TextFlagAt(Wave/T flagWave, Variable row)
    String value=LowerStr(TrimString(flagWave[row]))
    return cmpstr(value,"true")==0 || cmpstr(value,"1")==0 || cmpstr(value,"1.0")==0
End

Function MSC_ValidClass(String label)
    return cmpstr(label,"Pos")==0 || cmpstr(label,"Neg")==0 || cmpstr(label,"NS")==0
End

Function MSC_CopyConditions(folderName,field,roiColumn,optoClass,csvRow,controlOut,optoOut,notes,startTime,timeStep)
    String folderName,optoClass
    Variable field,roiColumn,csvRow
    Wave controlOut,optoOut
    Wave/T notes
    Variable &startTime,&timeStep
    String suffix=""
    strswitch (optoClass)
        case "activated":
            suffix="Inc"
            break
        case "suppressed":
            suffix="Dec"
            break
        case "non_significant":
            suffix="NS"
            break
        default:
            notes[csvRow]+="Invalid optogenetic class: "+optoClass+"; "
            return 0
    endswitch
    String sourceFolder="root:"+PossiblyQuoteName(folderName)+":"
    String tracePath=sourceFolder+kMSC_TraceWavePrefix+suffix+num2istr(round(field))
    String labelPath=sourceFolder+"Responsivity_ori"+num2istr(round(field))
    Wave/Z sourceTrace=$tracePath
    Wave/T/Z sourceLabels=$labelPath
    if (!WaveExists(sourceTrace))
        notes[csvRow]+="Missing "+tracePath+"; "
        return 0
    endif
    if (DimSize(sourceTrace,0)!=2*kMSC_SamplesPerCondition || DimSize(sourceTrace,2)>0)
        notes[csvRow]+="Expected a 366-row, time-by-ROI matrix: "+tracePath+"; "
        return 0
    endif
    // Prevent accidental indexing into a compact class-only wave. Matching
    // assumes that ROI columns retain the original Responsivity wave order.
    if (!WaveExists(sourceLabels))
        notes[csvRow]+="Missing "+labelPath+"; "
        return 0
    endif
    if (DimSize(sourceTrace,1)!=numpnts(sourceLabels))
        notes[csvRow]+="ROI column count differs from responsivity: "+tracePath+"; "
        return 0
    endif
    if (numtype(roiColumn)!=0 || roiColumn<0 || roiColumn!=round(roiColumn) || roiColumn>=DimSize(sourceTrace,1))
        notes[csvRow]+="ROI column out of range: "+tracePath+"; "
        return 0
    endif
    Variable offset=DimOffset(sourceTrace,0), step=DimDelta(sourceTrace,0)
    if (numtype(startTime)!=0)
        startTime=offset
        timeStep=step
    else
        if (abs(offset-startTime)>1e-8 || abs(step-timeStep)>1e-8)
            notes[csvRow]+="Time-axis mismatch: "+tracePath+"; "
            return 0
        endif
    endif
    controlOut[][csvRow]=sourceTrace[p][roiColumn]
    optoOut[][csvRow]=sourceTrace[p+kMSC_SamplesPerCondition][roiColumn]
    return 1
End

// Cell-level SEM, as in the original importer; LMM statistics remain in Python.
Function MSC_AverageAndSEM(Wave inputWave, String avgName, String semName, String nName)
    Variable nTime = DimSize(inputWave, 0)
    Variable nCells = DimSize(inputWave, 1)
    Make/O/D/N=(nTime) $avgName = NaN
    Make/O/D/N=(nTime) $semName = NaN
    Make/O/I/N=(nTime) $nName = 0
    Wave avgWave = $avgName
    Wave semWave = $semName
    Wave nWave = $nName
    SetScale/P x, DimOffset(inputWave,0), DimDelta(inputWave,0), WaveUnits(inputWave,0), avgWave, semWave, nWave

    Variable pnt, cell, value, total, totalSq, n, variance
    for (pnt = 0; pnt < nTime; pnt += 1)
        total = 0
        totalSq = 0
        n = 0
        for (cell = 0; cell < nCells; cell += 1)
            value = inputWave[pnt][cell]
            if (numtype(value) == 0)
                total += value
                totalSq += value * value
                n += 1
            endif
        endfor

        nWave[pnt] = n
        if (n > 0)
            avgWave[pnt] = total / n
        endif
        if (n > 1)
            variance = (totalSq - total * total / n) / (n - 1)
            semWave[pnt] = sqrt(max(variance, 0) / n)
        endif
    endfor
End


Function MSC_PairedProperty(Wave first, Wave sixth, Wave eligible, String prefix)
    Variable i, j, n = 0, total, totalSq, variance
    for (i = 0; i < numpnts(first); i += 1)
        if (eligible[i] && numtype(first[i]) == 0 && numtype(sixth[i]) == 0)
            n += 1
        endif
    endfor

    Make/O/D/N=(n, 2) $(prefix + "_Values") = NaN
    Make/O/I/N=(n) $(prefix + "_CSVRow")
    Make/O/D/N=(n) $(prefix + "_Change") = NaN
    Make/O/D/N=2 $(prefix + "_Mean") = NaN
    Make/O/D/N=2 $(prefix + "_SEM") = NaN
    Make/O/I/N=2 $(prefix + "_N") = n
    Wave values = $(prefix + "_Values")
    Wave csvRow = $(prefix + "_CSVRow")
    Wave change = $(prefix + "_Change")
    Wave means = $(prefix + "_Mean")
    Wave sems = $(prefix + "_SEM")
    SetDimLabel 1, 0, Session1, values
    SetDimLabel 1, 1, Session6, values
    SetDimLabel 0, 0, Session1, means
    SetDimLabel 0, 1, Session6, means
    SetDimLabel 0, 0, Session1, sems
    SetDimLabel 0, 1, Session6, sems

    j = 0
    for (i = 0; i < numpnts(first); i += 1)
        if (eligible[i] && numtype(first[i]) == 0 && numtype(sixth[i]) == 0)
            values[j][0] = first[i]
            values[j][1] = sixth[i]
            csvRow[j] = i
            change[j] = sixth[i] - first[i]
            j += 1
        endif
    endfor

    for (j = 0; j < 2; j += 1)
        total = 0
        totalSq = 0
        for (i = 0; i < n; i += 1)
            total += values[i][j]
            totalSq += values[i][j]^2
        endfor
        if (n > 0)
            means[j] = total / n
        endif
        if (n > 1)
            variance = max((totalSq - total^2 / n) / (n - 1), 0)
            sems[j] = sqrt(variance / n)
        endif
    endfor
    Print prefix + ": paired cells included = ", n
End



// Import the ratio CSV written by the calcium SST-ChrimsonR notebook.
// Rows in output waves are paired by mouse, independently of trace availability.
Function ImportSSTChrRatios()
    String oldDF = GetDataFolder(1)
    Variable fileRef
    Open/D/R/F="CSV files (*.csv):.csv;" fileRef
    if (strlen(S_fileName)==0)
        return -1
    endif
    String csvPath = S_fileName
    NewDataFolder/O root:MatchedSSTChrTraces
    NewDataFolder/O root:MatchedSSTChrTraces:Ratios
    SetDataFolder root:MatchedSSTChrTraces:Ratios
    LoadWave/O/J/D/W/A/K=0/Q csvPath
    if (V_flag<=0)
        SetDataFolder $oldDF
        Abort "Could not import the animal ratio CSV."
    endif
    String loadedColumns=S_waveNames
    String needed="animal;session;classified_matched_cells;activated_cells;suppressed_cells;non_significant_cells;"
    Variable i
    for (i=0; i<ItemsInList(needed); i+=1)
        if (WhichListItem(StringFromList(i,needed),loadedColumns)<0)
            SetDataFolder $oldDF
            Abort "Select SSTChrimsonR_animal_class_ratios.csv; missing: "+StringFromList(i,needed)
        endif
    endfor
    Wave/T/Z animals = animal
    Wave/Z sessions = session
    Wave/Z total = classified_matched_cells
    Wave/Z activated = activated_cells
    Wave/Z suppressed = suppressed_cells
    Wave/Z nonsig = non_significant_cells
    if (!WaveExists(animals) || !WaveExists(sessions) || !WaveExists(total) || !WaveExists(activated) || !WaveExists(suppressed) || !WaveExists(nonsig))
        SetDataFolder $oldDF
        Abort "Unexpected ratio CSV column types."
    endif
    Variable n=numpnts(sessions)
    if (n==0 || numpnts(animals)!=n || numpnts(total)!=n || numpnts(activated)!=n || numpnts(suppressed)!=n || numpnts(nonsig)!=n)
        SetDataFolder $oldDF
        Abort "Ratio CSV is empty or column lengths differ."
    endif
    Make/O/T/N=0 Ratio_Mouse
    Make/O/D/N=0 Ratio_Raw_S1,Ratio_Raw_S6,Ratio_Log2_S1,Ratio_Log2_S6
    Make/O/I/N=0 Ratio_Act_S1,Ratio_Act_S6,Ratio_Sup_S1,Ratio_Sup_S6,Ratio_NS_S1,Ratio_NS_S6
    Variable j,k,nMice=0,row1,row6,act1,act6,sup1,sup6,ns1,ns6
    for (i=0; i<n; i+=1)
        if (numtype(sessions[i])!=0 || (sessions[i]!=1 && sessions[i]!=6) || strlen(animals[i])==0)
            SetDataFolder $oldDF
            Abort "Ratio CSV has an invalid mouse ID or session."
        endif
        if (sessions[i]!=1)
            continue
        endif
        row1=i
        row6=-1
        for (j=0; j<n; j+=1)
            if (cmpstr(animals[j],animals[i])==0)
                if (sessions[j]==1 && j!=i)
                    SetDataFolder $oldDF
                    Abort "Duplicate session 1 for mouse "+animals[i]
                endif
                if (sessions[j]==6)
                    if (row6>=0)
                        SetDataFolder $oldDF
                        Abort "Duplicate session 6 for mouse "+animals[i]
                    endif
                    row6=j
                endif
            endif
        endfor
        if (row6<0)
            SetDataFolder $oldDF
            Abort "Missing session 6 for mouse "+animals[i]
        endif
        if (numtype(activated[row1])!=0 || numtype(activated[row6])!=0 || numtype(suppressed[row1])!=0 || numtype(suppressed[row6])!=0 || numtype(nonsig[row1])!=0 || numtype(nonsig[row6])!=0 || numtype(total[row1])!=0 || numtype(total[row6])!=0)
            SetDataFolder $oldDF
            Abort "Non-finite cell count for mouse "+animals[i]
        endif
        act1=activated[row1]; act6=activated[row6]
        sup1=suppressed[row1]; sup6=suppressed[row6]
        ns1=nonsig[row1]; ns6=nonsig[row6]
        if (act1<0 || act6<0 || sup1<0 || sup6<0 || ns1<0 || ns6<0 || act1!=round(act1) || act6!=round(act6) || sup1!=round(sup1) || sup6!=round(sup6) || ns1!=round(ns1) || ns6!=round(ns6) || act1+sup1+ns1!=total[row1] || act6+sup6+ns6!=total[row6] || total[row1]!=total[row6])
            SetDataFolder $oldDF
            Abort "Invalid or unpaired class counts for mouse "+animals[i]
        endif
        InsertPoints nMice,1,Ratio_Mouse,Ratio_Raw_S1,Ratio_Raw_S6,Ratio_Log2_S1,Ratio_Log2_S6,Ratio_Act_S1,Ratio_Act_S6,Ratio_Sup_S1,Ratio_Sup_S6,Ratio_NS_S1,Ratio_NS_S6
        Ratio_Mouse[nMice]=animals[i]
        Ratio_Act_S1[nMice]=act1; Ratio_Act_S6[nMice]=act6
        Ratio_Sup_S1[nMice]=sup1; Ratio_Sup_S6[nMice]=sup6
        Ratio_NS_S1[nMice]=ns1; Ratio_NS_S6[nMice]=ns6
        if (sup1>0)
            Ratio_Raw_S1[nMice]=act1/sup1
        else
            Ratio_Raw_S1[nMice]=Inf
        endif
        if (sup6>0)
            Ratio_Raw_S6[nMice]=act6/sup6
        else
            Ratio_Raw_S6[nMice]=Inf
        endif
        Ratio_Log2_S1[nMice]=ln((act1+0.5)/(sup1+0.5))/ln(2)
        Ratio_Log2_S6[nMice]=ln((act6+0.5)/(sup6+0.5))/ln(2)
        nMice+=1
    endfor
    if (2*nMice!=n)
        SetDataFolder $oldDF
        Abort "Ratio CSV contains an unmatched or duplicate mouse/session."
    endif
    String/G RatioCSVPath=csvPath
    Print "SST-ChrimsonR ratios imported; paired mice:",nMice
    Print "Raw and LMM log2 ratios saved in root:MatchedSSTChrTraces:Ratios"
    SetDataFolder $oldDF
    return 0
End
