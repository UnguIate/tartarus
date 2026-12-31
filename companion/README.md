# Tartarus Deck Companion for Windows

**[Download the Windows x64 installer](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Setup-Windows-x64.exe)** · [Portable ZIP](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Windows-x64.zip)

Use this optional app with a Tartarus V2 Pro in analogue stick mode. It measures the direction your thumb naturally pushes forward and shows the corrected direction beside it. You can also send the corrected stick to WoW with Tartarus Deck 1.48.0 or newer.

![A right-leaning physical stick input and the corresponding straight-ahead corrected input at the same strength.](forward-guide.png)

## Install the companion

1. Run **TartarusDeckCompanion-Setup-Windows-x64.exe**. To steer in WoW, leave **Install the ViGEmBus driver for WoW steering** selected. Clear it if you only want to calibrate the stick and see the two dials.
2. Setup installs the companion for your Windows account and skips the driver if a suitable version is already installed. When a driver install is needed, approve the Windows administrator prompt for the bundled, publisher-signed ViGEmBus 1.22.0 installer. The driver is shared across Windows accounts. Restart if prompted.
3. Open **Tartarus Deck Companion** from Start. Steering starts disconnected.

**Updating the companion.** CurseForge manages the WoW add-on. To update the Windows app, right-click the gold keypad in the Windows notification area, choose **Exit companion**, then run the latest companion installer. Setup reuses an existing compatible steering driver. Your saved forward angle is kept in your Windows profile. [Latest Windows installer](https://github.com/UnguIate/tartarus/releases/latest/download/TartarusDeckCompanion-Setup-Windows-x64.exe)

For a **portable setup**, choose **Extract All** on the ZIP and run **TartarusDeckCompanion.exe**. Both downloads include the .NET runtime. For steering with the portable copy, install the official driver separately if needed. Version 1.22.0 is the publisher’s final release. [Official driver](https://github.com/nefarius/ViGEmBus/releases/tag/v1.22.0) · [Upstream support status](https://docs.nefarius.at/projects/ViGEm/End-of-Life/)

To uninstall, exit the companion from its tray menu, then remove **Tartarus Deck Companion** in Windows Settings under **Apps**. The shared ViGEmBus driver stays available to other controller software.

## Set your forward direction

1. In Synapse, set the thumbstick to **Analogue**. Leave the keypad connected. The blue **Physical** dial shows the stick as Windows reads it.
2. Choose **Set my forward**. Let the stick centre, then hold it steadily in your comfortable forward position. The green **Corrected** dial should now point straight up. You can fine-tune the offset using the numeric field.

Calibration and the two dials work without a virtual controller driver. The app saves the angle locally in `%LOCALAPPDATA%\Tartarus Deck\forward-angle.txt`.

## Use the corrected stick in WoW

If you skipped the driver during setup, run the installer again and select **Install the ViGEmBus driver for WoW steering**.

1. In WoW, enable gamepad input and choose the add-on's **Analog preset**. With your character stopped and out of combat, disconnect any other Xbox 360 controllers or emulators. Type **`/tartarus pair`** to start pairing.
2. In the companion, choose **Enable steering** and let the stick centre. Within 60 seconds, return to WoW and type **`/tartarus pair`** again to confirm. Test forward, right and a partial push in a safe spot. You can also use the pairing button under **Compass → Stick calibration**.
3. Minimize or close the window to keep playing. Double-click the gold keypad in the Windows notification area to reopen it, or launch the app again. Right-click the tray icon for **Disconnect steering** or **Exit companion**. To return to your previous controller selection, type **`/tartarus unpair`** and choose **Disconnect steering** in the companion. Repeat pairing after a WoW reload, a new session or a reconnect.

The public app supports analogue input. Choose ESDF, WASD or a digital D-pad directly in the add-on and Synapse. Automatic Synapse profile switching and four-way key translation are outside this public build. If another Tartarus helper is already running, exit it before opening this app.

## Use Alt+F4 as Alt+6 in WoW Forever

This optional shortcut works without steering or the ViGEmBus driver. It starts off. Use version 1.49.0 or newer of both the add-on and the companion.

1. In WoW, leave Alt+6 free and type `/tdshield on` out of combat. Check that `/tdshield` reports **Matches Alt+F4** and the ability you expect for the current preset and talent group. [How the add-on chooses the slot](https://github.com/UnguIate/tartarus/blob/main/addon/README.md#keep-an-altf4-action-on-the-same-button)
2. In the companion, tick **Send Alt+6 for Alt+F4 in WoW Forever**. You can also toggle the shortcut from the tray. The setting is saved in `%LOCALAPPDATA%\Tartarus Deck\wow-alt6.txt`.
3. Keep the companion running while playing. If it reports a shortcut error, avoid Alt+F4 until the error is resolved. Use the game menu to exit WoW.

The Windows setting applies to all characters and keyboards while WoW Forever is in front. One press of Alt+F4 sends one Alt+6. Other apps keep the normal Windows shortcut. If you exit the companion or disable forwarding, Alt+F4 can close WoW again. To remove the extra binding on a character, use `/tdshield off`.

## Build and test

On 64-bit Windows with PowerShell 7, the .NET 10 SDK and Inno Setup 6, run the following from the repository root.

```powershell
./companion/package.ps1 -OutputDirectory ./dist
```

Packaging downloads the official ViGEmBus installer and checks its SHA-256 and Authenticode signature before bundling it. You can provide a previously downloaded copy with `-DriverInstaller <path>` or select your Inno Setup compiler with `-InnoCompiler <path>`.

Packaging runs the offline checks on the executable extracted from the finished ZIP. These cover forward capture, rotation at different stick strengths, control pass-through and conflicting controller states. Physical steering requires a real keypad, the driver and a WoW pairing.
