# Hibiki feature map

[Launch](../SKILL.md#launch) from the repository root. Set
`verify=.agents/skills/verify-hibiki/scripts/verify.py`. Each command starts
on 튜너 in a new simulator. The tuner journey starts with a steady tone.
The others start with microphone access denied. No account or saved songs
are needed.

| Journey | What to check | Evidence in the test’s attachment pairs |
| --- | --- | --- |
| [Tuner](tuner.md) | Read concert A, return to the tuner and check permission guidance | note, tone, note, permission, denied, tempo |
| [Keyboard](keyboard.md) | Play both ends of the piano and revisit the scroll position | center, release twice, retained twice, center |
| [Metronome](metronome.md) | Change tempo and meter, start and stop, then resume manually | fast, slow, meter, playing, stopped, idle |
| [Tab navigation](tab-navigation.md) | Switch tools, return from Home and reopen Hibiki | permission, keys, tempo twice, return, permission |

For each entry point, keep the [screenshot and accessibility tree](../SKILL.md#evidence)
with the action log and test result. A tab switch or Home preserves the
session. Terminating and launching resets it. Rerun the command for a clean
device. For a batch, `"$verify" all` reuses the build and device while each
test launches a new app process.
