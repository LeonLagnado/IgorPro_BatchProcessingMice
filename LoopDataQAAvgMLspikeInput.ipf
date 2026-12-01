#pragma rtGlobals=3

// Pool time-by-ROI waves by length, without responsivity or legacy corrections.
// Outputs remain TIME x ROI. Transpose for TIFF export if your exporter does
// not already do so: Artemis expects TIFF rows = ROIs, columns = time.
Function LoopDataQAAvgMLspikeInput()
    // EDIT THESE SETTINGS
    String FolderSearch = "Sess6_20261106_RevOptoPV5"       // folder-name prefix; searched recursively
    String WaveSearch = "QA_Nor_ori*"
    String CellLabel = "RevOptoPV"
    Variable TrimReward = 0   // 1 = trim reward QA/Loco/timewaves in place before pooling
    Variable MLFactor = 1
    Variable ExpectedDt = 0.1647
    Variable DtTolerance = 0.0001

    DFREF originalDFR = GetDataFolderDFR()
    String folderList = LDQAMLFolderList("root:", FolderSearch, 0)
    folderList = SortList(folderList,";",16)
    String folderPath, names, qaName, sourcePath, outName, suffix
    String sourceList = ""
    Variable i,j,g,c,nRows,nCols,nGroups=0,nSources=0,found,idx,totalCols,offset
    Variable dt, invalidWaves=0
    Make/FREE/D/N=0 lengths

    // Reward preflight across every selected folder before replacing sources.
    String trimError
    Variable trimPass
    if(TrimReward)
        for(trimPass=0;trimPass<2;trimPass+=1)
            for(i=0;i<ItemsInList(folderList);i+=1)
                trimError=LDQAMLTrimRewardFolder(StringFromList(i,folderList),WaveSearch,trimPass)
                if(strlen(trimError)>0)
                    SetDataFolder originalDFR
                    Abort trimError
                endif
            endfor
        endfor
    endif

    // First pass: collect and validate all source matrices before writing outputs.
    for(i=0;i<ItemsInList(folderList);i+=1)
        folderPath = StringFromList(i,folderList)
        SetDataFolder $folderPath
        names = SortList(WaveList(WaveSearch,";",""),";",16)
        for(j=0;j<ItemsInList(names);j+=1)
            qaName = StringFromList(j,names)
            sourcePath = folderPath+qaName
            Wave/Z sourceQA = $sourcePath
            if(!WaveExists(sourceQA))
                continue
            endif
            if(WaveDims(sourceQA)!=2 || DimSize(sourceQA,0)<1 || DimSize(sourceQA,1)<1)
                SetDataFolder originalDFR
                Abort "Expected a nonempty time-by-ROI matrix: "+sourcePath
            endif
            dt = DimDelta(sourceQA,0)
            if(numtype(dt)!=0 || abs(dt-ExpectedDt)>DtTolerance)
                SetDataFolder originalDFR
                Abort "Unexpected sampling interval: "+sourcePath+"; dt="+num2str(dt)
            endif
            // Preserve all ROI columns; Artemis explicitly skips nonfinite traces.
            WaveStats/Q sourceQA
            if(V_numNaNs>0 || V_numINFs>0)
                invalidWaves+=1
                Print "Nonfinite samples retained (ROI numbering preserved): "+sourcePath
            endif
            nRows = DimSize(sourceQA,0)
            found = 0
            for(g=0;g<nGroups;g+=1)
                if(lengths[g]==nRows)
                    found=1
                    break
                endif
            endfor
            if(!found)
                Redimension/N=(nGroups+1) lengths
                lengths[nGroups]=nRows
                nGroups+=1
            endif
            sourceList += sourcePath+";"
            nSources+=1
        endfor
    endfor
    SetDataFolder originalDFR
    if(nSources==0)
        Abort "No matching QA waves found."
    endif
    Sort lengths,lengths

    // Avoid mixing outputs of different searches and avoid overwriting reruns.
    NewDataFolder/O root:MLSpikeInputs
    String runName = CleanupName(CellLabel+"_"+FolderSearch,0)
    String runBase = runName
    Variable runNumber=2
    do
        if(!DataFolderExists("root:MLSpikeInputs:"+runName))
            break
        endif
        runName = runBase+"_"+num2str(runNumber)
        runNumber+=1
    while(1)
    NewDataFolder/S $("root:MLSpikeInputs:"+runName)
    DFREF outputDFR = GetDataFolderDFR()
    String outputPath = GetDataFolder(1)
    Make/O/D/N=(nGroups) GroupLength, GroupCells
    Make/O/T/N=(nGroups) GroupWaveName
    Wave groupLength = GroupLength
    Wave groupCells = GroupCells
    Wave/T groupNames = GroupWaveName

    // a = shortest group, then b, c, ... z, aa, ab, ...
    for(g=0;g<nGroups;g+=1)
        nRows=lengths[g]
        totalCols=0
        for(i=0;i<nSources;i+=1)
            Wave sourceQA = $StringFromList(i,sourceList)
            if(DimSize(sourceQA,0)==nRows)
                totalCols+=DimSize(sourceQA,1)
            endif
        endfor
        suffix=LDQAMLLetters(g)
        outName=CleanupName("QA_Norx2_AvgAll_"+CellLabel+"_"+FolderSearch+suffix,0)
        Make/O/D/N=(nRows,totalCols) $outName
        Wave pooled=$outName
        Make/O/T/N=(totalCols) $("Source_"+suffix)
        Make/O/D/N=(totalCols) $("ROI_"+suffix)
        Wave/T sourceMap=$("Source_"+suffix)
        Wave roiMap=$("ROI_"+suffix)
        offset=0
        for(i=0;i<nSources;i+=1)
            sourcePath=StringFromList(i,sourceList)
            Wave sourceQA=$sourcePath
            if(DimSize(sourceQA,0)!=nRows)
                continue
            endif
            nCols=DimSize(sourceQA,1)
            for(c=0;c<nCols;c+=1)
                idx=offset+c
                pooled[][idx]=sourceQA[p][c]*MLFactor
                sourceMap[idx]=sourcePath
                roiMap[idx]=c  // original Igor column, zero-based
            endfor
            offset+=nCols
        endfor
        // Set the nominal MLSpike sampling interval; tolerate acquisition rounding.
        SetScale/P x,0,ExpectedDt,pooled
        Note pooled,"Time x ROI; all cells; no responsivity filtering; no padding; MLFactor="+num2str(MLFactor)
        groupLength[g]=nRows
        groupCells[g]=totalCols
        groupNames[g]=outName
        Print outName+": "+num2str(nRows)+" time points, "+num2str(totalCols)+" ROIs"
    endfor
    SetDataFolder originalDFR
    Print "Saved in "+outputPath
    Print num2str(invalidWaves)+" source waves contained nonfinite samples; these columns were retained."
End

// Include descendants of matching folders, but each folder only once.
// Never scan this function's own output tree.
Function/S LDQAMLFolderList(parentPath, prefix, inheritedMatch)
    String parentPath,prefix
    Variable inheritedMatch
    DFREF parentDFR=$parentPath
    Variable i,n=CountObjectsDFR(parentDFR,4),selected
    String result="",name,childPath
    for(i=0;i<n;i+=1)
        name=GetIndexedObjNameDFR(parentDFR,4,i)
        if(cmpstr(parentPath,"root:")==0 && cmpstr(name,"MLSpikeInputs")==0)
            continue
        endif
        DFREF childDFR=parentDFR:$name
        childPath=GetDataFolder(1,childDFR)
        selected=inheritedMatch || StringMatch(name,prefix+"*")
        if(selected)
            result+=childPath+";"
        endif
        result+=LDQAMLFolderList(childPath,prefix,selected)
    endfor
    return result
End

Function/S LDQAMLLetters(index)
    Variable index
    String result=""
    Variable n=index+1,remainder
    do
        remainder=mod(n-1,26)
        result=num2char(97+remainder)+result
        n=floor((n-1)/26)
    while(n>0)
    return result
End

// Each orientation uses its OWN original timex_oriX for all three signals.
Function/S LDQAMLTrimRewardFolder(folderPath, waveSearch, commit)
    String folderPath,waveSearch
    Variable commit
    DFREF callerDFR=GetDataFolderDFR()
    SetDataFolder $folderPath
    String qaList=SortList(WaveList(waveSearch,";",""),";",16)
    Variable nQA=ItemsInList(qaList),j,k,allMarked=1,anyMarked=0
    String name,suffix,locoName,timeName,timexName,originalList="",timeNames="",edgeNames=""
    if(nQA==0)
        SetDataFolder callerDFR
        return ""
    endif
    for(j=0;j<nQA;j+=1)
        Wave markedQA=$StringFromList(j,qaList)
        Variable marked=strsearch(note(markedQA),"LDQAML_REWARD_TRIMMED=1",0)>=0
        allMarked=allMarked && marked
        anyMarked=anyMarked || marked
    endfor
    if(allMarked)
        SetDataFolder callerDFR
        return ""
    elseif(anyMarked)
        SetDataFolder callerDFR
        return "Mixed trimmed/untrimmed QA waves in "+folderPath
    endif
    DFREF stageDFR=NewFreeDataFolder()
    Variable dt,nRaw,nEdges,trials,pointsPerTrial,a,b,commonTiming=1
    Make/FREE/D/N=0 referenceEdges
    Variable referenceLength=0,referenceDt=0
    for(j=0;j<nQA;j+=1)
        name=StringFromList(j,qaList)
        if(strsearch(name,"QA_Nor_ori",0)!=0 || strlen(name)<=strlen("QA_Nor_ori"))
            SetDataFolder callerDFR
            return "Reward mode requires QA_Nor_oriX names: "+name
        endif
        suffix=name[strlen("QA_Nor_ori"),inf]
        locoName="Loco_ori"+suffix
        timeName="timewave_ori"+suffix
        timexName="timex_ori"+suffix
        Wave sourceQA=$name
        Wave/Z sourceLoco=$locoName
        Wave/Z sourceTime=$timeName
        Wave/Z sourceEdges=$timexName
        if(!WaveExists(sourceLoco) || !WaveExists(sourceTime) || !WaveExists(sourceEdges))
            SetDataFolder callerDFR
            return "Missing matching Loco_ori/timewave_ori/timex_ori for "+folderPath+name
        endif
        dt=DimDelta(sourceQA,0)
        nRaw=DimSize(sourceQA,0)
        if(WaveDims(sourceQA)!=2 || dt<=0 || numtype(dt)!=0 || abs(dt-0.1647)>0.0001)
            SetDataFolder callerDFR
            return "Invalid QA dimensions/dt: "+folderPath+name
        endif
        if(WaveDims(sourceEdges)!=1 || WaveDims(sourceTime)!=1 || WaveDims(sourceLoco)>2)
            SetDataFolder callerDFR
            return "Invalid timex/timewave/locomotion dimensions for "+folderPath+name
        endif
        if(DimSize(sourceLoco,0)!=nRaw || numpnts(sourceTime)!=nRaw || abs(DimDelta(sourceLoco,0)-dt)>1e-8 || abs(DimDelta(sourceTime,0)-dt)>1e-8 || abs(DimOffset(sourceLoco,0)-DimOffset(sourceQA,0))>1e-8 || abs(DimOffset(sourceTime,0)-DimOffset(sourceQA,0))>1e-8)
            SetDataFolder callerDFR
            return "Matching QA/Loco/timewave dimensions or scales differ for "+folderPath+name
        endif
        nEdges=numpnts(sourceEdges)
        if(nEdges<2 || mod(nEdges,2)!=0)
            SetDataFolder callerDFR
            return "Expected onset/offset pairs in "+folderPath+timexName
        endif
        trials=nEdges/2
        pointsPerTrial=round(20/dt)+1
        Make/FREE/D/N=(trials) starts,rawLengths
        for(k=0;k<trials;k+=1)
            if(numtype(sourceEdges[2*k])!=0 || numtype(sourceEdges[2*k+1])!=0)
                SetDataFolder callerDFR
                return "Nonfinite timex values in "+folderPath+timexName
            endif
            if(k>0)
                if(sourceEdges[2*k]<=sourceEdges[2*k-1])
                    SetDataFolder callerDFR
                    return "Unordered onset/offset pairs in "+folderPath+timexName
                endif
            endif
            if(abs(sourceEdges[2*k+1]-sourceEdges[2*k]-10)>2*dt)
                SetDataFolder callerDFR
                return "Stimulus duration differs from 10 s in "+folderPath+timexName
            endif
            a=round(x2pnt(sourceQA,sourceEdges[2*k]-5))
            b=round(x2pnt(sourceQA,sourceEdges[2*k+1]+5))
            if(a<0 || b>=nRaw || abs(b-a+1-pointsPerTrial)>1)
                SetDataFolder callerDFR
                return "Incomplete 5 s pre/post window or unexpected trial length: "+folderPath+name
            endif
            starts[k]=a
            rawLengths[k]=b-a+1
        endfor
        Wave cutQA=LDQAMLRewardCut(sourceQA,starts,rawLengths,pointsPerTrial)
        Wave cutLoco=LDQAMLRewardCut(sourceLoco,starts,rawLengths,pointsPerTrial)
        Wave cutTime=LDQAMLRewardCut(sourceTime,starts,rawLengths,pointsPerTrial)
        Duplicate/O cutQA,stageDFR:$name
        Duplicate/O cutLoco,stageDFR:$locoName
        Duplicate/O cutTime,stageDFR:$timeName
        originalList+=name+";"+locoName+";"
        timeNames+=timeName+";"
        edgeNames+=timexName+";"
        // Equivalent to times(cutTime)'s timex0 output, without its temporary waves.
        WaveStats/Q cutTime
        if(V_numNaNs>0 || V_numINFs>0 || V_max<=V_min)
            SetDataFolder callerDFR
            return "Invalid stimulus signal for "+folderPath+timeName
        endif
        Make/FREE/D/N=0 newEdges
        FindLevels/Q/DEST=newEdges cutTime,V_max/2
        if(numpnts(newEdges)!=nEdges)
            SetDataFolder callerDFR
            return "Trimming changed stimulus edge count for "+folderPath+timeName
        endif
        Duplicate/O newEdges,stageDFR:$timexName
        if(j==0)
            Redimension/N=(numpnts(newEdges)) referenceEdges
            referenceEdges=newEdges[p]
            referenceLength=numpnts(cutTime)
            referenceDt=dt
        else
            if(numpnts(newEdges)!=numpnts(referenceEdges) || numpnts(cutTime)!=referenceLength || abs(dt-referenceDt)>1e-8)
                commonTiming=0
            else
                for(k=0;k<numpnts(newEdges);k+=1)
                    if(abs(newEdges[k]-referenceEdges[k])>1e-8)
                        commonTiming=0
                    endif
                endfor
            endif
        endif
    endfor
    if(commit)
        // No source is replaced until ALL orientations in this folder validate.
        for(j=0;j<ItemsInList(originalList);j+=1)
            name=StringFromList(j,originalList)
            Wave staged=stageDFR:$name
            Duplicate/O staged,$name
            Wave written=$name
            Note written,"LDQAML_REWARD_TRIMMED=1"
        endfor
        if(commonTiming)
            Wave firstTime=stageDFR:$StringFromList(0,timeNames)
            Wave firstEdges=stageDFR:$StringFromList(0,edgeNames)
            Duplicate/O firstTime,timewave_ori
            Duplicate/O firstEdges,timex_ori
            Note timewave_ori,"LDQAML_REWARD_TRIMMED=1"
            for(j=0;j<nQA;j+=1)
                name=StringFromList(j,timeNames)
                KillWaves/Z $name
                name=StringFromList(j,edgeNames)
                KillWaves/Z $name
            endfor
            Print "Trimmed "+folderPath+"; saved common timewave_ori and timex_ori."
        else
            // Different trial counts or trimmed timings cannot share one timewave.
            for(j=0;j<nQA;j+=1)
                name=StringFromList(j,timeNames)
                Wave stagedTime=stageDFR:$name
                Duplicate/O stagedTime,$name
                Wave writtenTime=$name
                Note writtenTime,"LDQAML_REWARD_TRIMMED=1"
                name=StringFromList(j,edgeNames)
                Wave stagedEdges=stageDFR:$name
                Duplicate/O stagedEdges,$name
            endfor
            KillWaves/Z timewave_ori,timex_ori
            Print "Trimmed "+folderPath+"; timings differ after trimming, so matching numbered timewaves/timex were retained."
        endif
    endif
    SetDataFolder callerDFR
    return ""
End

Function/WAVE LDQAMLRewardCut(source,starts,rawLengths,pointsPerTrial)
    Wave source,starts,rawLengths
    Variable pointsPerTrial
    Variable trials=numpnts(starts),nCols=DimSize(source,1),j,c,r,srcRow
    if(WaveDims(source)==1)
        Make/FREE/D/N=(trials*pointsPerTrial) result
        for(j=0;j<trials;j+=1)
            for(r=0;r<pointsPerTrial;r+=1)
                srcRow=starts[j]+min(r,rawLengths[j]-1)
                result[j*pointsPerTrial+r]=source[srcRow]
            endfor
        endfor
    else
        Make/FREE/D/N=(trials*pointsPerTrial,nCols) result
        for(j=0;j<trials;j+=1)
            for(c=0;c<nCols;c+=1)
                for(r=0;r<pointsPerTrial;r+=1)
                    srcRow=starts[j]+min(r,rawLengths[j]-1)
                    result[j*pointsPerTrial+r][c]=source[srcRow][c]
                endfor
            endfor
        endfor
    endif
    SetScale/P x,0,DimDelta(source,0),result
    Note result,note(source)
    return result
End
