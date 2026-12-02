# IgorPro_BatchProcessing

Igor Pro procedures for pooling data across recording folders. This README covers two procedures relevant to [*The locomoting state selectively amplifies activity of sensitizing neurons in primary visual cortex*](https://doi.org/10.7554/eLife.110088) (Hinojosa et al., eLife).

Run the per-recording analysis in `VIPSSTLocoAdaptation` first. The batch routines read Igor waves from recording folders directly under `root:`. Set the folder and wave selectors within each function before running it from the Igor command line.

## Pool trial-averaged traces

**`LoopFolders_QAAvg.ipf` · `LoopDataQAAvg()`**

Pools the columns of matching time-by-ROI waves, such as `QA_Norx2_AvgLocoN`, across fields of view and recording folders. `N` is the field-of-view number. Set `CellFilter` to `Pos`, `Neg`, or `NS` to select ROIs using the matching `Responsivity_oriN` wave, or to `All` to bypass label selection. The routine drops ROI columns whose mean is zero or NaN before calculating the mean and SEM across pooled ROIs.

The routine uses `RemoveNaNsColumns()` from `LoopROIFunctions.ipf` in `VIPSSTLocoAdaptation`.

Outputs are saved under `root:AllDataLoco:` as `QA_Norx2_AvgAll` (pooled traces), `QA_Nor_AvgSess` (mean), and `QA_Nor_SEMSess` (SEM). Set `OptoCondition = 1` when the input contains equal control and light-on halves, in that order, to also generate separate `_Control` and `_Opto` waves.

## Pool per-ROI measurements

**`LoopFolders_ROIDataLoco.ipf`**

| Function | Input and selection |
| --- | --- |
| `GatherROIData()` | Pools per-ROI response measurements from matching waves such as `ROIData_oriLocoN`. Skips rows with a NaN control adaptation index and adds identifiers for the recording folder and field of view. |
| `GatherROIData_Pos()` | Uses `Responsivity_oriN` to pool rows labelled `Pos`. Set `runAnalysis = 0` to use existing waves. If enabled, this option calls `AnalysisHabituation()` from `AHLoadingImagesVIPSST.ipf` in each selected folder. |
| `GatherROIDataSpeed()` | Pools rows from matching `ROIData_Speed*` waves, skipping rows with a NaN in the control adaptation-index column. |

The pooled table is saved as `root:AllDataLoco:ROIDataSess`. Save or rename this output before gathering a different group into the same location.
