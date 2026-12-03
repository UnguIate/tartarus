# CurseForge visual guide

![Original cover illustration of a brass 5 × 3 keypad and compass](../images/keypad-and-compass.jpg)

## What happens when you hold Shift?

In the starting Analog layout, key 02 uses bar 6, slot 1. Hold Shift and it uses slot 7. Native zones show both layers side by side. Focus displays the active layer in the same space.

![Four Native zones with Shift highlighted; one Focus panel switching from the Native to the Shift assignment](../images/gallery-panel-modes.png)

## What does stick calibration change?

In this example, a comfortable forward push is angled 24° to the right at 75% travel. Calibration rotates it to straight ahead and preserves the 75% travel. Set your own forward angle in the optional Windows companion. [Windows setup and pairing](../../companion/README.md)

![Physical and corrected pointers compared at the same stick strength](../images/gallery-compass.png)

## Source files

- [CurseForge description](description.html) contains the listing text, alternative text and the two CurseForge-hosted figures. Paste it into the author dashboard’s **Description → Source code** editor when updating the listing.
- [Diagram generator](../art/gallery.py) draws the figures from the add-on’s keypad layout and compass artwork. From the repository root, run `python docs/art/gallery.py` with Pillow and DejaVu Sans and Serif installed. The generator also recognizes Matplotlib’s bundled DejaVu fonts.
- [Original cover artwork](../art/keypad-and-compass.png) is the full-resolution AI-generated illustration. The [gallery copy](../images/keypad-and-compass.jpg) uses JPEG for a smaller download.
- The [Native zone editor illustration](../images/native-zones.png) and [compass styles](../images/compass-styles.png) round out the gallery.

[CurseForge project](https://www.curseforge.com/wow/addons/tartarus-deck) · [Add-on installation guide](../../addon/README.md)
