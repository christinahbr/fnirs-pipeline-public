# Checking triggers and building a segmentation sheet

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

> [!NOTE]
> **This page is optional if you are not using triggers yet.** Preprocessing runs without a trigger check, a trigger spec or a segmentation
> sheet, and scans without triggers are processed too. You can come back to this page when you are ready to cut the data into segments. Triggers matter
> during preprocessing only if you trim at a trigger, which I don't recommend ([Trimming](RUNNING.md#trimming)).
>
> If you preprocess first, the outputs hold the triggers as recorded. Triggers you correct later appear in the outputs only after you preprocess again.

To check triggers, run `triggerReport` on the study (or `checkStudy.m`, which runs the trigger check with the folder check). The trigger check reads every scan's
triggers, checks them against what you expected, and writes three CSV files to `rawdir/trigger_check/` (or `derivatives/trigger-check/`
for BIDS). Raw files are never changed. The three files are:

| File | Contents |
|---|---|
| `trigger_report.csv` | One row per scan, with the recording length, number of triggers, codes found, **flags** and details. |
| `triggers.csv` | One row per trigger, with the code, label, time (s), sample, which occurrence of that code the trigger is, and the file the trigger came from. |
| `segments.csv` | One row per segment you defined, with the start and end (s and samples), `ok` or `needs_review` with the reason, and empty `reviewer_ok` / `reviewer_notes` columns for the person who checks the segment. |

The flags are:

| Flag | Meaning | Needs a spec |
|---|---|---|
| `no_raw_files` | No recording the pipeline can read in that folder | no |
| `no_triggers` | The recording has no triggers | no |
| `missing_trigger`, `extra_trigger` | Fewer or more triggers than the expected count | **yes** |
| `unexpected_code` | A trigger code that the spec does not list | **yes** |
| `close_together` | Triggers less than 1 s apart, often a double pulse | no |
| `same_sample_triggers` | Two triggers on the same sample | no |
| `after_recording_end` | A trigger after the recording ends | no |
| `files_disagree` | The trigger files of one recording do not match | no |
| `partner_mismatch` | Hyperscanning partners whose trigger sequences or timing differ | no |
| `inconsistent_across_subjects` | A different number of triggers than in the other subjects' recordings of the same scan | no |
| `manual_changes` | The manual-corrections file changed this scan's triggers | no (needs the manual-corrections file) |

```matlab
out = triggerReport(struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3));   % report only
out = triggerReport(struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3, ...
                           'spec', 'trigger_spec.csv', 'manual', 'manual_triggers.csv'));      % with expectations and fixes
```

The trigger check needs only what is required to find the scans, which is the data folder, the subjects per group and the scans per
subject (plus the prefix, if you use one). With nothing else, the check reports every scan's triggers and the flags marked "no" in the table. Add a spec, which `makeTriggerSpec` can build with pop-ups ([Writing a trigger spec](TRIGGER_SPEC.md)), to
also check the expected codes and counts and to build `segments.csv`. Add a manual-corrections file (also below) to fix triggers.

A recording gets the flag `inconsistent_across_subjects` when the recording has a different number of triggers of some code than most recordings
of the same scan, and `details` says which code and how many. If no number is shared by more than half of the recordings, all of them
are flagged. Trigger times and order are not compared, because they can differ by design. If the number of triggers may vary (button
presses, for example), give that code an `expected_count` range in the spec, such as `0-50`, and the spec is used instead. The compile
step also compares subjects, without the spec, and prints a warning that lists the ones that differ.

**Scans without triggers** (rest scans, or a recording where the trigger cable was off) are still listed. They get the `no_triggers`
flag and no rows in `triggers.csv`. If they are supposed to have none, add a spec row with a blank code and an `expected_count` of 0
(for example `*rest*,,no triggers,0`). The flag then goes away for those scans, and any trigger that does appear is flagged as extra.
To cut segments from such a scan, add the triggers by hand in the manual-corrections file (for example from the session log).

## Trigger storage on the NIRScout and NIRSport2

The two NIRx systems save triggers in different files and in different forms. The trigger check reads both, so the outputs look the same, but the
difference matters when you design a task, open the raw files yourself, or compare studies recorded on different systems.

| | NIRScout / NIRSport1 (NIRStar software) | NIRSport2 (Aurora software) |
|---|---|---|
| Trigger files | `.evt`, and the `Events` list under `[Markers]` in the `.hdr` | `.snirf`, `_lsl.tri` and `.nirs` |
| Saved information | Which input lines were on (DI1 to DI8, each 0 or 1) | The value that was sent, as a whole number |
| Possible codes | 1-15 on the NIRScout, which has four input lines | Any whole number sent through LSL (Lab Streaming Layer) or the trigger port |
| Time | `.evt`: sample number. `.hdr`: seconds and sample number. | `.snirf`: seconds. `_lsl.tri`: clock time and sample number, counting from 0. |
| File used by the pipeline | `.evt`, checked against the `.hdr`. The exact time comes from the `.hdr`. | `.snirf`, checked against `_lsl.tri`. The `.nirs` is used only when there is no `.snirf`. |

**NIRScout.** Each row of the `.evt` file is one trigger: the sample number, then the eight input lines. The code is the sum of the lines
that are on, where DI1 = 1, DI2 = 2, DI3 = 4 and DI4 = 8:

| Row in the `.evt` file | Lines on | Code |
|---|---|---|
| `839 1 0 0 0 0 0 0 0` | DI1 | 1 |
| `1289 1 1 0 0 0 0 0 0` | DI1 and DI2 | 1 + 2 = 3 |
| `2877 0 1 0 1 0 0 0 0` | DI2 and DI4 | 2 + 8 = 10 |

The `.hdr` lists the same triggers with the code already added up, as time, code and sample (`214.73 1 839`).

**NIRSport2.** Each row of the `_lsl.tri` file is one trigger: clock time, sample number and value. No adding up is needed:

```
2024-12-01T13:27:20.491495;133;1
2024-12-01T13:34:07.135304;2202;5
```

In the `.snirf` file, triggers are grouped by value, and each group's name is the value. In the `.nirs` file, triggers are in the matrix `s`,
with one row per sample and one column per trigger value. In the 17 NIRSport2 recordings I compared, the column number was the trigger value: a
recording with values 1, 2 and 5 had five columns, and columns 3 and 4 were empty.

**In practice:**

- **On the NIRScout, a task with more than 15 events needs repeated codes.** Different moments then share a code and are told apart by their
  order. In the [spec](TRIGGER_SPEC.md), `occurrence` picks the right one.
- **Sample numbers differ by one.** The `_lsl.tri` file counts from 0 and MATLAB counts from 1, so sample 133 in the file is row 134 in MATLAB. The trigger check makes
  this adjustment.
- **Several triggers on the same sample** can be moved to the following samples in the NIRSport2's `.nirs` file (seen in 2 of the 17
  recordings). The `_lsl.tri` file keeps them on the same sample.

## Expected triggers and segments

To check the expected codes and counts, and to build `segments.csv`, write a short spec file. The format and two examples are on their own page,
[Writing a trigger spec](TRIGGER_SPEC.md).

## Manual corrections

**Manual corrections (`manual_triggers.csv`)** are how researchers fix triggers by hand, for example from a session log or the video:

```
scan_id,action,code,onset_s,new_onset_s,note
001_Subject2_conversation,add,10,1520.0,,rest start from the session notes
001_Subject1_conversation,remove,1,97.2,,double pulse
```

`add` inserts a missing trigger, `remove` deletes the nearest trigger with that code (within 1 s), and `move` changes a trigger's time. Every
manual change is labeled `manual` in `triggers.csv` and listed in the report, and any segment that depends on that change is marked `needs_review`.
To also write a BIDS-style `_events.tsv` per scan, add
`'writeEvents', true` to the `triggerReport` settings (`checkStudy.m` does this already).

**Preprocessing uses the corrected triggers.** When `rawdir/trigger_check/triggers.csv` exists (`derivatives/trigger-check/` for
BIDS), the run uses that file in place of the triggers in the raw files, so `s` in the outputs includes your manual additions, removals and moves
and matches `segments.csv`. The run prints which trigger source was used, and each output records the source in `triggerSource`. A scan added after the trigger
check keeps the triggers from its raw files, with a warning, until you run `triggerReport` again. To use the raw triggers instead,
set the `preprocessStudy` option `triggers` to `'none'` in a script. To use a trigger check saved elsewhere, set `triggers` to the path
of its `triggers.csv`.

> [!IMPORTANT]
> Run `triggerReport` again whenever you change the manual corrections.

---

**← Return to [Data organization](DATA_ORGANIZATION.md)**

**Continue to [Writing a trigger spec](TRIGGER_SPEC.md) →**
