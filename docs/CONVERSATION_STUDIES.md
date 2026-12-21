# Conversation studies

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

Talking changes the signal in ways that quiet tasks do not, so a few choices deserve attention when the data are conversations.

Breathing follows the turns of a conversation (McFarland, 2001), and partners' breathing can line up around turn-taking
(Rochet-Capellan & Fuchs, 2014), so respiratory signal that gets through the filter could look like neural synchrony. For this reason, I suggest the 0.005-0.15 Hz band for conversation studies, especially without
short channels. Its low-pass sits below typical breathing rates (this band is the one used in the Leong lab's fNIRS ISC pipeline; Lyu et al., 2024).
In my conversation data the full bands gave similar partner effects, and the 0.15-0.2 Hz range that separates them carried little
power and no partner synchrony, so the choice matters less than one might expect. See [Choosing a bandpass](CHOOSING_A_BANDPASS.md).

Speaking also raises ventilation (Hoit & Lohmeier, 2000), which lowers CO2 in the blood and, as a result, cerebral blood flow, a change fNIRS
can mistake for brain activity (Scholkmann et al., 2013). That change unfolds over tens of seconds, inside any band, and the change follows who
is talking when. Short-channel regression removes part of that change. The rest is a reason to control for speech in analyses of moments in a
conversation.

Accelerometers do not replace a control for speech. They record head movement, and a person can speak while keeping their head fairly still,
so motion detected by accelerometers won't necessarily capture speaking. A good practice is to transcribe the videos with a speaker and start and end
times for each turn, which shows when each person was speaking and lets the analysis control for speech.

People move more while they talk, so more samples are flagged as motion during talking than during listening or video viewing. Wavelet
correction handles most of that motion. Robust weighting of the correlation (`isc.robust`) made no difference in my talking data, so robust weighting is off
by default. Excluding flagged samples is better kept as a sensitivity analysis than used to drop whole channels.

Regress short channels out when they were on the cap (`ssr.doSSR = "auto"`; use false if the montage lists short channels that were not plugged in), and check how far each long channel is from its short channel
(`ssrInfo.refDistMM`, QC report). With a sparse short-channel montage most long channels are far from any short channel. See
[Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md).

To measure synchrony between partners, compare partners with non-partner pairs (one person from each of two different dyads, in the
same task segment). Part of the synchrony between partners comes from the shared task timeline, not the interaction, and the slowest
frequencies (below about 0.01 Hz) carry most of that shared part.

---

**← Return to [Choosing a bandpass](CHOOSING_A_BANDPASS.md)**

**Continue to [Optional ISC checks](OPTIONAL_ISC_CHECKS.md) →**
