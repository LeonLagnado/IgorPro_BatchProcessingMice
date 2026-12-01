#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3

// ============================================================================
// USER CONFIGURATION -- edit values in this block only
// ============================================================================

// Folder containing the matched-cell CSV produced by the Python analysis.
StrConstant kMRTClass_CSVDirectory = "C:Users:Antonio:Dropbox:POSTDOC:Model_Learning:Same_Cell_Analysis:20260922_PC_Rew_Ca_SameCell_roi_matching:"
StrConstant kMRTClass_CSVFileName = "matched_roi_property_and_responsivity_changes.csv"

// Trace waves are searched in this order. The FOV number is appended to each
// prefix, for example QA_Norx2_AvgDec4. All three waves may exist, but a given
// ROI column must contain numerical trace data in exactly one of them.
StrConstant kMRTClass_TraceWavePrefixes = "QA_Norx2_AvgDec;QA_Norx2_AvgInc;QA_Norx2_AvgNS;"
StrConstant kMRTClass_TraceClassLabels = "Dec;Inc;NS;"

// All imported metadata and generated waves are placed here.
StrConstant kMRTClass_OutputDataFolder = "MatchedROITraces_DecIncNS"

// Unit conversion. If "MLSpike" occurs in the configured CSV directory or file
// name, spike counts/frame are multiplied by the frame rate to give spikes/s.
// Calcium analyses retain a multiplier of 1.
Constant kMRTClass_AutoDetectMLSpike = 1
StrConstant kMRTClass_MLSpikeNameMarker = "MLSpike"
Constant kMRTClass_FrameRateHz = 6.07
Constant kMRTClass_CalciumMultiplier = 1

// 1 replaces a previous output folder; 0 stops rather than replacing it.
Constant kMRTClass_OverwriteOutputFolder = 1

// CSV column names. These normally stay unchanged across matching analyses.
StrConstant kMRTClass_S1FolderColumn = "session1_folder"
StrConstant kMRTClass_S6FolderColumn = "session6_folder"
StrConstant kMRTClass_S1FOVColumn = "field_number_session1"
StrConstant kMRTClass_S6FOVColumn = "field_number_session6"
StrConstant kMRTClass_S1ROIColumn = "roi_data_row_session1"
StrConstant kMRTClass_S6ROIColumn = "roi_data_row_session6"

// Output wave names.
StrConstant kMRTClass_S1AllName = "MatchedTraces_Session1"
StrConstant kMRTClass_S6AllName = "MatchedTraces_Session6"
StrConstant kMRTClass_S1AvgName = "MatchedAvg_Session1"
StrConstant kMRTClass_S6AvgName = "MatchedAvg_Session6"
StrConstant kMRTClass_S1SEMName = "MatchedSEM_Session1"
StrConstant kMRTClass_S6SEMName = "MatchedSEM_Session6"

// ============================================================================
// MAIN FUNCTION
// Run GatherMatchedROITraces_DecIncNS() after opening the PXP containing the QA waves.
// ============================================================================

Function GatherMatchedROITraces_DecIncNS()
    String oldDF = GetDataFolder(1)
    String outputPath = "root:" + kMRTClass_OutputDataFolder

    if (DataFolderExists(outputPath))
        if (!kMRTClass_OverwriteOutputFolder)
            Print "Stopped: " + outputPath + " already exists."
            return -1
        endif
        KillDataFolder/Z $outputPath
    endif

    NewDataFolder/O $outputPath
    SetDataFolder $outputPath

    NewPath/Q/O MRTCSVPath, kMRTClass_CSVDirectory
    if (V_flag != 0)
        SetDataFolder oldDF
        Print "Stopped: CSV directory was not found: " + kMRTClass_CSVDirectory
        return -1
    endif

    LoadWave/J/D/W/A/K=0/P=MRTCSVPath kMRTClass_CSVFileName
    if (V_flag <= 0)
        SetDataFolder oldDF
        Print "Stopped: the CSV could not be imported."
        return -1
    endif

    Wave/T/Z s1Folders = $kMRTClass_S1FolderColumn
    Wave/T/Z s6Folders = $kMRTClass_S6FolderColumn
    Wave/Z s1FOVs = $kMRTClass_S1FOVColumn
    Wave/Z s6FOVs = $kMRTClass_S6FOVColumn
    Wave/Z s1ROIs = $kMRTClass_S1ROIColumn
    Wave/Z s6ROIs = $kMRTClass_S6ROIColumn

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

    Variable nTime = MRTClass_FindTraceLength(s1Folders, s1FOVs, s1ROIs, s6Folders, s6FOVs, s6ROIs)
    if (nTime <= 0)
        SetDataFolder oldDF
        Print "Stopped: no unique class-specific trace wave and valid ROI column could be found."
        return -1
    endif

    Make/O/D/N=(nTime, nMatches) $kMRTClass_S1AllName = NaN
    Make/O/D/N=(nTime, nMatches) $kMRTClass_S6AllName = NaN
    Make/O/B/U/N=(nMatches) TraceFound_Session1 = 0
    Make/O/B/U/N=(nMatches) TraceFound_Session6 = 0
    Make/O/T/N=(nMatches) TracePath_Session1 = ""
    Make/O/T/N=(nMatches) TracePath_Session6 = ""
    Make/O/T/N=(nMatches) TraceClass_Session1 = ""
    Make/O/T/N=(nMatches) TraceClass_Session6 = ""
    Make/O/T/N=(nMatches) TraceImportNote = ""

    Wave allS1 = $kMRTClass_S1AllName
    Wave allS6 = $kMRTClass_S6AllName

    Variable firstScaleSet = 0
    Variable i
    for (i = 0; i < nMatches; i += 1)
        firstScaleSet = MRTClass_CopyOneTrace(1, i, nTime, s1Folders[i], s1FOVs[i], s1ROIs[i], allS1, TraceFound_Session1, TracePath_Session1, TraceClass_Session1, TraceImportNote, firstScaleSet)
        firstScaleSet = MRTClass_CopyOneTrace(6, i, nTime, s6Folders[i], s6FOVs[i], s6ROIs[i], allS6, TraceFound_Session6, TracePath_Session6, TraceClass_Session6, TraceImportNote, firstScaleSet)
    endfor

    Variable traceMultiplier = MRTClass_GetTraceMultiplier()
    allS1 *= traceMultiplier
    allS6 *= traceMultiplier

    MRTClass_AverageAndSEM(allS1, kMRTClass_S1AvgName, kMRTClass_S1SEMName, "N_PerTimepoint_Session1")
    MRTClass_AverageAndSEM(allS6, kMRTClass_S6AvgName, kMRTClass_S6SEMName, "N_PerTimepoint_Session6")

    Wave avgS1 = $kMRTClass_S1AvgName
    Wave avgS6 = $kMRTClass_S6AvgName
    Wave semS1 = $kMRTClass_S1SEMName
    Wave semS6 = $kMRTClass_S6SEMName
    SetScale/P x, DimOffset(allS1, 0), DimDelta(allS1, 0), WaveUnits(allS1, 0), avgS1, semS1
    SetScale/P x, DimOffset(allS6, 0), DimDelta(allS6, 0), WaveUnits(allS6, 0), avgS6, semS6

    Variable foundS1 = sum(TraceFound_Session1)
    Variable foundS6 = sum(TraceFound_Session6)
    Variable ambiguousS1 = MRTClass_CountTextMatches(TraceImportNote, "S1: multiple class waves")
    Variable ambiguousS6 = MRTClass_CountTextMatches(TraceImportNote, "S6: multiple class waves")

    Print "Matched rows in CSV: ", nMatches
    Print "Session 1 traces gathered: ", foundS1
    Print "Session 6 traces gathered: ", foundS6
    Print "Session 1 ambiguous class lookups rejected: ", ambiguousS1
    Print "Session 6 ambiguous class lookups rejected: ", ambiguousS6
    if (traceMultiplier == kMRTClass_FrameRateHz)
        Print "MLSpike conversion applied: counts/frame multiplied by ", kMRTClass_FrameRateHz, " Hz (output units: spikes/s)."
    else
        Print "Calcium scaling applied: multiplier = ", traceMultiplier
    endif
    Print "Results saved in " + outputPath

    SetDataFolder oldDF
    return 0
End


// Chooses the unit conversion from the configured analysis/file name.
Function MRTClass_GetTraceMultiplier()
    String configuredName = kMRTClass_CSVDirectory + kMRTClass_CSVFileName
    if (kMRTClass_AutoDetectMLSpike && strsearch(configuredName, kMRTClass_MLSpikeNameMarker, 0) >= 0)
        return kMRTClass_FrameRateHz
    endif
    return kMRTClass_CalciumMultiplier
End


// Finds the trace length from the first entry whose ROI column contains data
// in exactly one of the three class-specific waves.
Function MRTClass_FindTraceLength(Wave/T s1Folders, Wave s1FOVs, Wave s1ROIs, Wave/T s6Folders, Wave s6FOVs, Wave s6ROIs)
    Variable i
    for (i = 0; i < numpnts(s1FOVs); i += 1)
        String path1 = MRTClass_ResolveTracePath(s1Folders[i], s1FOVs[i], s1ROIs[i])
        if (strlen(path1) > 0 && strsearch(path1, "!AMBIGUOUS!", 0) != 0)
            Wave/Z trace1 = $path1
            if (WaveExists(trace1))
                return DimSize(trace1, 0)
            endif
        endif

        String path6 = MRTClass_ResolveTracePath(s6Folders[i], s6FOVs[i], s6ROIs[i])
        if (strlen(path6) > 0 && strsearch(path6, "!AMBIGUOUS!", 0) != 0)
            Wave/Z trace6 = $path6
            if (WaveExists(trace6))
                return DimSize(trace6, 0)
            endif
        endif
    endfor
    return -1
End


// Copies one ROI column from the one and only one class-specific trace wave.
// Missing, ambiguous, invalid and length-mismatched entries remain NaN.
Function MRTClass_CopyOneTrace(sessionNumber, matchIndex, nTime, folderName, fovNumber, roiColumn, outputWave, foundWave, pathWave, classWave, noteWave, firstScaleSet)
    Variable sessionNumber, matchIndex, nTime, fovNumber, roiColumn, firstScaleSet
    String folderName
    Wave outputWave, foundWave
    Wave/T pathWave, classWave, noteWave

    String tracePath = MRTClass_ResolveTracePath(folderName, fovNumber, roiColumn)
    pathWave[matchIndex] = tracePath

    if (strlen(tracePath) == 0)
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": no numerical ROI trace in Dec, Inc or NS; "
        return firstScaleSet
    endif
    if (strsearch(tracePath, "!AMBIGUOUS!", 0) == 0)
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": multiple class waves found and rejected: " + tracePath + "; "
        return firstScaleSet
    endif

    Wave/Z sourceTrace = $tracePath
    if (!WaveExists(sourceTrace))
        noteWave[matchIndex] += "S" + num2istr(sessionNumber) + ": resolved wave missing; "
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
    classWave[matchIndex] = MRTClass_TraceClassFromPath(tracePath)

    SetScale/P x, DimOffset(sourceTrace, 0), DimDelta(sourceTrace, 0), WaveUnits(sourceTrace, 0), outputWave
    firstScaleSet = 1
    return firstScaleSet
End


// Searches the requested ROI column in Dec, Inc and NS. Existing waves whose
// ROI column is absent or entirely NaN are not counted as matches. A special
// string is returned if the ROI contains numerical data in multiple classes.
Function/S MRTClass_ResolveTracePath(String folderName, Variable fovNumber, Variable roiColumn)
    Variable i, nFound = 0
    String prefix, candidatePath
    String firstPath = ""
    String foundPaths = ""

    for (i = 0; i < ItemsInList(kMRTClass_TraceWavePrefixes); i += 1)
        prefix = StringFromList(i, kMRTClass_TraceWavePrefixes)
        candidatePath = "root:" + folderName + ":" + prefix + num2istr(round(fovNumber))
        Wave/Z candidate = $candidatePath
        if (WaveExists(candidate))
            if (MRTClass_ColumnHasNumericData(candidate, roiColumn))
                nFound += 1
                foundPaths += candidatePath + ", "
                if (nFound == 1)
                    firstPath = candidatePath
                endif
            endif
        endif
    endfor

    if (nFound == 0)
        return ""
    endif
    if (nFound == 1)
        return firstPath
    endif
    return "!AMBIGUOUS! " + foundPaths
End


// True when the requested ROI column exists and contains at least one finite
// numerical sample. An all-NaN column represents absence from that class.
Function MRTClass_ColumnHasNumericData(Wave inputWave, Variable roiColumn)
    if (roiColumn < 0 || roiColumn >= DimSize(inputWave, 1))
        return 0
    endif

    Variable pnt
    for (pnt = 0; pnt < DimSize(inputWave, 0); pnt += 1)
        if (numtype(inputWave[pnt][roiColumn]) == 0)
            return 1
        endif
    endfor
    return 0
End


// Returns Dec, Inc or NS for the resolved source wave.
Function/S MRTClass_TraceClassFromPath(String tracePath)
    Variable i
    String prefix
    for (i = 0; i < ItemsInList(kMRTClass_TraceWavePrefixes); i += 1)
        prefix = StringFromList(i, kMRTClass_TraceWavePrefixes)
        if (strsearch(tracePath, prefix, 0) >= 0)
            return StringFromList(i, kMRTClass_TraceClassLabels)
        endif
    endfor
    return ""
End


// Counts rows containing a diagnostic phrase.
Function MRTClass_CountTextMatches(Wave/T textWave, String searchText)
    Variable i, n = 0
    for (i = 0; i < numpnts(textWave); i += 1)
        if (strsearch(textWave[i], searchText, 0) >= 0)
            n += 1
        endif
    endfor
    return n
End


// Calculates the mean and sample SEM at every time point, ignoring NaNs.
Function MRTClass_AverageAndSEM(Wave inputWave, String avgName, String semName, String nName)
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

