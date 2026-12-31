# Tartarus Deck for WoW Forever

Tartarus Deck maps your WoW action bars to the physical layout of your Razer Tartarus V2 Pro. Choose a compact 5 × 3 grid, the full 27 keys, or just the rows and columns you use. Keep each modifier visible in its own zone, or use one Focus panel that changes while you hold Shift, Ctrl or Alt.

## Install and choose a preset

**With CurseForge.** Open **World of Warcraft** in the app and select the **Forever** instance beside **Run Game**. In **Browse**, search **Tartarus Deck** and choose **Install**. For an existing installation, use **My Addons** and choose **Update** beside Tartarus Deck when offered. If Forever is missing from the dropdown, restart the CurseForge app. [CurseForge files](https://www.curseforge.com/wow/addons/tartarus-deck/files) · [CurseForge support](https://support.curseforge.com/support/solutions/articles/9000196615)

**With the GitHub ZIP.** Close WoW, then extract `TartarusDeck`, `TartarusDeckLinkA`, `TartarusDeckLinkB` and `TartarusDeckLinkPulse` directly into `World of Warcraft/_forever_/Interface/AddOns/`. To update, replace the matching files. Check that `AddOns/TartarusDeck/TartarusDeck.toc` exists. Your saved layouts and bindings live outside these four folders. [Download TartarusDeck.zip](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeck.zip)

Start **WoW Forever**. At character selection, open **AddOns** and enable **Tartarus Deck**. Leave the three **profile link** entries under Deck's control. On first login, type **`/tartarus panels`** and choose **Analog preset** for thumbstick steering, **ESDF preset** for E/S/D/F movement, or **WASD preset** for W/A/S/D movement.

The supported game version is **WoW Forever 1.60.1**, interface **16001**. You can use layouts, keybindings and the compass with inputs WoW already receives. The Windows companion adds analogue angle correction.

![Where to select a binding preset and begin setup](../docs/images/first-run.png)

## Build a layout

- **Panels → Native zones** starts with Native, Shift, Ctrl and Alt. Choose **Key columns…** to crop the physical keypad while keeping keys in their original rows. On the full grid, **Thumb keys** can fill the gaps at the bottom with the three thumb buttons.
- **Panels → Focus** shows one keypad. Choose the modifiers that change its layer. Pin an ability as a **cooldown reminder** to keep it visible while its layer is hidden.
- Drag a spell, item or macro onto a WoW action slot. A mint mark in the zone preview identifies a main-bar action that follows stance or form changes. **Advanced sources…** edits these and pet-bar assignments.
- In **Panels**, click a key in the Native or Focus preview. **Choose binding** assigns the action for the displayed layer. **Learn input** records what the physical key sends across layers. In Focus, you can pin a cooldown reminder from the same window.
- Open **Setup → Other keys…** for keys outside the preview, thumb buttons and D-pad directions. **Setup → Keypad & stick** holds movement and specialisation settings. **Setup → Mouse** manages mouse shortcuts and groups.
- **Arrange panels** lets you move and resize. A mouse or reminder group has one outline and one resize handle. **Shift-drag** a member to pull it out, or drop a mouse button onto another group to join or reorder it.
- Under **Appearance → Panel borders**, choose **Active only** or **All zones**. Set the style, colour and width of the active zone. **All zones** adds a separate row for the other zones. Mouse strips, reminders and thumb buttons stay outside these settings.
- **Appearance → Clean Mode** or `/tartarus clean` switches to edge-to-edge square icons. By default a thin line above the active zone changes colour with the modifier. Each mode remembers its own borders. Key numbers dim on empty slots. Counts and cooldowns stay visible. Four aligned 5 × 3 panels and nearby mouse strips fit into a tighter row.

Use `/tartarus clean on` or `/tartarus clean off` outside combat and WoW Edit Mode. Turning it off restores the previous artwork and the positions of panels you haven't moved. Save a named layout to keep the style with it. Clean Mode uses the optional **Tartarus Deck HD** library when installed. Missing icons use WoW's own artwork. Restart WoW fully after adding a texture library.

![Four keypad zones arranged in a row](../docs/images/native-zones.png)

## Practise on your panels

Out of combat, right-click the Tartarus minimap icon and choose **Training**. The same menu is at the top of the editor. Press **Esc** at any time to stop and see your results.

| Mode | Shortcut | How to practise |
| --- | --- | --- |
| Highlight only | `/tartarus train panels` | A gold outline marks a random ability on your panels. Press its current binding or click the tile. The outline stays there until you get it right. |
| Guided | `/tartarus train` | The centre prompt shows the spell and physical key. The panel highlights that same key. |
| Hard | `/tartarus train hard` | Recall the key from the spell icon and name. A wrong press or a three-second wait reveals the key. Waiting counts as a hint. Only wrong presses count as misses. |

**Highlight only** reads visible ability tiles across panels, including mouse shortcuts. You can click an unbound ability. **Guided** and **Hard** use visible numbered keypad keys with spell actions. In Hard mode, identical prompts accept any of their matching bindings.

Training captures practice input, leaves bindings unchanged and never casts a spell. Release the key and any modifiers to advance. Combat or a change to the active layout ends practice. Start another session after changing stance to practise the new page.

## Save a compact and a full keypad

1. Arrange the compact layout. Open **Layouts**, enter a name such as **Analog 5×3**, tick **Include WoW HUD**, then choose **Save new layout**.
2. Select it and choose **Duplicate… → Duplicate and load**. Name the copy **Full keypad**.
3. Choose **Full keypad** on the copy’s zones. Open **Arrange WoW HUD**, press Enter to enter Edit Mode, and move the frames and floating chat windows. Save and close Edit Mode.
4. Return to **Layouts** and choose **Update from current setup**. Select either saved layout and choose **Load layout** to switch back.

WoW HUD snapshots store Blizzard Edit Mode systems and floating chat positions. **Include Deck bindings** saves keypad assignments. WoW retains the actual spells, items and macros on its character action bars. Save and load layouts outside combat.

## Protect action bars for each talent group

Open **Layouts → Protect action bars** or type `/tdbars`. Check the active group and arrange the bars, then choose **Save current bars**. Repeat for your second group. Use `/reload` out of combat to write the saves to disk. This works independently of the keypad preset, the Spec bindings switch and any named layouts.

Deck compares two settled reads after login, loading screens and talent group changes. It also checks after three different protected spells disappear together outside combat. Automatic recovery only fills empty slots. It waits through combat during a transition and skips unfamiliar layouts, occupied slots and a busy cursor. It never casts spells or changes your bindings.

Each character can save the main page, seven additional action bars and all three Warrior stance pages. Recovery supports known spells, available items, uniquely named macros and equipment sets. Mount journal actions and other unsupported buttons are skipped. Keep macros uniquely named. Changing the talents in a group does not automatically replace its save.

| Command | Action |
| --- | --- |
| `/tdbars check` | Compare this group with its save without changing anything. |
| `/tdbars restore` | Fill missing actions for this group, even if automatic recovery is paused. |
| `/tdbars save` | Create the first save for this group. |
| `/tdbars replace` | Approve the current bars after intentional edits. Keep one previous copy. |
| `/tdbars undo` | Swap the saved and previous copies for this group. Live slots stay untouched. |
| `/tdbars off` or `/tdbars on` | Pause or resume automatic recovery for this character. |

## Keep an Alt+F4 action on the same button

If your keypad sends F4, holding Alt can close WoW. The [Windows companion](../companion/README.md#use-altf4-as-alt6-in-wow-forever) can forward that combination as Alt+6 while WoW Forever has focus. Both settings start off.

1. Leave Alt+6 free. With your usual preset active and out of combat, type `/tdshield on` on each character you want to use. Deck gives Alt+6 the same WoW action bar slot as your keypad's Alt+F4. Saved bindings, other overrides and keypad assignments take priority.
2. Type `/tdshield` to check the slot and ability without pressing either shortcut. Look for **Matches Alt+F4** and the expected ability. For example, Shield Wall must already be on that slot for the current talent group and stance. Check again after changing presets or groups.
3. Once the slot matches, enable **Send Alt+6 for Alt+F4 in WoW Forever** in Tartarus Deck Companion. Keep the companion running. The add-on alone cannot stop Windows from closing WoW.

If the slot is empty or does not match, check the active preset and Alt+6 bindings before using the button. To stop using the shortcut, turn off forwarding in Windows and type `/tdshield off` in WoW.

## Compass and thumb controls

Under **Compass → Styles & display**, turn on **Show compass**. Choose **Chevron**, **Lance** or **Hairline dial**. The pointer travels farther as you push the stick. Move your cursor over the preview to try it. Guide marks, size and **Show at rest** control the display.

**Centre pointer** adds a small chevron that estimates your character’s facing while moving. Straight up means camera forward. For example, while strafing left the movement pointer travels left and the centre chevron can stay forward. WoW does not expose the live camera angle, so independent camera orbits and turn animations can differ from this estimate.

For digital directions, choose **Setup → D-pad → 4-way** or **8-way**. Assign distinct Synapse keystrokes to any diagonals you want to bind individually. **D-pad calibration** learns those keys. Enable **D-pad modifiers** to give a direction different actions on different layers. Thumb buttons can open WoW menus through **Menu action**.

### Pair the optional Windows companion

For a **True Analog** stick, run the Windows companion installer. Leave the ViGEmBus driver selected for corrected steering in WoW. You can skip the driver if you only want to calibrate and see the two dials. [Windows companion installer and guide](../companion/README.md)

1. With steering disconnected, choose **Set my forward** in the companion. Centre the stick, then hold it steadily in your comfortable forward direction.
2. In WoW, enable gamepad input and select **Analog preset**. When your character is stopped and out of combat, disconnect other Xbox 360 controllers or emulators. Open **Compass → Stick calibration** and choose **Pair companion**.
3. In Windows, choose **Enable steering** and let the stick centre. Within 60 seconds of starting pairing, return to WoW and choose **Confirm companion**. Choose **Cancel pairing** if the controller that appeared is unfamiliar.
4. Check forward, right and a partial push on both plots. To stop or recalibrate, choose **Unpair companion** in WoW and **Disconnect steering** in Windows.

Repeat pairing after a UI reload, logout or controller disconnect. You can also use **`/tartarus pair`** to begin and confirm, and **`/tartarus unpair`** to disconnect. For a digital setup, Deck can display the direction from your movement keys. Synapse profile switching and four-way angle correction require the legacy bridge.

## Build and test

From this directory, `python tools/package.py` builds **TartarusDeck.zip** and checks every archive member against the source. The optional `--output PATH` argument sets the destination.

The test runner requires Python 3.10+ and Pillow. Install Lupa for its Lua 5.1 runtime, or pass an executable with `--lua lua5.1`.

```sh
python -m pip install Pillow lupa
python tools/test.py
```

To exercise a specific release ZIP, pass `--archive path/to/TartarusDeck.zip`. The runner extracts the ZIP, runs independent Lua suites against the packaged files and checks the compass and border artwork. The game APIs are simulated. Hardware testing uses a compatible keypad and the Forever client.
