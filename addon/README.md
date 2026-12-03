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
- Drag a spell, item or macro onto a WoW action slot. To change what the physical key sends, open **Keybindings**, select the key, then **Learn input** or **Choose binding**. A mint mark in the zone preview identifies a main-bar action that follows stance or form changes. **Advanced sources…** edits these and pet-bar assignments.
- **Arrange panels** lets you move and resize. A mouse or reminder group has one outline and one resize handle. **Shift-drag** a member to pull it out, or drop a mouse button onto another group to join or reorder it.
- **Appearance** controls panel borders, modifier highlights, key labels and titles. **Finger guides** colours the individual button rims.

![Four keypad zones arranged in a row](../docs/images/native-zones.png)

## Save a compact and a full keypad

1. Arrange the compact layout. Open **Layouts**, enter a name such as **Analog 5×3**, tick **Include WoW HUD**, then choose **Save new layout**.
2. Select it and choose **Duplicate… → Duplicate and load**. Name the copy **Full keypad**.
3. Choose **Full keypad** on the copy’s zones. Open **Arrange WoW HUD**, press Enter to enter Edit Mode, and move the frames and floating chat windows. Save and close Edit Mode.
4. Return to **Layouts** and choose **Update from current setup**. Select either saved layout and choose **Load layout** to switch back.

WoW HUD snapshots store Blizzard Edit Mode systems and floating chat positions. **Include Deck bindings** saves keypad assignments. WoW retains the actual spells, items and macros on its character action bars. Save and load layouts outside combat.

## Compass and thumb controls

Open **Compass → Styles & display**, choose a face or standalone pointer, and enable **Markers**. **Stick strength** controls how a standalone pointer travels or grows. Choose **Thin ring**, **4 cardinal marks** or **8 compass marks** for guides. On a compass face you can turn off **Centre lines**. **Show labels**, **Show at rest** and **Move / resize circle** control its appearance in play.

![Compass faces and standalone pointers](../docs/images/compass-styles.png)

For digital directions, choose **Keybindings → Keypad → D-pad → 4-way** or **8-way**. Assign distinct Synapse keystrokes to any diagonals you want to bind individually. **D-pad calibration** learns those keys. Enable **D-pad modifiers** to give a direction different actions on different layers. Thumb buttons can open WoW menus through **Menu action**.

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
