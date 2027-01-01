# Experimental mapped 16:9 background

Use the native developer installer on this branch with NESRecomp revision 2d20903d2ad4fbf61b3cc86a51524a4782f485ee and a supported personal cartridge. Build into a new folder. RC2 offline runtimes do not include this hook.

From PowerShell in the new game directory, set `$env:HARIKIRI_MAPPED_WIDE = '1'` and launch the game executable from that shell. Remove the variable with `Remove-Item Env:HARIKIRI_MAPPED_WIDE` and restart for stock mode.

The 426×240 canvas preserves the 256×240 center. Both 85-column margins sample the current nametables, scroll, tile patterns and palette. A seam check skips suspect rows. Mirrored or stale map pages can repeat scenery, and menus, split screens and bank switches may show incorrect margins. Offscreen actors and scene-specific camera rules still need title-specific work. No gameplay or collision changes.

Test with a C compiler using the NESRecomp runner/cyc and runner/include directories as include paths for test.c. Run once with the variable unset and again with it set to 1. The test simulates two distinct adjacent map pages. Windows and game-specific validation pending.