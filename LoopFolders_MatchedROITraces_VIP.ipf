// VIP S1-defined cohorts. Replace the old procedure with this file; do not load
// both together (function names intentionally remain compatible).
// Outputs under root:MatchedROITraces:
//   '_Pos': S1 Pos; AI responsive-both; AvgAmp any valid S6, including NS.
//   '_Neg': S1 Neg; same rules. Cohorts do not overlap.
//   PairedResponsivity: all valid pairs, including S1 NS, for heatmaps.
// In every folder MatchedResponsivity aligns with MatchedTraces columns.
// AllValidResponsivity is the complete valid classification population, even
// if trace samples are missing. Use this, NOT the compact trace labels, for %.
// Property waves have their own *_CSVRow maps and can differ in cell count.
// Property means/SEM are across cells; inferential statistics remain in Python.
// Amplitudes and AI are retained as stored. Only traces receive MLSpike scaling.
#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3

// ============================================================================
// USER CONFIGURATION -- edit values in this block only
// ============================================================================

// Folder containing VIP_matched_cell_states_and_properties.csv.
StrConstant kMRT_CSVDirectory = "C:Users:Antonio:Dropbox:POSTDOC:Model_Learning:Same_Cell_Analysis:20260923_VIP_Hab_Ca_SameCell_VIP_transition_analysis:"
StrConstant kMRT_CSVFileName = "VIP_matched_cell_states_and_properties.csv"

// Igor trace-wave naming. The FOV number from the CSV is appended to this.
StrConstant kMRT_TraceWavePrefix = "QA_Norx2_AvgLoco"

// All imported metadata and generated waves are placed here.
StrConstant kMRT_OutputDataFolder = "MatchedROITraces"

// Unit conversion. If "MLSpike" occurs in the configured CSV directory or file
// name, spike counts/frame are multiplied by the frame rate to give spikes/s.
// Calcium analyses retain a multiplier of 1.
Constant kMRT_AutoDetectMLSpike = 1
StrConstant kMRT_MLSpikeNameMarker = "MLSpike"
Constant kMRT_FrameRateHz = 6.07
Constant kMRT_CalciumMultiplier = 1

// 1 updates existing output waves; 0 stops if the output folder exists.
Constant kMRT_OverwriteOutputFolder = 1

// CSV column names. These normally stay unchanged across matching analyses.
StrConstant kMRT_S1FolderColumn = "session1_folder"
StrConstant kMRT_S6FolderColumn = "session6_folder"
StrConstant kMRT_S1FOVColumn = "field_number_session1"
StrConstant kMRT_S6FOVColumn = "field_number_session6"
StrConstant kMRT_S1ROIColumn = "roi_data_row_session1"
StrConstant kMRT_S6ROIColumn = "roi_data_row_session6"

// Output wave names.
StrConstant kMRT_S1AllName = "MatchedTraces_Session1"
StrConstant kMRT_S6AllName = "MatchedTraces_Session6"
StrConstant kMRT_S1AvgName = "MatchedAvg_Session1"
StrConstant kMRT_S6AvgName = "MatchedAvg_Session6"
StrConstant kMRT_S1SEMName = "MatchedSEM_Session1"
StrConstant kMRT_S6SEMName = "MatchedSEM_Session6"

// ============================================================================
// MAIN FUNCTION
// Run GatherMatchedROITraces() after opening the PXP containing the QA waves.
// ============================================================================

// Run from any data folder. Reuses the configured output folders.
Function GatherMatchedROITraces()
    String oldDF = GetDataFolder(1)
    String basePath = "root:" + kMRT_OutputDataFolder
    if (DataFolderExists(basePath) && !kMRT_OverwriteOutputFolder)
        Print "Stopped: output folder already exists."
        return -1
    endif
    // Match the working Session 7 procedure: reuse folders and wave references.
    NewDataFolder/O $basePath
    Print "Starting VIP gathering in " + basePath
    Variable status
    status = MRT_GatherVIPGroup(basePath + ":'_Pos'", 1)
    if (status == 0)
        status = MRT_GatherVIPGroup(basePath + ":'_Neg'", -1)
    endif
    if (status == 0)
        status = MRT_GatherVIPGroup(basePath + ":PairedResponsivity", 0)
    endif
    Print "VIP gather return code: ", status
    if (DataFolderExists(oldDF))
        SetDataFolder oldDF
    else
        SetDataFolder root:
    endif
    return status
End

// mode: 1 = S1 Pos, -1 = S1 Neg, 0 = all valid pairs for heatmaps.
Function MRT_GatherVIPGroup(String outputPath, Variable mode)
    String oldDF = GetDataFolder(1)

    // Reuse folders exactly as in the working S7 procedure.
    NewDataFolder/O $outputPath
    if (!DataFolderExists(outputPath))
        Abort "Could not create destination folder: " + outputPath
    endif
    DFREF destinationDF = $outputPath
    SetDataFolder destinationDF
    Print "Processing " + GetDataFolder(1)

    NewPath/Q/O MRTCSVPath, kMRT_CSVDirectory
    if (V_flag != 0)
        SetDataFolder oldDF
        Print "Stopped: CSV directory was not found: " + kMRT_CSVDirectory
        return -1
    endif

    SetDataFolder destinationDF
    if (cmpstr(GetDataFolder(1), GetDataFolder(1, destinationDF)) != 0)
        Abort "Destination folder was not selected; CSV import cancelled."
    endif
    LoadWave/O/J/D/W/A/K=0/P=MRTCSVPath kMRT_CSVFileName
    Variable importedWaveCount = V_flag
    Print "CSV columns loaded: ", importedWaveCount
    Print "CSV destination: " + GetDataFolder(1)
    if (importedWaveCount <= 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV could not be imported."
        return -1
    endif

    Wave/T/Z s1Folders = $kMRT_S1FolderColumn
    Wave/T/Z s6Folders = $kMRT_S6FolderColumn
    Wave/Z s1FOVs = $kMRT_S1FOVColumn
    Wave/Z s6FOVs = $kMRT_S6FOVColumn
    Wave/Z s1ROIs = $kMRT_S1ROIColumn
    Wave/Z s6ROIs = $kMRT_S6ROIColumn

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

    Variable nTime = MRT_FindTraceLength(s1Folders, s1FOVs, s1ROIs, s6Folders, s6FOVs, s6ROIs)
    if (nTime <= 0)
        SetDataFolder oldDF
        Print "Stopped: no configured trace wave and ROI column could be found."
        return -1
    endif

    Make/O/D/N=(nTime, nMatches) $kMRT_S1AllName = NaN
    Make/O/D/N=(nTime, nMatches) $kMRT_S6AllName = NaN
    Make/O/B/U/N=(nMatches) TraceFound_Session1 = 0
    Make/O/B/U/N=(nMatches) TraceFound_Session6 = 0
    Make/O/T/N=(nMatches) TracePath_Session1 = ""
    Make/O/T/N=(nMatches) TracePath_Session6 = ""
    Make/O/T/N=(nMatches) TraceImportNote = ""

    Wave allS1 = $kMRT_S1AllName
    Wave allS6 = $kMRT_S6AllName

    // Read explicit labels exported by the updated matching notebook.
    // Main groups use S1 classification; heatmap includes all valid pairs.
    Wave/T/Z class1 = responsivity_class_session1
    Wave/T/Z class6 = responsivity_class_session6
    Wave/Z ai1 = AI_NoOpto_session1
    Wave/Z amp1 = AvgAmp_NoOpto_session1
    Wave/Z ai6 = AI_NoOpto_session6
    Wave/Z amp6 = AvgAmp_NoOpto_session6

    if (!WaveExists(class1) || !WaveExists(class6))
        SetDataFolder oldDF
        Print "Stopped: responsivity_class_session1/session6 missing. Use CSV from updated notebook."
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
        validClasses = MRT_ValidClass(class1[labelRow]) && MRT_ValidClass(class6[labelRow])
        EligibleForTraces[labelRow] = validClasses && (mode == 0 || (mode == 1 && cmpstr(class1[labelRow], "Pos") == 0) || (mode == -1 && cmpstr(class1[labelRow], "Neg") == 0))
        EligibleForAI[labelRow] = EligibleForTraces[labelRow] && cmpstr(class1[labelRow], "NS") != 0 && cmpstr(class6[labelRow], "NS") != 0
        EligibleForAI[labelRow] = EligibleForAI[labelRow] && numtype(ai1[labelRow]) == 0 && numtype(ai6[labelRow]) == 0 && abs(ai1[labelRow]) <= 1 && abs(ai6[labelRow]) <= 1
    endfor

    // AI: S1 cohort and responsive S6. Amplitude: S1 cohort, including S6 NS.
    // Property eligibility is independent of whether the traces can be loaded.
    if (mode != 0)
        MRT_PairedProperty(ai1, ai6, EligibleForAI, "MatchedAI")
        MRT_PairedProperty(amp1, amp6, EligibleForTraces, "MatchedAvgAmp")
    endif

    // Responsivity population is independent of trace/property availability.
    // AllValid rows use original CSV row indices, even when a trace is missing.
    Variable nValid = 0, r, c, validIndex = 0
    for (labelRow = 0; labelRow < nMatches; labelRow += 1)
        if (MRT_ValidClass(class1[labelRow]) && MRT_ValidClass(class6[labelRow]))
            nValid += 1
        endif
    endfor
    Make/O/T/N=(nValid, 2) AllValidResponsivity = ""
    Make/O/I/N=(nValid) AllValidResponsivity_CSVRow
    Make/O/I/N=(3, 3) ResponsivityTransitionCounts = 0
    Make/O/D/N=(3, 2) ResponsivityPercent = NaN
    SetDimLabel 1, 0, Session1, AllValidResponsivity, ResponsivityPercent
    SetDimLabel 1, 1, Session6, AllValidResponsivity, ResponsivityPercent
    for (labelRow = 0; labelRow < nMatches; labelRow += 1)
        if (MRT_ValidClass(class1[labelRow]) && MRT_ValidClass(class6[labelRow]))
            AllValidResponsivity[validIndex][0] = class1[labelRow]
            AllValidResponsivity[validIndex][1] = class6[labelRow]
            AllValidResponsivity_CSVRow[validIndex] = labelRow
            r = MRT_ClassIndex(class1[labelRow])
            c = MRT_ClassIndex(class6[labelRow])
            ResponsivityTransitionCounts[r][c] += 1
            validIndex += 1
        endif
    endfor
    SetDimLabel 0, 0, Pos, ResponsivityTransitionCounts, ResponsivityPercent
    SetDimLabel 0, 1, Neg, ResponsivityTransitionCounts, ResponsivityPercent
    SetDimLabel 0, 2, NS, ResponsivityTransitionCounts, ResponsivityPercent
    SetDimLabel 1, 0, Pos, ResponsivityTransitionCounts
    SetDimLabel 1, 1, Neg, ResponsivityTransitionCounts
    SetDimLabel 1, 2, NS, ResponsivityTransitionCounts
    if (nValid > 0)
        for (r = 0; r < 3; r += 1)
            ResponsivityPercent[r][0] = 100 * (ResponsivityTransitionCounts[r][0] + ResponsivityTransitionCounts[r][1] + ResponsivityTransitionCounts[r][2]) / nValid
            ResponsivityPercent[r][1] = 100 * (ResponsivityTransitionCounts[0][r] + ResponsivityTransitionCounts[1][r] + ResponsivityTransitionCounts[2][r]) / nValid
        endfor
    endif

    Make/O/B/U/N=(nMatches) IncludedInAverage = 0
    Variable firstScaleSet = 0
    Variable i, nIncluded = 0, pointIndex, pairedPoints
    for (i = 0; i < nMatches; i += 1)
        if (!EligibleForTraces[i])
            TraceImportNote[i] = "Excluded: Invalid/unknown classification or not in the configured S1 cohort."
            continue
        endif

        firstScaleSet = MRT_CopyOneTrace(1, i, nTime, s1Folders[i], s1FOVs[i], s1ROIs[i], allS1, TraceFound_Session1, TracePath_Session1, TraceImportNote, firstScaleSet)
        firstScaleSet = MRT_CopyOneTrace(6, i, nTime, s6Folders[i], s6FOVs[i], s6ROIs[i], allS6, TraceFound_Session6, TracePath_Session6, TraceImportNote, firstScaleSet)

        if (!TraceFound_Session1[i] || !TraceFound_Session6[i])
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
    Print "Cohort mode (1 Pos, -1 Neg, 0 all valid), paired finite traces: ", mode, nIncluded

    // Keep a map from compact trace columns back to original CSV rows.
    Make/O/I/N=(nIncluded) MatchedTrace_CSVRow
    // Compact classification outputs align with retained trace columns.
    Make/O/T/N=(nIncluded, 2) MatchedResponsivity = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session1 = ""
    Make/O/T/N=(nIncluded) MatchedResponsivity_Session6 = ""
    SetDimLabel 1, 0, Session1, MatchedResponsivity
    SetDimLabel 1, 1, Session6, MatchedResponsivity
    Variable compactIndex = 0
    for (i = 0; i < nMatches; i += 1)
        if (IncludedInAverage[i])
            MatchedTrace_CSVRow[compactIndex] = i
            MatchedResponsivity[compactIndex][0] = class1[i]
            MatchedResponsivity[compactIndex][1] = class6[i]
            MatchedResponsivity_Session1[compactIndex] = class1[i]
            MatchedResponsivity_Session6[compactIndex] = class6[i]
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

    Variable traceMultiplier = MRT_GetTraceMultiplier()
    allS1 *= traceMultiplier
    allS6 *= traceMultiplier

    MRT_AverageAndSEM(allS1, kMRT_S1AvgName, kMRT_S1SEMName, "N_PerTimepoint_Session1")
    MRT_AverageAndSEM(allS6, kMRT_S6AvgName, kMRT_S6SEMName, "N_PerTimepoint_Session6")

    Wave avgS1 = $kMRT_S1AvgName
    Wave avgS6 = $kMRT_S6AvgName
    Wave semS1 = $kMRT_S1SEMName
    Wave semS6 = $kMRT_S6SEMName
    SetScale/P x, DimOffset(allS1, 0), DimDelta(allS1, 0), WaveUnits(allS1, 0), avgS1, semS1
    SetScale/P x, DimOffset(allS6, 0), DimDelta(allS6, 0), WaveUnits(allS6, 0), avgS6, semS6

    Variable foundS1 = sum(TraceFound_Session1)
    Variable foundS6 = sum(TraceFound_Session6)
    Print "Matched rows in CSV: ", nMatches
    Print "Session 1 traces gathered: ", foundS1
    Print "Session 6 traces gathered: ", foundS6
    if (traceMultiplier == kMRT_FrameRateHz)
        Print "MLSpike conversion applied: counts/frame multiplied by ", kMRT_FrameRateHz, " Hz (output units: spikes/s)."
    else
        Print "Calcium scaling applied: multiplier = ", traceMultiplier
    endif
    Print "Results saved in " + outputPath

    SetDataFolder oldDF
    return 0
End


// Chooses the unit conversion from the configured analysis/file name.
Function MRT_GetTraceMultiplier()
    String configuredName = kMRT_CSVDirectory + kMRT_CSVFileName
    if (kMRT_AutoDetectMLSpike && strsearch(configuredName, kMRT_MLSpikeNameMarker, 0) >= 0)
        return kMRT_FrameRateHz
    endif
    return kMRT_CalciumMultiplier
End


// Finds the trace length from the first valid session-1 or session-6 entry.
Function MRT_FindTraceLength(Wave/T s1Folders, Wave s1FOVs, Wave s1ROIs, Wave/T s6Folders, Wave s6FOVs, Wave s6ROIs)
    Variable i
    for (i = 0; i < numpnts(s1FOVs); i += 1)
        String path1 = MRT_TracePath(s1Folders[i], s1FOVs[i])
        Wave/Z trace1 = $path1
        if (WaveExists(trace1) && s1ROIs[i] >= 0 && s1ROIs[i] < DimSize(trace1, 1))
            return DimSize(trace1, 0)
        endif

        String path6 = MRT_TracePath(s6Folders[i], s6FOVs[i])
        Wave/Z trace6 = $path6
        if (WaveExists(trace6) && s6ROIs[i] >= 0 && s6ROIs[i] < DimSize(trace6, 1))
            return DimSize(trace6, 0)
        endif
    endfor
    return -1
End


// Copies one ROI column. Missing waves, invalid columns, and length mismatches
// remain NaN and are documented in TraceImportNote.
Function MRT_CopyOneTrace(sessionNumber, matchIndex, nTime, folderName, fovNumber, roiColumn, outputWave, foundWave, pathWave, noteWave, firstScaleSet)
    Variable sessionNumber, matchIndex, nTime, fovNumber, roiColumn, firstScaleSet
    String folderName
    Wave outputWave, foundWave
    Wave/T pathWave, noteWave

    String tracePath = MRT_TracePath(folderName, fovNumber)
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
Function MRT_AverageAndSEM(Wave inputWave, String avgName, String semName, String nName)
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


Function/S MRT_TracePath(String folderName, Variable fovNumber)
    return "root:" + folderName + ":" + kMRT_TraceWavePrefix + num2istr(round(fovNumber))
End


// Each property uses its explicit eligibility mask and finite values in BOTH sessions.
// Values: rows = cells, column 0 = session 1, column 1 = session 6.
// CSVRow records the original zero-based CSV data-row index.
// Mean, SEM and N: point 0 = session 1, point 1 = session 6.
// SEM describes variation across cells, not across animals.
Function MRT_PairedProperty(Wave first, Wave sixth, Wave eligible, String prefix)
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


// Invalid / missing classifications never count as NS.
Function MRT_ValidClass(String label)
    return cmpstr(label, "Pos") == 0 || cmpstr(label, "Neg") == 0 || cmpstr(label, "NS") == 0
End

// Index order for counts and percentage waves: Pos, Neg, NS.
Function MRT_ClassIndex(String label)
    if (cmpstr(label, "Pos") == 0)
        return 0
    elseif (cmpstr(label, "Neg") == 0)
        return 1
    elseif (cmpstr(label, "NS") == 0)
        return 2
    endif
    return -1
End
