# Tartarus Deck

Put your World of Warcraft action bars in the shape of your keypad. Show your Native, Shift, Ctrl and Alt keys side by side, or use one Focus panel that changes as you hold each modifier.

**[Download the WoW add-on](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeck.zip)** · **[Download the Windows x64 companion](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Windows-x64.zip)** · [CurseForge](https://www.curseforge.com/wow/addons/tartarus-deck)

![Four evenly spaced keypad zones and the Native zone editor](docs/images/native-zones.png)

## Install the add-on

1. Extract the four folders from the add-on ZIP into your game's `_forever_/Interface/AddOns/` folder. Once CurseForge approves the project, you can also select **World of Warcraft: Forever** in its app and install **Tartarus Deck**.
2. Open WoW and type `/tartarus panels`. The first run starts **Off**. Select **Analog** if you steer with the thumbstick, or **ESDF** or **WASD** if you move using those keys.
3. Under **Panels**, choose **Native zones** for several panels or **Focus** for one switching panel. Start with **5 × 3** or **Full keypad**, then use **Arrange panels** to place them. Open **Layouts** to save your setup.

Supports **WoW Forever 1.60.1**. [Illustrated add-on guide](addon/README.md) · [Native zones, Focus and compass diagrams](docs/curseforge/README.md)

![First-run panel and movement options](docs/images/first-run.png)

## Use the Windows companion

The add-on works on its own. The optional companion measures your natural forward angle on a Tartarus analogue stick and shows the physical and corrected directions. The ZIP contains the compiled application and its .NET runtime.

1. [Download the Windows x64 ZIP](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Windows-x64.zip), choose **Extract All**, and open **TartarusDeckCompanion.exe**.
2. In Synapse, select analogue stick output. Choose **Set my forward** in the companion and follow its prompts. You can use both dials without installing a driver.
3. For corrected movement **in the game**, follow the driver's installation and controller pairing steps in the guide. The public companion supports analogue steering. Choose digital four-way mode and Synapse profiles manually.

![Physical and corrected stick directions at the same strength](companion/forward-guide.png)

[Windows installation and pairing guide](companion/README.md) · [All releases and checksums](https://github.com/UnguIate/tartarus/releases)

## Development

The `addon/` directory contains the Lua add-on, its artwork and tests. `companion/` contains the Windows application and its packaging script. Each guide includes build or test instructions. Please include your WoW version, preset and steps to reproduce when [reporting an issue](https://github.com/UnguIate/tartarus/issues).

### How an update reaches players

1. Edit the source in this Git checkout. Commit and push the changes to GitHub. GitHub Actions tests the add-on and builds and checks the Windows app on each push. Layouts saved in WoW stay on the player's computer.
2. For a release, update the versions in the add-on manifest and companion project. Build `TartarusDeck.zip` with `python addon/tools/package.py --output dist/TartarusDeck.zip` and the Windows download with `./companion/package.ps1 -OutputDirectory dist` in PowerShell 7 on Windows.
3. After the checks pass, tag the tested commit and publish a GitHub release with both ZIPs and their SHA-256 checksums. Keep the two download filenames the same so the links above always reach the latest release.
4. Submit the tested add-on ZIP to the [CurseForge author dashboard](https://authors.curseforge.com/#/projects/1848425/files) with its game version and release notes. CurseForge distributes approved releases. The Windows companion has its own GitHub download.
