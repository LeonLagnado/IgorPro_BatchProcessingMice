#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3

// Set this to the output ROOT of your S7 pairwise notebook (trailing colon).
// Both S1_vs_S7 and S6_vs_S7 must be directly inside this directory.
StrConstant kS7_CSVRoot = "C:Users:Antonio:Dropbox:POSTDOC:Model_Learning:Same_Cell_Analysis:20260922_PC_Rew_Ca_SameCell_S7_pairwise_matching:"
// Trace prefix is followed by the FOV number. Change here for both pairs.
StrConstant kS7_TracePrefix = "QA_Norx2_AvgLoco"

// Run once to gather both comparisons. Existing S1-S6 data are untouched.
Function GatherS7MatchedROITraces()
    Variable result17 = GatherMatchedROITraces_S1S7()
    Variable result67 = GatherMatchedROITraces_S6S7()
    Print "S1-S7 return code: ", result17, "; S6-S7 return code: ", result67
    return min(result17, result67)
End


// ============================================================================
// USER CONFIGURATION -- edit values in this block only
// ============================================================================

// Folder containing matched_roi_property_and_responsivity_changes.csv.
// CSV directory is assembled inside the function below.
StrConstant kS1S7_CSVFileName = "matched_roi_property_and_responsivity_changes.csv"

// Igor trace-wave naming. The FOV number from the CSV is appended to this.
// Shared trace prefix: kS7_TracePrefix.

// All imported metadata and generated waves are placed here.
StrConstant kS1S7_OutputDataFolder = "MatchedROITraces_S1S7"

// Unit conversion. If "MLSpike" occurs in the configured CSV directory or file
// name, spike counts/frame are multiplied by the frame rate to give spikes/s.
// Calcium analyses retain a multiplier of 1.
Constant kS1S7_AutoDetectMLSpike = 1
StrConstant kS1S7_MLSpikeNameMarker = "MLSpike"
Constant kS1S7_FrameRateHz = 6.07
Constant kS1S7_CalciumMultiplier = 1

// 1 replaces a previous output folder; 0 stops rather than replacing it.
Constant kS1S7_OverwriteOutputFolder = 1

// CSV column names. These normally stay unchanged across matching analyses.
StrConstant kS1S7_S1FolderColumn = "session1_folder"
StrConstant kS1S7_S6FolderColumn = "session7_folder"
StrConstant kS1S7_S1FOVColumn = "field_number_session1"
StrConstant kS1S7_S6FOVColumn = "field_number_session7"
StrConstant kS1S7_S1ROIColumn = "roi_data_row_session1"
StrConstant kS1S7_S6ROIColumn = "roi_data_row_session7"

// Output wave names.
StrConstant kS1S7_S1AllName = "MatchedTraces_Session1"
StrConstant kS1S7_S6AllName = "MatchedTraces_Session7"
StrConstant kS1S7_S1AvgName = "MatchedAvg_Session1"
StrConstant kS1S7_S6AvgName = "MatchedAvg_Session7"
StrConstant kS1S7_S1SEMName = "MatchedSEM_Session1"
StrConstant kS1S7_S6SEMName = "MatchedSEM_Session7"

// ============================================================================
// MAIN FUNCTION
// Run GatherMatchedROITraces_S1S7() after opening the PXP containing the QA waves.
// ============================================================================

Function GatherMatchedROITraces_S1S7()
    String csvDirectory = kS7_CSVRoot + "S1_vs_S7:"
    String oldDF = GetDataFolder(1)
    String outputPath = "root:" + kS1S7_OutputDataFolder

    if (DataFolderExists(outputPath))
        if (!kS1S7_OverwriteOutputFolder)
            Print "Stopped: " + outputPath + " already exists."
            return -1
        endif
        // Reuse the folder; LoadWave/O and Make/O update existing wave references.
    endif

    NewDataFolder/O $outputPath
    SetDataFolder $outputPath

    NewPath/Q/O S1S7CSVPath, csvDirectory
    if (V_flag != 0)
        SetDataFolder oldDF
        Print "Stopped: CSV directory was not found: " + csvDirectory
        return -1
    endif

    LoadWave/O/J/D/W/A/K=0/P=S1S7CSVPath kS1S7_CSVFileName
    if (V_flag <= 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV could not be imported."
        return -1
    endif

    Wave/T/Z s1Folders = $kS1S7_S1FolderColumn
    Wave/T/Z s6Folders = $kS1S7_S6FolderColumn
    Wave/Z s1FOVs = $kS1S7_S1FOVColumn
    Wave/Z s6FOVs = $kS1S7_S6FOVColumn
    Wave/Z s1ROIs = $kS1S7_S1ROIColumn
    Wave/Z s6ROIs = $kS1S7_S6ROIColumn

    if (!WaveExists(s1Folders) || !WaveExists(s6Folders) || !WaveExists(s1FOVs) || !WaveExists(s6FOVs) || !WaveExists(s1ROIs) || !WaveExists(s6ROIs))
        SetDataFolder oldDF
        Print "Stopped: one or more required CSV columns were not imported. Check the configuration block."
        return -1
    endif

    Variable nMatches = numpnts(s1FOVs)
    if (nMatches == 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV contains no matched cells."
        return -1
    endif

    Variable nTime = S1S7_FindTraceLength(s1Folders, s1FOVs, s1ROIs, s6Folders, s6FOVs, s6ROIs)
    if (nTime <= 0)
        SetDataFolder oldDF
        Print "Stopped: no configured trace wave and ROI column could be found."
        return -1
    endif

    Make/O/D/N=(nTime, nMatches) $kS1S7_S1AllName = NaN
    Make/O/D/N=(nTime, nMatches) $kS1S7_S6AllName = NaN
    Make/O/B/U/N=(nMatches) TraceFound_Session1 = 0
    Make/O/B/U/N=(nMatches) TraceFound_Session7 = 0
    Make/O/T/N=(nMatches) TracePath_Session1 = ""
    Make/O/T/N=(nMatches) TracePath_Session7 = ""
    Make/O/T/N=(nMatches) TraceImportNote = ""

    Wave allS1 = $kS1S7_S1AllName
    Wave allS6 = $kS1S7_S6AllName

    // Read explicit labels exported by the updated matching notebook.
    // Pos in either session selects the pair; retain both session traces.
    Wave/T/Z class1 = responsivity_class_session1
    Wave/T/Z class6 = responsivity_class_session7
    Wave/Z ai1 = AI_NoOpto_session1
    Wave/Z amp1 = AvgAmp_NoOpto_session1
    Wave/Z ai6 = AI_NoOpto_session7
    Wave/Z amp6 = AvgAmp_NoOpto_session7

    if (!WaveExists(class1) || !WaveExists(class6))
        SetDataFolder oldDF
        Print "Stopped: responsivity_class_session1/session7 missing. Use CSV from updated notebook."
        return -1
    endif
    if (!WaveExists(ai1) || !WaveExists(amp1) || !WaveExists(ai6) || !WaveExists(amp6))
        SetDataFolder oldDF
        Print "Stopped: AI or AvgAmp columns are missing."
        return -1
    endif
    if (numpnts(class1) != nMatches || numpnts(class6) != nMatches || numpnts(ai1) != nMatches || numpnts(amp1) != nMatches || numpnts(ai6) != nMatches || numpnts(amp6) != nMatches)
        SetDataFolder oldDF
        Print "Stopped: classification/property columns have inconsistent lengths."
        return -1
    endif

    Make/O/B/U/N=(nMatches) EligibleForTraces = 0
    Make/O/B/U/N=(nMatches) EligibleForAI = 0
    Variable labelRow, validClasses
    for (labelRow = 0; labelRow < nMatches; labelRow += 1)
        validClasses = S1S7_ValidClass(class1[labelRow]) && S1S7_ValidClass(class6[labelRow])
        EligibleForTraces[labelRow] = validClasses && (cmpstr(class1[labelRow], "Pos") == 0 || cmpstr(class6[labelRow], "Pos") == 0)
        EligibleForAI[labelRow] = validClasses && cmpstr(class1[labelRow], "Pos") == 0 && cmpstr(class6[labelRow], "Pos") == 0
        EligibleForAI[labelRow] = EligibleForAI[labelRow] && numtype(ai1[labelRow]) == 0 && numtype(ai6[labelRow]) == 0 && abs(ai1[labelRow]) <= 1 && abs(ai6[labelRow]) <= 1
    endfor

    // AI: Pos both, valid AI both. Amplitude: Pos either, finite amplitude both.
    // Property eligibility is independent of whether the traces can be loaded.
    S1S7_PairedProperty(ai1, ai6, EligibleForAI, "MatchedAI")
    S1S7_PairedProperty(amp1, amp6, EligibleForTraces, "MatchedAvgAmp")

    Make/O/B/U/N=(nMatches) IncludedInAverage = 0
    Variable firstScaleSet = 0
    Variable i, nIncluded = 0, pointIndex, pairedPoints
    for (i = 0; i < nMatches; i += 1)
        if (!EligibleForTraces[i])
            TraceImportNote[i] = "Excluded: requires valid Pos/Neg/NS labels in both sessions and Pos in at least one."
            continue
        endif

        firstScaleSet = S1S7_CopyOneTrace(1, i, nTime, s1Folders[i], s1FOVs[i], s1ROIs[i], allS1, TraceFound_Session1, TracePath_Session1, TraceImportNote, firstScaleSet)
        firstScaleSet = S1S7_CopyOneTrace(7, i, nTime, s6Folders[i], s6FOVs[i], s6ROIs[i], allS6, TraceFound_Session7, TracePath_Session7, TraceImportNote, firstScaleSet)

        if (!TraceFound_Session1[i] || !TraceFound_Session7[i])
            allS1[][i] = NaN
            allS6[][i] = NaN
            TraceImportNote[i] += "Excluded from both averages: incomplete trace pair; "
        else
            // At each time point use only values available in BOTH sessions.
            allS1[][i] = (numtype(allS1[p][i]) == 0 && numtype(allS6[p][i]) == 0) ? allS1[p][i] : NaN
            allS6[][i] = (numtype(allS1[p][i]) == 0 && numtype(allS6[p][i]) == 0) ? allS6[p][i] : NaN
            pairedPoints = 0
            for (pointIndex = 0; pointIndex < nTime; pointIndex += 1)
                if (numtype(allS1[pointIndex][i]) == 0 && numtype(allS6[pointIndex][i]) == 0)
                    pairedPoints += 1
                endif
            endfor
            if (pairedPoints > 0)
                IncludedInAverage[i] = 1
                nIncluded += 1
            else
                TraceImportNote[i] += "Excluded: no paired finite trace samples; "
            endif
        endif
    endfor
    Print "Pos in at least one session, with paired finite traces: ", nIncluded

    // Keep a map from compact trace columns back to original CSV rows.
    Make/O/I/N=(nIncluded) MatchedTrace_CSVRow
    // Compact classification outputs align with retained trace columns.
    Make/O/T/N=(nIncluded, 2) MatchedResponsivity = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session1 = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session7 = ""
    SetDimLabel 1, 0, Session1, MatchedResponsivity
    SetDimLabel 1, 1, Session7, MatchedResponsivity
    Variable compactIndex = 0
    for (i = 0; i < nMatches; i += 1)
        if (IncludedInAverage[i])
            MatchedTrace_CSVRow[compactIndex] = i
            MatchedResponsivity[compactIndex][0] = class1[i]
            MatchedResponsivity[compactIndex][1] = class6[i]
            MatchedResponsivity_Session1[compactIndex] = class1[i]
            MatchedResponsivity_Session7[compactIndex] = class6[i]
            compactIndex += 1
        endif
    endfor

    // Physically remove excluded cell columns, working backwards.
    // Metadata waves retain their original CSV-row indexing.
    for (i = nMatches - 1; i >= 0; i -= 1)
        if (!IncludedInAverage[i])
            DeletePoints/M=1 i, 1, allS1, allS6
        endif
    endfor

    Variable traceMultiplier = S1S7_GetTraceMultiplier()
    allS1 *= traceMultiplier
    allS6 *= traceMultiplier

    S1S7_AverageAndSEM(allS1, kS1S7_S1AvgName, kS1S7_S1SEMName, "N_PerTimepoint_Session1")
    S1S7_AverageAndSEM(allS6, kS1S7_S6AvgName, kS1S7_S6SEMName, "N_PerTimepoint_Session7")

    Wave avgS1 = $kS1S7_S1AvgName
    Wave avgS6 = $kS1S7_S6AvgName
    Wave semS1 = $kS1S7_S1SEMName
    Wave semS6 = $kS1S7_S6SEMName
    SetScale/P x, DimOffset(allS1, 0), DimDelta(allS1, 0), WaveUnits(allS1, 0), avgS1, semS1
    SetScale/P x, DimOffset(allS6, 0), DimDelta(allS6, 0), WaveUnits(allS6, 0), avgS6, semS6

    Variable foundS1 = sum(TraceFound_Session1)
    Variable foundS6 = sum(TraceFound_Session7)
    Print "Matched rows in CSV: ", nMatches
    Print "Session 1 traces gathered: ", foundS1
    Print "Session 7 traces gathered: ", foundS6
    if (traceMultiplier == kS1S7_FrameRateHz)
        Print "MLSpike conversion applied: counts/frame multiplied by ", kS1S7_FrameRateHz, " Hz (output units: spikes/s)."
    else
        Print "Calcium scaling applied: multiplier = ", traceMultiplier
    endif
    Print "Results saved in " + outputPath

    SetDataFolder oldDF
    return 0
End


// Chooses the unit conversion from the configured analysis/file name.
Function S1S7_GetTraceMultiplier()
    String configuredName = kS7_CSVRoot + "S1_vs_S7:" + kS1S7_CSVFileName
    if (kS1S7_AutoDetectMLSpike && strsearch(configuredName, kS1S7_MLSpikeNameMarker, 0) >= 0)
        return kS1S7_FrameRateHz
    endif
    return kS1S7_CalciumMultiplier
End


// Finds the trace length from the first valid session-1 or session-6 entry.
Function S1S7_FindTraceLength(Wave/T s1Folders, Wave s1FOVs, Wave s1ROIs, Wave/T s6Folders, Wave s6FOVs, Wave s6ROIs)
    Variable i
    for (i = 0; i < numpnts(s1FOVs); i += 1)
        String path1 = S1S7_TracePath(s1Folders[i], s1FOVs[i])
        Wave/Z trace1 = $path1
        if (WaveExists(trace1) && s1ROIs[i] >= 0 && s1ROIs[i] < DimSize(trace1, 1))
            return DimSize(trace1, 0)
        endif

        String path6 = S1S7_TracePath(s6Folders[i], s6FOVs[i])
        Wave/Z trace6 = $path6
        if (WaveExists(trace6) && s6ROIs[i] >= 0 && s6ROIs[i] < DimSize(trace6, 1))
            return DimSize(trace6, 0)
        endif
    endfor
    return -1
End


// Copies one ROI column. Missing waves, invalid columns, and length mismatches
// remain NaN and are documented in TraceImportNote.
Function S1S7_CopyOneTrace(sessionNumber, matchIndex, nTime, folderName, fovNumber, roiColumn, outputWave, foundWave, pathWave, noteWave, firstScaleSet)
    Variable sessionNumber, matchIndex, nTime, fovNumber, roiColumn, firstScaleSet
    String folderName
    Wave outputWave, foundWave
    Wave/T pathWave, noteWave

    String tracePath = S1S7_TracePath(folderName, fovNumber)
    pathWave[matchIndex] = tracePath
    Wave/Z sourceTrace = $tracePath

    if (!WaveExists(sourceTrace))
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": wave missing; "
        return firstScaleSet
    endif
    if (DimSize(sourceTrace, 0) != nTime)
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": trace length mismatch; "
        return firstScaleSet
    endif
    if (roiColumn < 0 || roiColumn >= DimSize(sourceTrace, 1))
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": ROI column out of range; "
        return firstScaleSet
    endif

    outputWave[][matchIndex] = sourceTrace[p][roiColumn]
    foundWave[matchIndex] = 1

    if (!firstScaleSet)
        SetScale/P x, DimOffset(sourceTrace, 0), DimDelta(sourceTrace, 0), WaveUnits(sourceTrace, 0), outputWave
        firstScaleSet = 1
    else
        SetScale/P x, DimOffset(sourceTrace, 0), DimDelta(sourceTrace, 0), WaveUnits(sourceTrace, 0), outputWave
    endif
    return firstScaleSet
End


// Calculates the mean and sample SEM at every time point, ignoring NaNs.
Function S1S7_AverageAndSEM(Wave inputWave, String avgName, String semName, String nName)
    Variable nTime = DimSize(inputWave, 0)
    Variable nCells = DimSize(inputWave, 1)
    Make/O/D/N=(nTime) $avgName = NaN
    Make/O/D/N=(nTime) $semName = NaN
    Make/O/I/N=(nTime) $nName = 0
    Wave avgWave = $avgName
    Wave semWave = $semName
    Wave nWave = $nName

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


Function/S S1S7_TracePath(String folderName, Variable fovNumber)
    return "root:" + folderName + ":" + kS7_TracePrefix + num2istr(round(fovNumber))
End


// Each property uses its explicit eligibility mask and finite values in BOTH sessions.
// Values: rows = cells, column 0 = session 1, column 1 = session 7.
// CSVRow records the original zero-based CSV data-row index.
// Mean, SEM and N: point 0 = session 1, point 1 = session 7.
// SEM describes variation across cells, not across animals.
Function S1S7_PairedProperty(Wave first, Wave sixth, Wave eligible, String prefix)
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
    SetDimLabel 1, 1, Session7, values
    SetDimLabel 0, 0, Session1, means
    SetDimLabel 0, 1, Session7, means
    SetDimLabel 0, 0, Session1, sems
    SetDimLabel 0, 1, Session7, sems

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


// Invalid / missing classifications never count as NS.
Function S1S7_ValidClass(String label)
    return cmpstr(label, "Pos") == 0 || cmpstr(label, "Neg") == 0 || cmpstr(label, "NS") == 0
End


// ============================================================================
// USER CONFIGURATION -- edit values in this block only
// ============================================================================

// Folder containing matched_roi_property_and_responsivity_changes.csv.
// CSV directory is assembled inside the function below.
StrConstant kS6S7_CSVFileName = "matched_roi_property_and_responsivity_changes.csv"

// Igor trace-wave naming. The FOV number from the CSV is appended to this.
// Shared trace prefix: kS7_TracePrefix.

// All imported metadata and generated waves are placed here.
StrConstant kS6S7_OutputDataFolder = "MatchedROITraces_S6S7"

// Unit conversion. If "MLSpike" occurs in the configured CSV directory or file
// name, spike counts/frame are multiplied by the frame rate to give spikes/s.
// Calcium analyses retain a multiplier of 1.
Constant kS6S7_AutoDetectMLSpike = 1
StrConstant kS6S7_MLSpikeNameMarker = "MLSpike"
Constant kS6S7_FrameRateHz = 6.07
Constant kS6S7_CalciumMultiplier = 1

// 1 replaces a previous output folder; 0 stops rather than replacing it.
Constant kS6S7_OverwriteOutputFolder = 1

// CSV column names. These normally stay unchanged across matching analyses.
StrConstant kS6S7_S1FolderColumn = "session6_folder"
StrConstant kS6S7_S6FolderColumn = "session7_folder"
StrConstant kS6S7_S1FOVColumn = "field_number_session6"
StrConstant kS6S7_S6FOVColumn = "field_number_session7"
StrConstant kS6S7_S1ROIColumn = "roi_data_row_session6"
StrConstant kS6S7_S6ROIColumn = "roi_data_row_session7"

// Output wave names.
StrConstant kS6S7_S1AllName = "MatchedTraces_Session6"
StrConstant kS6S7_S6AllName = "MatchedTraces_Session7"
StrConstant kS6S7_S1AvgName = "MatchedAvg_Session6"
StrConstant kS6S7_S6AvgName = "MatchedAvg_Session7"
StrConstant kS6S7_S1SEMName = "MatchedSEM_Session6"
StrConstant kS6S7_S6SEMName = "MatchedSEM_Session7"

// ============================================================================
// MAIN FUNCTION
// Run GatherMatchedROITraces_S6S7() after opening the PXP containing the QA waves.
// ============================================================================

Function GatherMatchedROITraces_S6S7()
    String csvDirectory = kS7_CSVRoot + "S6_vs_S7:"
    String oldDF = GetDataFolder(1)
    String outputPath = "root:" + kS6S7_OutputDataFolder

    if (DataFolderExists(outputPath))
        if (!kS6S7_OverwriteOutputFolder)
            Print "Stopped: " + outputPath + " already exists."
            return -1
        endif
        // Reuse the folder; LoadWave/O and Make/O update existing wave references.
    endif

    NewDataFolder/O $outputPath
    SetDataFolder $outputPath

    NewPath/Q/O S6S7CSVPath, csvDirectory
    if (V_flag != 0)
        SetDataFolder oldDF
        Print "Stopped: CSV directory was not found: " + csvDirectory
        return -1
    endif

    LoadWave/O/J/D/W/A/K=0/P=S6S7CSVPath kS6S7_CSVFileName
    if (V_flag <= 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV could not be imported."
        return -1
    endif

    Wave/T/Z s1Folders = $kS6S7_S1FolderColumn
    Wave/T/Z s6Folders = $kS6S7_S6FolderColumn
    Wave/Z s1FOVs = $kS6S7_S1FOVColumn
    Wave/Z s6FOVs = $kS6S7_S6FOVColumn
    Wave/Z s1ROIs = $kS6S7_S1ROIColumn
    Wave/Z s6ROIs = $kS6S7_S6ROIColumn

    if (!WaveExists(s1Folders) || !WaveExists(s6Folders) || !WaveExists(s1FOVs) || !WaveExists(s6FOVs) || !WaveExists(s1ROIs) || !WaveExists(s6ROIs))
        SetDataFolder oldDF
        Print "Stopped: one or more required CSV columns were not imported. Check the configuration block."
        return -1
    endif

    Variable nMatches = numpnts(s1FOVs)
    if (nMatches == 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV contains no matched cells."
        return -1
    endif

    Variable nTime = S6S7_FindTraceLength(s1Folders, s1FOVs, s1ROIs, s6Folders, s6FOVs, s6ROIs)
    if (nTime <= 0)
        SetDataFolder oldDF
        Print "Stopped: no configured trace wave and ROI column could be found."
        return -1
    endif

    Make/O/D/N=(nTime, nMatches) $kS6S7_S1AllName = NaN
    Make/O/D/N=(nTime, nMatches) $kS6S7_S6AllName = NaN
    Make/O/B/U/N=(nMatches) TraceFound_Session6 = 0
    Make/O/B/U/N=(nMatches) TraceFound_Session7 = 0
    Make/O/T/N=(nMatches) TracePath_Session6 = ""
    Make/O/T/N=(nMatches) TracePath_Session7 = ""
    Make/O/T/N=(nMatches) TraceImportNote = ""

    Wave allS1 = $kS6S7_S1AllName
    Wave allS6 = $kS6S7_S6AllName

    // Read explicit labels exported by the updated matching notebook.
    // Pos in either session selects the pair; retain both session traces.
    Wave/T/Z class1 = responsivity_class_session6
    Wave/T/Z class6 = responsivity_class_session7
    Wave/Z ai1 = AI_NoOpto_session6
    Wave/Z amp1 = AvgAmp_NoOpto_session6
    Wave/Z ai6 = AI_NoOpto_session7
    Wave/Z amp6 = AvgAmp_NoOpto_session7

    if (!WaveExists(class1) || !WaveExists(class6))
        SetDataFolder oldDF
        Print "Stopped: responsivity_class_session6/session7 missing. Use CSV from updated notebook."
        return -1
    endif
    if (!WaveExists(ai1) || !WaveExists(amp1) || !WaveExists(ai6) || !WaveExists(amp6))
        SetDataFolder oldDF
        Print "Stopped: AI or AvgAmp columns are missing."
        return -1
    endif
    if (numpnts(class1) != nMatches || numpnts(class6) != nMatches || numpnts(ai1) != nMatches || numpnts(amp1) != nMatches || numpnts(ai6) != nMatches || numpnts(amp6) != nMatches)
        SetDataFolder oldDF
        Print "Stopped: classification/property columns have inconsistent lengths."
        return -1
    endif

    Make/O/B/U/N=(nMatches) EligibleForTraces = 0
    Make/O/B/U/N=(nMatches) EligibleForAI = 0
    Variable labelRow, validClasses
    for (labelRow = 0; labelRow < nMatches; labelRow += 1)
        validClasses = S6S7_ValidClass(class1[labelRow]) && S6S7_ValidClass(class6[labelRow])
        EligibleForTraces[labelRow] = validClasses && (cmpstr(class1[labelRow], "Pos") == 0 || cmpstr(class6[labelRow], "Pos") == 0)
        EligibleForAI[labelRow] = validClasses && cmpstr(class1[labelRow], "Pos") == 0 && cmpstr(class6[labelRow], "Pos") == 0
        EligibleForAI[labelRow] = EligibleForAI[labelRow] && numtype(ai1[labelRow]) == 0 && numtype(ai6[labelRow]) == 0 && abs(ai1[labelRow]) <= 1 && abs(ai6[labelRow]) <= 1
    endfor

    // AI: Pos both, valid AI both. Amplitude: Pos either, finite amplitude both.
    // Property eligibility is independent of whether the traces can be loaded.
    S6S7_PairedProperty(ai1, ai6, EligibleForAI, "MatchedAI")
    S6S7_PairedProperty(amp1, amp6, EligibleForTraces, "MatchedAvgAmp")

    Make/O/B/U/N=(nMatches) IncludedInAverage = 0
    Variable firstScaleSet = 0
    Variable i, nIncluded = 0, pointIndex, pairedPoints
    for (i = 0; i < nMatches; i += 1)
        if (!EligibleForTraces[i])
            TraceImportNote[i] = "Excluded: requires valid Pos/Neg/NS labels in both sessions and Pos in at least one."
            continue
        endif

        firstScaleSet = S6S7_CopyOneTrace(6, i, nTime, s1Folders[i], s1FOVs[i], s1ROIs[i], allS1, TraceFound_Session6, TracePath_Session6, TraceImportNote, firstScaleSet)
        firstScaleSet = S6S7_CopyOneTrace(7, i, nTime, s6Folders[i], s6FOVs[i], s6ROIs[i], allS6, TraceFound_Session7, TracePath_Session7, TraceImportNote, firstScaleSet)

        if (!TraceFound_Session6[i] || !TraceFound_Session7[i])
            allS1[][i] = NaN
            allS6[][i] = NaN
            TraceImportNote[i] += "Excluded from both averages: incomplete trace pair; "
        else
            // At each time point use only values available in BOTH sessions.
            allS1[][i] = (numtype(allS1[p][i]) == 0 && numtype(allS6[p][i]) == 0) ? allS1[p][i] : NaN
            allS6[][i] = (numtype(allS1[p][i]) == 0 && numtype(allS6[p][i]) == 0) ? allS6[p][i] : NaN
            pairedPoints = 0
            for (pointIndex = 0; pointIndex < nTime; pointIndex += 1)
                if (numtype(allS1[pointIndex][i]) == 0 && numtype(allS6[pointIndex][i]) == 0)
                    pairedPoints += 1
                endif
            endfor
            if (pairedPoints > 0)
                IncludedInAverage[i] = 1
                nIncluded += 1
            else
                TraceImportNote[i] += "Excluded: no paired finite trace samples; "
            endif
        endif
    endfor
    Print "Pos in at least one session, with paired finite traces: ", nIncluded

    // Keep a map from compact trace columns back to original CSV rows.
    Make/O/I/N=(nIncluded) MatchedTrace_CSVRow
    // Compact classification outputs align with retained trace columns.
    Make/O/T/N=(nIncluded, 2) MatchedResponsivity = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session6 = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session7 = ""
    SetDimLabel 1, 0, Session6, MatchedResponsivity
    SetDimLabel 1, 1, Session7, MatchedResponsivity
    Variable compactIndex = 0
    for (i = 0; i < nMatches; i += 1)
        if (IncludedInAverage[i])
            MatchedTrace_CSVRow[compactIndex] = i
            MatchedResponsivity[compactIndex][0] = class1[i]
            MatchedResponsivity[compactIndex][1] = class6[i]
            MatchedResponsivity_Session6[compactIndex] = class1[i]
            MatchedResponsivity_Session7[compactIndex] = class6[i]
            compactIndex += 1
        endif
    endfor

    // Physically remove excluded cell columns, working backwards.
    // Metadata waves retain their original CSV-row indexing.
    for (i = nMatches - 1; i >= 0; i -= 1)
        if (!IncludedInAverage[i])
            DeletePoints/M=1 i, 1, allS1, allS6
        endif
    endfor

    Variable traceMultiplier = S6S7_GetTraceMultiplier()
    allS1 *= traceMultiplier
    allS6 *= traceMultiplier

    S6S7_AverageAndSEM(allS1, kS6S7_S1AvgName, kS6S7_S1SEMName, "N_PerTimepoint_Session6")
    S6S7_AverageAndSEM(allS6, kS6S7_S6AvgName, kS6S7_S6SEMName, "N_PerTimepoint_Session7")

    Wave avgS1 = $kS6S7_S1AvgName
    Wave avgS6 = $kS6S7_S6AvgName
    Wave semS1 = $kS6S7_S1SEMName
    Wave semS6 = $kS6S7_S6SEMName
    SetScale/P x, DimOffset(allS1, 0), DimDelta(allS1, 0), WaveUnits(allS1, 0), avgS1, semS1
    SetScale/P x, DimOffset(allS6, 0), DimDelta(allS6, 0), WaveUnits(allS6, 0), avgS6, semS6

    Variable foundS1 = sum(TraceFound_Session6)
    Variable foundS6 = sum(TraceFound_Session7)
    Print "Matched rows in CSV: ", nMatches
    Print "Session 6 traces gathered: ", foundS1
    Print "Session 7 traces gathered: ", foundS6
    if (traceMultiplier == kS6S7_FrameRateHz)
        Print "MLSpike conversion applied: counts/frame multiplied by ", kS6S7_FrameRateHz, " Hz (output units: spikes/s)."
    else
        Print "Calcium scaling applied: multiplier = ", traceMultiplier
    endif
    Print "Results saved in " + outputPath

    SetDataFolder oldDF
    return 0
End


// Chooses the unit conversion from the configured analysis/file name.
Function S6S7_GetTraceMultiplier()
    String configuredName = kS7_CSVRoot + "S6_vs_S7:" + kS6S7_CSVFileName
    if (kS6S7_AutoDetectMLSpike && strsearch(configuredName, kS6S7_MLSpikeNameMarker, 0) >= 0)
        return kS6S7_FrameRateHz
    endif
    return kS6S7_CalciumMultiplier
End


// Finds the trace length from the first valid session-1 or session-6 entry.
Function S6S7_FindTraceLength(Wave/T s1Folders, Wave s1FOVs, Wave s1ROIs, Wave/T s6Folders, Wave s6FOVs, Wave s6ROIs)
    Variable i
    for (i = 0; i < numpnts(s1FOVs); i += 1)
        String path1 = S6S7_TracePath(s1Folders[i], s1FOVs[i])
        Wave/Z trace1 = $path1
        if (WaveExists(trace1) && s1ROIs[i] >= 0 && s1ROIs[i] < DimSize(trace1, 1))
            return DimSize(trace1, 0)
        endif

        String path6 = S6S7_TracePath(s6Folders[i], s6FOVs[i])
        Wave/Z trace6 = $path6
        if (WaveExists(trace6) && s6ROIs[i] >= 0 && s6ROIs[i] < DimSize(trace6, 1))
            return DimSize(trace6, 0)
        endif
    endfor
    return -1
End


// Copies one ROI column. Missing waves, invalid columns, and length mismatches
// remain NaN and are documented in TraceImportNote.
Function S6S7_CopyOneTrace(sessionNumber, matchIndex, nTime, folderName, fovNumber, roiColumn, outputWave, foundWave, pathWave, noteWave, firstScaleSet)
    Variable sessionNumber, matchIndex, nTime, fovNumber, roiColumn, firstScaleSet
    String folderName
    Wave outputWave, foundWave
    Wave/T pathWave, noteWave

    String tracePath = S6S7_TracePath(folderName, fovNumber)
    pathWave[matchIndex] = tracePath
    Wave/Z sourceTrace = $tracePath

    if (!WaveExists(sourceTrace))
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": wave missing; "
        return firstScaleSet
    endif
    if (DimSize(sourceTrace, 0) != nTime)
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": trace length mismatch; "
        return firstScaleSet
    endif
    if (roiColumn < 0 || roiColumn >= DimSize(sourceTrace, 1))
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": ROI column out of range; "
        return firstScaleSet
    endif

    outputWave[][matchIndex] = sourceTrace[p][roiColumn]
    foundWave[matchIndex] = 1

    if (!firstScaleSet)
        SetScale/P x, DimOffset(sourceTrace, 0), DimDelta(sourceTrace, 0), WaveUnits(sourceTrace, 0), outputWave
        firstScaleSet = 1
    else
        SetScale/P x, DimOffset(sourceTrace, 0), DimDelta(sourceTrace, 0), WaveUnits(sourceTrace, 0), outputWave
    endif
    return firstScaleSet
End


// Calculates the mean and sample SEM at every time point, ignoring NaNs.
Function S6S7_AverageAndSEM(Wave inputWave, String avgName, String semName, String nName)
    Variable nTime = DimSize(inputWave, 0)
    Variable nCells = DimSize(inputWave, 1)
    Make/O/D/N=(nTime) $avgName = NaN
    Make/O/D/N=(nTime) $semName = NaN
    Make/O/I/N=(nTime) $nName = 0
    Wave avgWave = $avgName
    Wave semWave = $semName
    Wave nWave = $nName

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


Function/S S6S7_TracePath(String folderName, Variable fovNumber)
    return "root:" + folderName + ":" + kS7_TracePrefix + num2istr(round(fovNumber))
End


// Each property uses its explicit eligibility mask and finite values in BOTH sessions.
// Values: rows = cells, column 0 = session 6, column 1 = session 7.
// CSVRow records the original zero-based CSV data-row index.
// Mean, SEM and N: point 0 = session 6, point 1 = session 7.
// SEM describes variation across cells, not across animals.
Function S6S7_PairedProperty(Wave first, Wave sixth, Wave eligible, String prefix)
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
    SetDimLabel 1, 0, Session6, values
    SetDimLabel 1, 1, Session7, values
    SetDimLabel 0, 0, Session6, means
    SetDimLabel 0, 1, Session7, means
    SetDimLabel 0, 0, Session6, sems
    SetDimLabel 0, 1, Session7, sems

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


// Invalid / missing classifications never count as NS.
Function S6S7_ValidClass(String label)
    return cmpstr(label, "Pos") == 0 || cmpstr(label, "Neg") == 0 || cmpstr(label, "NS") == 0
End
