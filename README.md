# Tartarus Deck

Put your World of Warcraft action bars in the shape of your keypad. Show your Native, Shift, Ctrl and Alt keys side by side, or use one Focus panel that changes as you hold each modifier.

**[Download the WoW add-on](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeck.zip)** · **[Download the Windows x64 companion installer](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Setup-Windows-x64.exe)** · [CurseForge](https://www.curseforge.com/wow/addons/tartarus-deck)

![Four evenly spaced keypad zones and the Native zone editor](docs/images/native-zones.png)

## Install the add-on

1. Extract the four folders from the add-on ZIP into your game's `_forever_/Interface/AddOns/` folder. For CurseForge downloads, see the [project files](https://www.curseforge.com/wow/addons/tartarus-deck/files).
2. Open WoW and type `/tartarus panels`. The first run starts **Off**. Select **Analog** if you steer with the thumbstick, or **ESDF** or **WASD** if you move using those keys.
3. Under **Panels**, choose **Native zones** for several panels or **Focus** for one switching panel. Start with **5 × 3** or **Full keypad**, then use **Arrange panels** to place them. Open **Layouts** to save your setup.

Supports **WoW Forever 1.60.1**. [Illustrated add-on guide](addon/README.md) · [Native zones, Focus and compass diagrams](docs/curseforge/README.md)

![First-run panel and movement options](docs/images/first-run.png)

## Use the Windows companion

The add-on works on its own. The optional companion measures your natural forward angle on a Tartarus analogue stick and shows the physical and corrected directions.

1. Run the Windows x64 companion installer linked above. For corrected steering in WoW, leave the **ViGEmBus** driver selected and approve the Windows administrator prompt if it appears. For calibration and the two dials alone, you can skip the driver.
2. In Synapse, select analogue stick output. Open **Tartarus Deck Companion**, choose **Set my forward** and follow its prompts.
3. To steer in WoW, select the add-on’s **Analog preset** and [pair the companion](companion/README.md#use-the-corrected-stick-in-wow).

![Physical and corrected stick directions at the same strength](companion/forward-guide.png)

[Windows installation and pairing guide](companion/README.md) · [Portable ZIP](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Windows-x64.zip) · [All releases and checksums](https://github.com/UnguIate/tartarus/releases)

## Development

The `addon/` directory contains the Lua add-on, its artwork and tests. `companion/` contains the Windows application and its packaging script. Each guide includes build or test instructions. Please include your WoW version, preset and steps to reproduce when [reporting an issue](https://github.com/UnguIate/tartarus/issues).

### How an update reaches players

From the repository root, with the changes you want to ship committed on `main`, run one command with your chosen version. For example:

```sh
python tools/release.py 1.48.3
```

The command updates both version numbers, pushes the commit and tag, and waits for GitHub to test the add-on and the compiled Windows companion. It publishes the add-on ZIP, companion installer, portable ZIP and their checksums to GitHub, then submits the same add-on ZIP to CurseForge. The download links above follow the latest release. CurseForge handles moderation and availability in its app.

**Maintainer setup.** Use Python 3.11+, Git and GitHub CLI with write access to this repository. Set `CURSEFORGE_API_TOKEN` on the publishing computer or keep `CurseForgeAPI` in the ignored repository-root `.env` file. The release runs on GitHub-hosted Linux and Windows runners. Your WoW installation and saved layouts stay local.

**If interrupted**, repeat the command with the **same version** from the same checkout. It reuses the tag, checks existing GitHub files and remembers an accepted CurseForge upload. If the upload response was lost, check the file in the author dashboard and use `--curseforge-file-id FILE_ID` to reconcile it. A file still in moderation may need to become visible before it can be verified. For a failing test, fix the source and choose a new version for the corrected commit. [CurseForge author files](https://authors.curseforge.com/#/projects/1848425/files)
