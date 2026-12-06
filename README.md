# Super Mario Engine (EL2003 Semester Project, BCS Fall 2026)

Group:    Section: BCS-3D

## Team
- Sana Sheikh (25F-0779): Modules 1 to 8
- Nadia Farid (25F-0530): Modules 9 to 15

## Files
- MARIO.ASM: complete source code (all 15 modules)
- build.bat: builds MARIO.COM with NASM and runs it
- README.md: this file

## Build and run
1. Install NASM and DOSBox 0.74-3 or later.
2. Put MARIO.ASM and build.bat in one folder.
3. In DOSBox: mount C to that folder, type C:, then type build.bat.
   build.bat deletes the old MARIO.COM, assembles MARIO.ASM, and runs MARIO.COM.

## Controls
Left / Right arrows: move. Left Shift: run. Space: jump (hold for a higher jump).
Up / Down: move the menu highlight. Enter: select and continue. P: pause and resume.
Esc: back to the title, or exit from the title.

## Memory
The program shrinks its memory to 64 KB (INT 21h, AH=4Ah) and allocates a 64,000-byte
frame buffer with INT 21h, AH=48h. The buffer segment is stored in frameseg. The original
level map (origmap) and the working map (workmap) are kept in the program's segment, and
ResetMap copies origmap back over workmap after a death or a new game.

## Game states
TITLE, PLAYING, PAUSED, DYING, LIFE LOST, WIN, LEVEL COMPLETE, GAME OVER, EXIT. A state
variable selects the procedure to run through a jump table (RunState).

## Debug keys (active in this build)
T: sprite test screen. S: switch Small and Super Mario. C: set coins to 99.
K: set the clock to 5 seconds.

## Deviations from the manual
- Jump start speed is -6.5 px/frame (0F980h) instead of -5.5 (0FA80h) in Appendix A.5.
  -5.5 was too low to land on the blocks, so the jump is higher than the manual's value.
- Four debug keys (T, S, C, K) are included and listed above.

## Bonus features
None.

## Known limitations
- Only one level (World 1-1).
- No sound effects.
- Needs about 64 KB of free memory for the frame buffer. If it is not available,
  the program prints "Not enough memory" and exits.
- Movement is calculated once per frame, so on a slow computer Mario moves more
  slowly while the clock still runs in real time.
