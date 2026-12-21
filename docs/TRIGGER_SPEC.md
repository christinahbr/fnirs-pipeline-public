# Writing a trigger spec

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This step is optional. Preprocessing runs without a trigger spec.

A spec is a small CSV file that says which triggers each scan should have and how to cut segments from them. Pass the file to `triggerReport` as `spec`
([Checking triggers](TRIGGERS.md)).

![How a spec row becomes a segment. offset_s is the wait in seconds between the trigger and the start of the segment, and duration_s is the length of the segment. Example 1 cuts a 30 s segment after every code 1: scan is an asterisk (every scan), occurrence is left empty (every code 1) and offset_s is 0 (start at the trigger). Example 2 cuts one segment from the 4th code 3 to the 5th code 3, with occurrence 4, end_code 3 and end_occurrence 5.](images/trigger_spec.png)

## Building a spec with pop-ups

`makeTriggerSpec` asks questions and writes the file for you. In MATLAB, with the toolbox on the path, run:

```matlab
makeTriggerSpec
```

Choose one scan whose triggers are complete as the example. Its codes, counts and times are listed in the Command Window and drawn in a
figure. The pop-ups then ask:

1. **Which scans** the answers apply to: every scan, or the scans whose name contains some text, such as `rest`.
2. **For each code,** a label and how many triggers each scan should have. The example scan's count is filled in.
3. **Which segments to cut:** the trigger that starts each segment, and either a length in seconds or the trigger that ends the segment. The
   segment is shown on the example scan, and you keep or drop it.
4. **Whether other scans have different triggers.** If so, you choose an example of those scans and answer the same questions. This question
   is skipped if you chose every scan.

At the end you choose where to save the file. Canceling before then saves nothing, and the raw files are never changed.

## Writing a spec by hand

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
- `occurrence` picks which trigger with that code starts the segment (1 = first, 2 = second). If the occurrence is left empty, every trigger with
  that code starts its own segment.
- `offset_s` is the wait, in seconds, between the trigger and the start of the segment. With 0 or an empty entry, the segment starts at the trigger. A
  negative number starts the segment before the trigger.
- A segment ends either after `duration_s`, or at the `end_occurrence`-th trigger with `end_code`. If the end occurrence is blank, the segment
  ends at the next one after the start.

In this example the rest period is the 180 s after the rest marker (code 10). This task sent every marker of a block with the same
code, so the conversation runs from the 4th to the 5th code-3 marker.

---

**← Return to [Checking triggers and building a segmentation sheet](TRIGGERS.md)**

**Continue to [Running the pipeline](RUNNING.md) →**
