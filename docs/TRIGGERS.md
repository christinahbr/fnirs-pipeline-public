# Checking triggers and building a segmentation sheet

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

Before preprocessing, run `triggerReport` on the study (or `checkStudy.m`, which runs the trigger check with the folder check). The trigger check reads every scan's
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
subject (plus the prefix, if you use one). With nothing else, the check reports every scan's triggers and the flags marked "no" in the table. Add a spec (described below) to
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

The simplest spec, for a block design with ten 30 s blocks that each start with trigger code 1, looks like this:

```
scan,code,label,expected_count,segment,occurrence,offset_s,duration_s
*,1,task block,10,block,,0,30
```

Every scan (`*`) should have ten code-1 triggers, and `segments.csv` gets one 30 s segment per trigger. Without a spec there is no
`segments.csv`, but you can still cut windows from the triggers saved in the outputs (`s` or `events.tsv`; see
[Using the outputs](OUTPUTS.md)).

**The spec (`trigger_spec.csv`) in full** says what each scan should contain and how to cut segments. The spec has one row per code or segment:

```
scan,code,label,expected_count,segment,occurrence,offset_s,duration_s,end_code,end_occurrence
*conversation*,10,rest_begin,0-1,rest,1,0,180,,
*conversation*,3,beliefs,7,convo_beliefs,4,,,3,5
*conversation*,9,end,0-1,,,,,,
```

- `scan` matches scan names with `*` wildcards (`*task-rest*` for BIDS).
- `expected_count` can be a number or a range (`2-3`).
- A segment starts at the `occurrence`-th trigger with that code, plus `offset_s`. If the occurrence is blank, there is one segment
  per trigger.
- A segment ends either after `duration_s`, or at the `end_occurrence`-th trigger with `end_code`. If the end occurrence is blank, the segment
  ends at the next one after the start.

In this example the rest period is the 180 s after the rest marker (code 10). The NIRScout records every marker of a block with the same
code, so the conversation runs from the 4th to the 5th code-3 marker.

**Manual corrections (`manual_triggers.csv`)** are how researchers fix triggers by hand, for example from a session log or the video:

```
scan_id,action,code,onset_s,new_onset_s,note
001_Subject2_conversation,add,10,1520.0,,rest start from the session notes
001_Subject1_conversation,remove,1,97.2,,double pulse
```

`add` inserts a missing trigger, `remove` deletes the nearest trigger with that code (within 1 s), and `move` changes a trigger's time. Every
manual change is labeled `manual` in `triggers.csv` and listed in the report, and any segment that depends on that change is marked `needs_review`.
To also write a BIDS-style `_events.tsv` per scan, add
`'writeEvents', true` to the `triggerReport` settings (`checkStudy.m` does this already). How the two NIRx systems encode triggers is described in
[Reference](REFERENCE.md#trigger-encodings-on-the-two-nirx-systems).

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

**Continue to [Running the pipeline](RUNNING.md) →**
