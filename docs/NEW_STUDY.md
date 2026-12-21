# Setting up a new study

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

You don't need to edit anything in this repo. Make a small `.json` file in your study's own folder or repo (for example
`my_study/fnirs_overrides.json`) with the same nesting as `settings/defaults.json`. Then tell the
pipeline where the file is by entering its full path in the Study Info pop-up, or as the `datasetName` input in `manualPreProc.m`,
`functionPreProc` or `preprocessStudy`. When you load the settings yourself, pass the path to `pipelineParams` (see
[Settings and overrides](#settings-and-overrides)). `settings/example_study/overrides.json` is a template that lists every setting at its default value, with a note on the options for each
section, so a copy of the template changes nothing until you edit a value.

Change the values your study needs, and say why in a note. For example, a different band is set by changing `"hz"` in the `bandpass`
section to `[0.01, 0.2]`. Settings left at the default can stay in the file or be deleted, and the two choices differ only if
`settings/defaults.json` changes later. A setting that stays in your file keeps the value written there. A deleted setting follows the new default.
A short file that lists only your changes works too:

```json
{
  "note": "My study: NIRSport2 cap with 8 short channels; wider band chosen in advance.",
  "bandpass": { "hz": [0.01, 0.2] }
}
```

Before changing the band, read [Choosing a bandpass](CHOOSING_A_BANDPASS.md), because the default keeps results comparable with
fNIRSpreProcessing outputs.

Keys called `note` are ignored, so use them to say why each change was made. A file containing only `{ }` means "use the defaults in
`settings/defaults.json`". Every other setting name must exist in `defaults.json`. A name that does not exist, for example a misspelled one,
stops the pipeline with an error that names the setting, instead of being silently ignored. I recommend keeping the file under version
control with your study's code. The path of the file and the settings the file produced are saved in every output
(`pipelineParamsUsed.provenance.files`).

To see every setting you can change, open `settings/defaults.json`. [Parameters, options and sources](PARAMETERS.md) says where each value comes from.

## Settings and overrides

In fNIRSpreProcessing, settings such as the bandpass cutoffs and the bad-channel thresholds were typed into the scripts themselves, so
changing one meant finding every copy. Here every setting lives in `settings/defaults.json`. Each study can change a few of them in
its own overrides file, kept in the study's own repo, and no function in `toolbox/` has a value of its own. The code reads the settings
like this:

```matlab
P = pipelineParams();                                         % the defaults in settings/defaults.json
P = pipelineParams('/path/to/my_study/fnirs_overrides.json');  % defaults + that study's overrides
```

Every output `.mat` saves the full set of settings the file was made with (`pipelineParamsUsed`), together with the git commit of the code
and whether the code had uncommitted changes. To check how a file was processed, load the file and look at `pipelineParamsUsed`.

To try a different setting for one run, without editing any file, pass an override:

```matlab
P = pipelineParams('/path/to/my_study/fnirs_overrides.json', struct('bandpass', struct('hz', [0.005 0.15])));
```

For a cluster job, you can instead set an environment variable before starting MATLAB:

```bash
export FNIRS_PARAM_OVERRIDES='{"bandpass":{"hz":[0.005,0.15]}}'
```

The override is saved in the output too.

---

**← Return to [Troubleshooting](TROUBLESHOOTING.md)**

**Continue to [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md) →**
