# Tartarus Deck

Put your World of Warcraft action bars in the shape of your keypad. Show your Native, Shift, Ctrl and Alt keys side by side, or use one Focus panel that changes as you hold each modifier.

**[Tartarus Deck on CurseForge](https://www.curseforge.com/wow/addons/tartarus-deck)** · [Manual add-on ZIP](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeck.zip) · [Windows x64 companion installer](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Setup-Windows-x64.exe)

## Video guides

- [Set up Tartarus Deck in WoW Forever](https://www.youtube.com/watch?v=77CW5uePX80)
- [Watch the Tartarus keypad and MMO 7+ mouse in gameplay](https://www.youtube.com/watch?v=GTAeX4j9SLY)

![Four evenly spaced keypad zones and the Native zone editor](docs/images/native-zones.png)

## Install or update the add-on

In the **CurseForge app**, open **World of Warcraft** and select **Forever** in the game instance dropdown beside **Run Game**. Open **Browse**, search **Tartarus Deck**, and choose **Install**. If you already have the add-on, open **My Addons** and choose **Update** beside Tartarus Deck when a newer release appears. [CurseForge files](https://www.curseforge.com/wow/addons/tartarus-deck/files)

If the app still shows an older version, you can install or update from GitHub. Close WoW and extract the four folders in `TartarusDeck.zip` directly into `World of Warcraft/_forever_/Interface/AddOns/`, replacing matching files. Your saved layouts are in `WTF`, outside the installation folder. [Download the latest add-on ZIP](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeck.zip)

On your first login, type `/tartarus panels`. Choose **Analog** if you steer with the thumbstick, or **ESDF** or **WASD** if you move using those keys. Under **Panels**, choose **Native zones** for several panels or **Focus** for one switching panel. Use **Arrange panels** to position them and **Layouts** to save your setup.

Supports **WoW Forever 1.60.1**. [Illustrated add-on guide](addon/README.md) · [Native zones, Focus and compass diagrams](docs/curseforge/README.md)

To protect your bars, switch to each talent group, check the actions and type `/tdbars save` out of combat. Type `/reload` to write the saves to disk. Deck can then refill empty slots after a spec change. [Action bar recovery guide](addon/README.md#protect-action-bars-for-each-talent-group)

If a keypad button sends **Alt+F4**, [set up the optional Alt+6 shortcut](companion/README.md#use-altf4-as-alt6-in-wow-forever) before using that combination. The Windows companion and the add-on each have a switch for it.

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
