# The Handover from the Scout’s lookout

[Play the Scout study](https://scout-overlook.suborned-controls.pages.dev/). The three views are photographs of the playable Godot Harbour. Councillor Uros Popovic has a file identifying the cell and intends to take it to Security. The café terrace and the official pickup offer two independent leads.

## Playing the opening

Click a ring to watch or listen. **R** pulses for nearby voices. A pulse reveals a place, and watching reveals a routine. From the Exchange balcony the Scout can hear a name. Move to the café pavement to hear what Inez tells her friend Milena. The motor pool offers a separate start beside Lukac’s car. **Q/E** changes viewpoint, **1–4** selects an operative and **J** opens the contact journal. Each operative keeps their own station. The field lesson can be skipped.

When the Scout passes evidence to the Fixer, move the Fixer to the contact and preview the request. Inez’s answer, what she says to Arthur, and how quickly he returns to Records depend on how she was approached. Lukac can agree to a change of pickup without involving either of them. All three viewpoints remain available in the study.

[Try the Scout’s drone](https://scout-overlook.suborned-controls.pages.dev/#drone). Send it to a place. A short pulse picks out people visibly talking or keeping watch. Watching someone shows their current facing. At the café or the pickup, park a service robot within earshot to catch one line. If someone notices it lingering, they fall quiet for that pass. Going there in person is always available.

The new public question at the café gives the guard a post before the player knows his name. The journal files him under **District Office guard** and lets the Scout look at the Civic Records steps. Seeing him there confirms the post. Inez’s private exchange with Milena supplies his name and explains what he stands to lose. In the phone study the pictures are fixed Godot views with simulated glances. The drone and robot are an experiment alongside the GDD’s longer-lived network of human sources.

For an uncoached playtest, let the player choose where to start. After the first call, ask whom Arthur thought he was helping, or who could connect the pickup to the cell. A player who answers in the citizens’ own terms has understood how to use the relationship in play.

## What comes from the capstone

The build reads the cast, published relationships, dialogue and approach outcomes from the Unity mission and its underlying people data. It checks the lover pair and the driver’s assignment before packaging any lines. Private speech uses the rulebook’s five-metre reach. Hearing public speech from an open balcony and the optional acoustic pulse are experiments for the Godot adaptation. The study records what the player heard and which requests they made in its own browser save. The playable Godot mission handles movement, small cash amounts and extraction. [Handover GDD §07](../../GDD/the-suborned-agent-gdd-v0.39.0-2026-11-05.md#07-handover-training-mission--capstone) · [Unity conversations](../../contracts/missions/handover/text.json) · [Data adapter](handover.py) · [Godot mission](../airmail/HANDOVER.md)

## Build and check

From the repository root, with Bun, Python and Pillow installed, run the following commands.

```sh
python3 -B prototypes/scout-overlook/build.py out/scratch/aster/scout-overlook/site
bun test prototypes/scout-overlook/*.test.ts
```

Pass `--paintover path/to/concept.png` to include the optional art study. The built site opens from disk. The muted, headless browser check in `controls.check.cjs` exercises discovery, both approaches to Inez, the independent pickup and restoring a saved journal at desktop and phone sizes.
