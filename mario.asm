org 100h

jmp main

; ---------------- constants (module 1) ----------------
SCREEN_W    equ 320
SCREEN_H    equ 200
TILE_SIZE   equ 16
MAP_W       equ 60
MAP_H       equ 12
MAP_SIZE    equ MAP_W * MAP_H
MAP_PX_W    equ MAP_W * TILE_SIZE       ; 960
MAP_PX_H    equ MAP_H * TILE_SIZE       ; 192
MAX_CAMERA  equ MAP_PX_W - SCREEN_W     ; 640
TILE_COUNT  equ 16

; colours (default VGA palette)
C_BLACK     equ 0
C_GREEN     equ 2
C_RED       equ 4
C_BROWN     equ 6
C_GRAY      equ 7
C_SKY       equ 9
C_LGREEN    equ 10
C_LRED      equ 12
C_YELLOW    equ 14
C_WHITE     equ 15

; scan codes
KEY_ESC     equ 01h
KEY_ENTER   equ 1Ch
KEY_P       equ 19h
KEY_SPACE   equ 39h
KEY_LSHIFT  equ 2Ah
KEY_UP      equ 48h
KEY_DOWN    equ 50h
KEY_LEFT    equ 4Bh
KEY_RIGHT   equ 4Dh
KEY_T       equ 14h
KEY_S       equ 1Fh                 ; test key: Small / Super
KEY_C       equ 2Eh                 ; debug key: coins = 99
KEY_K       equ 25h                 ; debug key: clock = 5 seconds

; game limits
START_LIVES equ 3
MAX_LIVES   equ 99
START_TIME  equ 300
MAX_ENEMIES equ 8
COIN_LIFE   equ 100
TICKS_PER_SEC equ 30
CHAIN_STEP    equ 6069          ; old handler needs 18.2 calls a second:
CHAIN_LIMIT   equ 10000         ; 30 ticks * 6069 / 10000 = 18.2
CAM_MIDDLE    equ 160
MARIO_START_X equ 32
MARIO_START_Y equ 160               ; y of Mario's FEET (row 10 starts at y = 160)
MODE_SOLID    equ 0                 ; TestPoint: is the tile solid
MODE_FLAG     equ 1                 ; TestPoint: is the tile the flag pole

; enemies (module 11): 8 records of 16 bytes
ENEMY_SIZE    equ 16
ENEMY_SLOTS   equ 8
E_TYPE        equ 0                 ; 0 = free, 1 = Goomba, 2 = Koopa
E_STATE       equ 1                 ; 0 wait, 1 walk, 2 flat, 3 shell, 4 sliding shell
E_X           equ 2                 ; world x (word)
E_Y           equ 4                 ; y of the top (word)
E_XFRAC       equ 6
E_YFRAC       equ 7
E_SPEED       equ 8                 ; 8.8, always positive
E_DIR         equ 10                ; 0 = right, 1 = left
E_TIMER       equ 12                ; flat time or kick grace (word)
E_YSPEED      equ 14                ; 8.8
ET_GOOMBA     equ 1
ET_KOOPA      equ 2
ET_MUSHROOM   equ 3                 ; the mushroom uses an enemy record too
MUSHROOM_SPEED equ 0100h            ; 1.0 px/frame
ES_WAIT       equ 0
ES_WALK       equ 1
ES_FLAT       equ 2
ES_SHELL      equ 3
ES_SLIDE      equ 4
GOOMBA_SPEED  equ 0080h             ; 0.5
KOOPA_SPEED   equ 00C0h             ; 0.75
SHELL_SPEED   equ 0300h             ; 3.0
FLAT_TIME     equ 30                ; about 1 second
KICK_GRACE    equ 8                 ; frames a kicked shell ignores Mario
INVULN_TIME   equ 60                ; about 2 seconds

; game states (module 14)
ST_TITLE      equ 0
ST_PLAYING    equ 1
ST_PAUSED     equ 2
ST_DYING      equ 3
ST_LIFELOST   equ 4
ST_WIN        equ 5
ST_COMPLETE   equ 6
ST_GAMEOVER   equ 7
ST_EXIT       equ 8
DYING_TIME    equ 45                ; about 1.5 seconds
LIFELOST_TIME equ 60                ; about 2 seconds
WIN_WALK      equ 24                ; frames Mario walks to the castle
POLE_COL      equ 56                ; map column of the flag pole
BASE_FEET_Y   equ 144               ; feet y when he stands on the base block
DEATH_HOP     equ 0FB20h            ; -4.875 px/frame: rises about 48 pixels

; physics constants, 8.8 fixed point, about 30 frames a second (Appendix A.5)
WALK_ACCEL    equ 0020h             ; 0.125 px/frame
FRICTION      equ 0010h             ; 0.0625
MAX_WALK      equ 0180h             ; 1.5
MAX_RUN       equ 0280h             ; 2.5
GRAVITY       equ 0040h             ; 0.25
JUMP_START    equ 0F980h            ; -6.5 (was 0FA80h = -5.5, too low to land on the blocks)
JUMP_CUTOFF   equ 0FE00h            ; -2.0
MAX_FALL      equ 0400h             ; 4.0
STOMP_BOUNCE  equ 0FD00h            ; -3.0 (used in module 10)
MARIO_MAX_X   equ MAP_PX_W - TILE_SIZE

; tile codes
T_SKY       equ 0
T_GROUND    equ 1
T_BRICK     equ 2
T_QCOIN     equ 3
T_QMUSH     equ 4
T_EMPTY     equ 5
T_PIPE_TL   equ 6
T_PIPE_TR   equ 7
T_PIPE_BL   equ 8
T_PIPE_BR   equ 9
T_STAIR     equ 10
T_COIN      equ 11
T_POLE      equ 12
T_FLAGBASE  equ 13
T_POLETOP   equ 14
T_CASTLE    equ 15

;------Documented memory layout and variable groups-----
; interrupts and memory
oldint8off:   dw 0
oldint8seg:   dw 0
oldint9off:   dw 0
oldint9seg:   dw 0
frameseg:     dw 0
tickcount:    dw 0
lasttick:     dw 0
secticks:     dw 0
chainacc:     dw 0                      ; decides when to call the old handler
handlerson:   db 0

; keys
keystate:     times 128 db 0

; camera
camerax:      dw 0

; hero data
; position = whole pixels in a word + fraction in a byte (the level is wider
; than 256 pixels, so one 8.8 word is too small). Speed is a real 8.8 word.
; marioy is the y of the FEET, so the sprite top = marioy - height
mariox:       dw MARIO_START_X          ; whole pixels, world x
marioxfrac:   db 0                      ; fraction of a pixel
marioy:       dw MARIO_START_Y
marioyfrac:   db 0
marioxspeed:  dw 0                      ; 8.8, negative = left
marioyspeed:  dw 0                      ; 8.8, negative = up
facing:       db 0                      ; 0 = right, 1 = left
onground:     db 0                      ; 1 = standing on solid ground
form:         db 0                      ; 0 = Small, 1 = Super
health:       dw 1                      ; hp, 1 or 2
invulntimer:  dw 0                      ; ticks of invulnerability left
stompchain:   dw 0                      ; stomps since last on the ground
spaceprev:    db 0                      ; Space state in the last frame
prevfeety:    dw 0                      ; feet y in the last frame (stomp test)
dead:         db 0                      ; 1 = Mario fell into a pit
flagtouch:    db 0                      ; 1 = Mario touched the flag pole
flagrow:      dw 0                      ; map row of his feet at that moment

; enemies. record: type, state, x, y, x fraction, y fraction, speed,
; direction, spare, timer, y speed
enemies:      times ENEMY_SIZE * ENEMY_SLOTS db 0
eoldx:        dw 0                      ; position before an enemy moved
eoldfrac:     db 0
stomppoints:  dw 100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000

; start positions: 4 Goombas, 2 Koopas (two free slots at the end)
enemyinit:
    db ET_GOOMBA, ES_WAIT
    dw 256, 144
    db 0, 0
    dw GOOMBA_SPEED
    db 1, 0
    dw 0, 0
    db ET_GOOMBA, ES_WAIT
    dw 288, 144
    db 0, 0
    dw GOOMBA_SPEED
    db 1, 0
    dw 0, 0
    db ET_KOOPA, ES_WAIT
    dw 480, 144
    db 0, 0
    dw KOOPA_SPEED
    db 1, 0
    dw 0, 0
    db ET_GOOMBA, ES_WAIT
    dw 608, 144
    db 0, 0
    dw GOOMBA_SPEED
    db 1, 0
    dw 0, 0
    db ET_GOOMBA, ES_WAIT
    dw 704, 144
    db 0, 0
    dw GOOMBA_SPEED
    db 1, 0
    dw 0, 0
    db ET_KOOPA, ES_WAIT
    dw 784, 144
    db 0, 0
    dw KOOPA_SPEED
    db 1, 0
    dw 0, 0
    times 32 db 0

; sprite for every pose: stand, run, jump (Small first, then Super)
posetable:    dw spr_small_stand, spr_small_run, spr_small_jump
              dw spr_super_stand, spr_super_run, spr_super_jump

; score, coins, lives, clock (used in later modules)
score:        dw 0, 0                   ; 32 bit: low word, high word
coins:        dw 0
lives:        dw START_LIVES
clock:        dw START_TIME

; enemies will be added in later modules

; text and test variables
fontseg:      dw 0
fontoff:      dw 0
scorebuf:     db '000000', 0
numbuf:       times 8 db 0
ten:          dw 10

; game state machine
gamestate:    db ST_TITLE
menusel:      db 0                      ; 0 = START GAME, 1 = EXIT
statetimer:   dw 0
frameticks:   dw 0                      ; timer ticks since the last frame
winphase:     db 0                      ; 0 = slide down the pole, 1 = walk
mariohidden:  db 0
deathpit:     db 0                      ; 1 = Mario died in a pit
timebonus:    dw 0                      ; time left x 50
keyprev:      times 128 db 0            ; key snapshot of the previous frame
keycur:       times 128 db 0            ; key snapshot of this frame (taken once, at the start)

; one address per state, the state number is the index
statetable:   dw StateTitle, StatePlaying, StatePaused, StateDying
              dw StateLifeLost, StateWin, StateComplete, StateGameOver
              dw StateExit

; points for touching the flag pole, index = map row of Mario's feet
flagpts:      dw 5000, 5000, 5000, 5000, 2000, 800, 400, 400, 100, 100, 100, 100

s_title:      db 'SUPER MARIO', 0
s_engine:     db 'E N G I N E', 0
s_start:      db 'START GAME', 0
s_exit:       db 'EXIT', 0
s_team1:      db 'Group: 25F-0779(Sana Sheikh)', 0
s_team2:      db '25F-0530(Nadia Farid)', 0
s_ctl:        db 'CONTROLS', 0
s_c1:         db 'Left/Right: Move', 0
s_c2:         db 'Shift: Run', 0
s_c3:         db 'Space: Jump', 0
s_c4:         db 'Hold Space: Higher', 0
s_c5:         db 'Up/Down: Menu', 0
s_c6:         db 'Enter: Select', 0
s_c7:         db 'P: Pause/Resume', 0
s_c8:         db 'Esc: Back/Exit', 0
s_paused:     db 'PAUSED', 0
s_pausehelp:  db 'P RESUME   ESC TITLE', 0
s_world:      db 'WORLD 1-1', 0
s_gameover:   db 'GAME OVER', 0
s_final:      db 'FINAL SCORE', 0
s_enter:      db 'PRESS ENTER', 0
s_complete:   db 'LEVEL COMPLETE', 0
s_score:      db 'SCORE', 0
s_coins:      db 'COINS', 0
s_timeleft:   db 'TIME LEFT', 0
s_times50:    db 'X 50', 0
s_bonus:      db 'BONUS', 0
testmode:     db 0
lastt:        db 0
lasts:        db 0

msgnomem:     db 'Not enough memory', 13, 10, '$'

lblscore:     db 'SCORE', 0
lblcoins:     db 'COINS', 0
lblworld:     db 'WORLD', 0
lbltime:      db 'TIME', 0
lbllives:     db 'LIVES', 0
lblhealth:    db 'HEALTH', 0
txtworld:     db '1-1', 0
txtmx:        db 'MX', 0
txtcx:        db 'CX', 0
txtsx:        db 'SX', 0

; keys shown by DrawKeyTest: right, shift, space
testkeys:     db KEY_RIGHT, KEY_LSHIFT, KEY_SPACE

; sprite test screen (press T): x, y, sprite, flags
; flags: 1 = mirror, 2 = 32 rows high, 4 = blink
spritetests:
    dw 8,24,spr_small_stand,0
    dw 32,24,spr_small_run,0
    dw 56,24,spr_small_jump,0
    dw 80,24,spr_mushroom,0
    dw 104,24,spr_coin,0
    dw 128,24,spr_goomba,0
    dw 152,24,spr_goomba_flat,0
    dw 176,24,spr_koopa,0
    dw 200,24,spr_shell,0
    dw 8,48,spr_small_stand,1
    dw 32,48,spr_small_run,1
    dw 56,48,spr_small_jump,1
    dw 80,48,spr_mushroom,1
    dw 104,48,spr_coin,1
    dw 128,48,spr_goomba,1
    dw 152,48,spr_goomba_flat,1
    dw 176,48,spr_koopa,1
    dw 200,48,spr_shell,1
    dw 8,80,spr_super_stand,2
    dw 32,80,spr_super_run,2
    dw 56,80,spr_super_jump,2
    dw 96,80,spr_super_stand,3
    dw 120,80,spr_super_run,3
    dw 144,80,spr_super_jump,3
    dw -8,130,spr_small_stand,0
    dw 312,130,spr_small_stand,0
    dw -8,150,spr_small_stand,1
    dw 312,150,spr_small_stand,1
    dw 232,-8,spr_small_run,0
    dw 232,192,spr_small_run,0
    dw 260,-16,spr_super_stand,2
    dw 200,180,spr_super_stand,2
    dw 270,100,spr_small_stand,4
    dw 7FFFh

; colours shown on the test bar
testcolors:   db C_SKY, C_GREEN, C_LGREEN, C_BROWN, C_RED, C_LRED, C_YELLOW, C_WHITE, C_GRAY

; ---------------- level map ----------------
; written as characters so the level can be read in the file.
; 0 sky  1 ground  2 brick  3 ?coin  4 ?mushroom  5 empty block
; 6 7 8 9 pipe (top left, top right, bottom left, bottom right)
; A stair  B coin  C pole  D flag base  E pole top  F castle
; (codes 0 to 12 are the same as Appendix A.2, 13 to 15 are extra)
; InitLevel turns the characters into tile codes.
; each row is 60 columns, written as 6 pieces of 10
;---Adjusted level layout to meet Section 5.15 and reachability---
origmap:
    db '0000000000','0000000000','0000000000','0000000000','0000000000','0000000000'   ; row 0 (hud)
    db '0000000000','0000000000','0000000000','0000000000','0000000000','0000000000'   ; row 1
    db '0000000000','0000000000','0000000000','0000000000','0000000000','000000E000'   ; row 2
    db '0000000000','0000000000','0000000000','0000000000','0000000000','000000C000'   ; row 3
    db '0000000000','0000000000','0000000000','000000BBB0','0000000000','000000C000'   ; row 4
    db '0000000000','0000000000','0000000003','0000000000','0000000000','000000C000'   ; row 5
    db '0000000000','4000030000','2232200000','0000224200','0000000000','0000A0C000'   ; row 6
    db '0000000000','0000000000','0000000000','0BBB000000','06700BB000','000AA0C0FF'   ; row 7
    db '0000000000','00000000BB','0000006700','0000000000','0890000000','00AAA0C0FF'   ; row 8
    db '0000000000','0000000000','0000008900','0000000000','0890000000','0AAAA0D0FF'   ; row 9
    db '1111111111','1111111111','1111111111','1000111111','1111100111','1111111111'   ; row 10
    db '1111111111','1111111111','1111111111','1000111111','1111100111','1111111111'   ; row 11

workmap:      times MAP_SIZE db 0

; ---------------- tile pictures ----------------
; each picture is a list of rectangles: x, y, width, height, colour
; the list ends with 0FFh. coordinates are inside the 16 x 16 tile.
;-----Replaced placeholder tile art with original artwork---
tilelist:
    dw art_sky, art_ground, art_brick, art_q, art_q, art_empty
    dw art_ptl, art_ptr, art_pbl, art_pbr
    dw art_stair, art_coin, art_pole, art_stair, art_poletop, art_castle

art_sky:
    db 0FFh

art_ground:
    db 0,0,16,16,C_BROWN        ; dirt
    db 0,0,16,3,C_GREEN         ; thinner grass
    db 0,3,16,1,C_LGREEN        ; light grass edge
    db 3,8,2,2,C_BLACK          ; dirt speck
    db 10,12,2,2,C_BLACK        ; dirt speck
    db 0FFh

art_brick:
    db 0,0,16,16,C_RED
    db 0,5,16,1,C_BLACK
    db 0,10,16,1,C_BLACK
    db 0,15,16,1,C_BLACK
    db 7,0,1,5,C_BLACK
    db 3,6,1,4,C_BLACK
    db 11,6,1,4,C_BLACK
    db 7,11,1,4,C_BLACK
    db 0FFh

art_q:
    db 0,0,16,16,C_BLACK
    db 1,1,14,14,C_WHITE
    db 5,3,6,2,C_BLACK
    db 4,5,2,2,C_BLACK
    db 9,5,2,3,C_BLACK
    db 7,8,4,2,C_BLACK
    db 7,10,2,2,C_BLACK
    db 7,13,2,2,C_BLACK
    db 0FFh

art_empty:
    db 0,0,16,16,C_BROWN
    db 0,0,16,1,C_BLACK
    db 0,15,16,1,C_BLACK
    db 0,0,1,16,C_BLACK
    db 15,0,1,16,C_BLACK
    db 0FFh

art_ptl:
    db 0,0,16,16,C_BLACK
    db 1,1,15,14,C_LGREEN
    db 3,2,2,12,C_WHITE
    db 0FFh

art_ptr:
    db 0,0,16,16,C_BLACK
    db 0,1,15,14,C_GREEN
    db 0FFh

art_pbl:
    db 1,0,15,16,C_LGREEN
    db 1,0,1,16,C_BLACK
    db 4,0,2,16,C_WHITE
    db 0FFh

art_pbr:
    db 0,0,15,16,C_GREEN
    db 14,0,1,16,C_BLACK
    db 0FFh

art_coin:
    db 6,2,4,12,C_YELLOW
    db 4,4,8,8,C_YELLOW
    db 7,5,2,6,C_BROWN
    db 0FFh

art_stair:
    db 0,0,16,16,C_BLACK
    db 1,1,14,14,C_GRAY
    db 0FFh

art_pole:
    db 7,0,2,16,C_GREEN
    db 0FFh

art_poletop:
    db 7,6,2,10,C_GREEN
    db 5,2,6,6,C_LGREEN
    db 0FFh

art_castle:
    db 0,0,16,16,C_RED
    db 0,7,16,1,C_BLACK
    db 0FFh

art_heart_full:
    db 1,0,2,1,C_LRED
    db 4,0,2,1,C_LRED
    db 0,1,7,2,C_LRED
    db 1,3,5,1,C_LRED
    db 2,4,3,1,C_LRED
    db 3,5,1,1,C_LRED
    db 0FFh

art_heart_empty:
    db 1,0,2,1,C_GRAY
    db 4,0,2,1,C_GRAY
    db 0,1,7,2,C_GRAY
    db 1,3,5,1,C_GRAY
    db 2,4,3,1,C_GRAY
    db 3,5,1,1,C_GRAY
    db 0FFh

; ---------------- sprites ----------------
; every sprite is 16 pixels wide, one character per pixel.
; . is transparent. 0-9 and A-F are the colour numbers 0 to 15
; (colour 0 is transparent, so dark grey 8 is used for black parts).
; 4 red  1 blue  6 brown  C skin  8 dark grey  F white
; E yellow  A light green  2 green
; InitSprites turns the characters into colour numbers.
; a sprite is 16 rows (Super Mario is 32 rows).
sprites_begin:
spr_small_stand:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db '.444411111144...'
    db '.CC4E1111E4CC...'
    db '.CCC111111CCC...'
    db '..11111111111...'
    db '..1111...1111...'
    db '.666......666...'
    db '6666......6666..'
spr_small_run:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db '.444411111144...'
    db '.CC4E1111E4CC...'
    db '.CCC111111CCC...'
    db '..11111111111...'
    db '.666111..11.....'
    db '6666.....1666...'
    db '666.......666...'
spr_small_jump:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db 'CC.444111144.CC.'
    db 'CC.4E1111E4..C..'
    db '...111111111....'
    db '.11111111111....'
    db '.1111....1111...'
    db '666.......666...'
    db '666......6666...'
spr_super_stand:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db '.444411111144...'
    db '.444411111144...'
    db '.CC4E1111E4CC...'
    db '.CCC111111CCC...'
    db '.CCC111111CCC...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '..1111...1111...'
    db '.666......666...'
    db '6666.....6666...'
    db '6666.....6666...'
    db '6666.....6666...'
spr_super_run:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db '.444411111144...'
    db '.444411111144...'
    db '.CC4E1111E4CC...'
    db '.CCC111111CCC...'
    db '.CCC111111CCC...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '.1111111..1111..'
    db '.1111.....1111..'
    db '1111......1111..'
    db '1111.......1111.'
    db '111.........111.'
    db '111.........111.'
    db '1111........1111'
    db '666.........666.'
    db '666.........666.'
spr_super_jump:
    db '....44444.......'
    db '...444444444....'
    db '...666CC8C......'
    db '..6C6CCC8CCC....'
    db '..6C66CCC8CCC...'
    db '..666CCCC8888...'
    db '....CCCCCCC.....'
    db '...4414444......'
    db '..44414414444...'
    db '.444411111144...'
    db 'CC.444111144.CC.'
    db 'CC.4E1111E4..C..'
    db 'CC.111111111....'
    db '.CCC111111CCC...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..11111111111...'
    db '..1111....1111..'
    db '..1111....1111..'
    db '..1111....1111..'
    db '..1111....1111..'
    db '..1111....1111..'
    db '..1111....1111..'
    db '.1111......1111.'
    db '.1111......1111.'
    db '.1111......1111.'
    db '666........666..'
    db '666........666..'
    db '666........666..'
    db '666.......6666..'
spr_goomba:
    db '................'
    db '................'
    db '................'
    db '......6666......'
    db '....66666666....'
    db '...6666666666...'
    db '..666666666666..'
    db '.66F8F6666F8F66.'
    db '.66F8F6666F8F66.'
    db '.66666666666666.'
    db '.66666666666666.'
    db '..666FFFFFF666..'
    db '....FFFFFFFF....'
    db '....FFFFFFFF....'
    db '..8888....8888..'
    db '.888888..888888.'
spr_goomba_flat:
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '....66666666....'
    db '..666666666666..'
    db '.66F8F6666F8F66.'
    db '.66666666666666.'
    db '..FFFFFFFFFFFF..'
    db '.888888..888888.'
spr_koopa:
    db '................'
    db '................'
    db '................'
    db '.....EEEE.......'
    db '.....E8EE.......'
    db '.....EEEEE......'
    db '....EEEE........'
    db '...22AAAA22.....'
    db '..2AAA22AAA2....'
    db '..2AA2222AA2.E..'
    db '..2AAA22AAA2EE..'
    db '..22AAAAAA22E...'
    db '...22222222.....'
    db '..EEEEEEEEEE....'
    db '..EE.EEEE.EE....'
    db '.888.8888.888...'
spr_shell:
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '................'
    db '....22222222....'
    db '..222AAAAAA222..'
    db '.22AA2AAAA2AA22.'
    db '.2AAA2AAAA2AAA2.'
    db '.22AA2AAAA2AA22.'
    db '..222AAAAAA222..'
    db '..FFFFFFFFFFFF..'
    db '.FFFFFFFFFFFFFF.'
    db '..FFFFFFFFFFFF..'
    db '...888....888...'
spr_mushroom:
    db '................'
    db '................'
    db '................'
    db '....44444444....'
    db '..444FF44FF444..'
    db '.44FFFF44FFFF44.'
    db '.44FFFF44FFFF44.'
    db '4444FF4444FF4444'
    db '4444444444444444'
    db '.44444444444444.'
    db '..444444444444..'
    db '....FFFFFFFF....'
    db '...FFF8FF8FFF...'
    db '...FFF8FF8FFF...'
    db '...FFFFFFFFFF...'
    db '....FFFFFFFF....'
spr_coin:
    db '................'
    db '......EEEE......'
    db '.....EEEEEE.....'
    db '....EEEEEEEE....'
    db '....EEE66EEE....'
    db '...EEEE66EEEE...'
    db '...EEEE66EEEE...'
    db '...EEEE66EEEE...'
    db '...EEEE66EEEE...'
    db '...EEEE66EEEE...'
    db '...EEEE66EEEE...'
    db '....EEE66EEE....'
    db '....EEEEEEEE....'
    db '.....EEEEEE.....'
    db '......EEEE......'
    db '................'
sprites_end:

; ---------------- procedures ----------------

; name:    SetVideoMode
; purpose: set the video mode with BIOS
; inputs:  stack: mode number (13h graphics, 03h text)
; outputs: none
; changes: none
SetVideoMode:
    push bp
    mov bp, sp
    push ax
    mov ax, [bp+4]
    xor ah, ah
    int 10h
    pop ax
    pop bp
    ret 2

; name:    ClearBuffer
; purpose: fill the whole frame buffer with one colour
; inputs:  stack: colour
; outputs: none
; changes: none
ClearBuffer:
    push bp
    mov bp, sp
    push ax
    push cx
    push di
    push es
    mov es, [frameseg]
    xor di, di
    mov ax, [bp+4]
    mov ah, al
    mov cx, 32000
    cld
    rep stosw
    pop es
    pop di
    pop cx
    pop ax
    pop bp
    ret 2

; name:    CopyBufferToScreen
; purpose: copy the frame buffer to video memory
; inputs:  none
; outputs: none
; changes: none
CopyBufferToScreen:
    push ax
    push cx
    push si
    push di
    push ds
    push es
    mov ax, 0A000h
    mov es, ax
    mov ds, [frameseg]
    xor si, si
    xor di, di
    mov cx, 32000
    cld
    rep movsw
    pop es
    pop ds
    pop di
    pop si
    pop cx
    pop ax
    ret

; name:    SetupMemory
; purpose: free extra memory, then get 64000 bytes for the frame buffer
; inputs:  none
; outputs: carry flag = 1 if it failed, frameseg is filled if it worked
; changes: none (except the carry flag)
SetupMemory:
    push ax
    push bx
    push es
    mov ax, cs
    mov es, ax
    mov bx, 1000h
    mov ah, 4Ah
    int 21h
    jc setupmemory_end
    mov bx, 0FA0h
    mov ah, 48h
    int 21h
    jc setupmemory_end
    mov [frameseg], ax
    clc
setupmemory_end:
    pop es
    pop bx
    pop ax
    ret

; name:    FreeMemory
; purpose: give the frame buffer memory back to DOS
; inputs:  none
; outputs: none
; changes: none
FreeMemory:
    push ax
    push es
    cmp word [frameseg], 0
    je freememory_end
    mov ax, [frameseg]
    mov es, ax
    mov ah, 49h
    int 21h
    mov word [frameseg], 0
freememory_end:
    pop es
    pop ax
    ret

;-----Tested and documented interrupt handlers and clean exit----
; name:    TimerHandler
; purpose: our INT 8, runs 30 times a second. It counts the tick, then
;          calls the original handler 18.2 times a second (chaining) so the
;          DOS clock keeps the right time. The original handler sends the
;          end-of-interrupt itself, in the other ticks we send it.
; inputs:  none
; outputs: tickcount goes up
; changes: none
TimerHandler:
    push ax
    push ds
    mov ax, cs
    mov ds, ax
    inc word [tickcount]
    add word [chainacc], CHAIN_STEP
    cmp word [chainacc], CHAIN_LIMIT
    jb th_eoi
    sub word [chainacc], CHAIN_LIMIT
    pushf
    call far [oldint8off]
    jmp th_end
th_eoi:
    mov al, 20h
    out 20h, al
th_end:
    pop ds
    pop ax
    iret

; name:    KeyboardHandler
; purpose: our INT 9, keystate is 1 while a key is down and 0 when released
; inputs:  none
; outputs: keystate table
; changes: none
KeyboardHandler:
    push ax
    push bx
    push ds
    mov ax, cs
    mov ds, ax
    in al, 60h
    cmp al, 0E0h
    je key_end
    mov bl, al
    and bl, 7Fh
    xor bh, bh
    test al, 80h
    jnz key_release
    mov byte [keystate + bx], 1
    jmp key_end
key_release:
    mov byte [keystate + bx], 0
key_end:
    mov al, 20h
    out 20h, al
    pop ds
    pop bx
    pop ax
    iret

; name:    InstallHandlers
; purpose: save old INT 8 and INT 9, install ours, set timer to about 30 Hz
; inputs:  none
; outputs: none
; changes: none
InstallHandlers:
    push ax
    push bx
    push dx
    push es

    mov ax, 3508h
    int 21h
    mov [oldint8off], bx
    mov [oldint8seg], es
    mov ax, 3509h
    int 21h
    mov [oldint9off], bx
    mov [oldint9seg], es

    mov byte [handlerson], 1

    mov dx, TimerHandler
    mov ax, 2508h
    int 21h
    mov dx, KeyboardHandler
    mov ax, 2509h
    int 21h

    mov al, 36h
    out 43h, al
    mov ax, 39772
    out 40h, al
    mov al, ah
    out 40h, al

    pop es
    pop dx
    pop bx
    pop ax
    ret

; name:    RestoreHandlers
; purpose: put back the old vectors and the normal timer speed
; inputs:  none
; outputs: none
; changes: none
RestoreHandlers:
    push ax
    push bx
    push cx
    push dx
    push si
    push ds
    cmp byte [handlerson], 0
    je restore_end

    mov al, 36h
    out 43h, al
    xor al, al
    out 40h, al
    out 40h, al

    mov dx, [oldint8off]
    mov bx, [oldint8seg]
    mov cx, [oldint9off]
    mov si, [oldint9seg]

    mov ds, bx
    mov ax, 2508h
    int 21h
    mov dx, cx
    mov ds, si
    mov ax, 2509h
    int 21h

    mov ax, cs
    mov ds, ax
    mov byte [handlerson], 0
restore_end:
    pop ds
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; name:    PutPixel
; purpose: draw one pixel in the frame buffer (offset = y*256 + y*64 + x)
; inputs:  stack: x, y, colour (pushed in this order)
; outputs: none
; changes: none
; pixels outside the screen are not drawn
PutPixel:
    push bp
    mov bp, sp
    push ax
    push bx
    push di
    push es
    mov ax, [bp+8]              ; x
    cmp ax, SCREEN_W
    jae pp_end
    mov bx, [bp+6]              ; y
    cmp bx, SCREEN_H
    jae pp_end
    mov di, bx
    shl di, 8                   ; y * 256
    shl bx, 6                   ; y * 64
    add di, bx
    add di, ax                  ; + x
    mov es, [frameseg]
    mov al, [bp+4]
    mov [es:di], al
pp_end:
    pop es
    pop di
    pop bx
    pop ax
    pop bp
    ret 6

; name:    FillRect
; purpose: draw a filled rectangle in the frame buffer
; inputs:  stack: x, y, width, height, colour (pushed in this order)
; outputs: none
; changes: none
; x and y can be negative, the part outside the screen is cut off
FillRect:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    mov bx, [bp+12]             ; x
    mov dx, [bp+10]             ; y
    mov cx, [bp+8]              ; width
    mov si, [bp+6]              ; height

    cmp bx, 0                   ; cut the left side
    jge fr_xok1
    add cx, bx
    xor bx, bx
fr_xok1:
    mov ax, bx                  ; cut the right side
    add ax, cx
    cmp ax, SCREEN_W
    jle fr_xok2
    mov cx, SCREEN_W
    sub cx, bx
fr_xok2:
    cmp cx, 0
    jg _sk0
    jmp fr_end
_sk0:

    cmp dx, 0                   ; cut the top
    jge fr_yok1
    add si, dx
    xor dx, dx
fr_yok1:
    mov ax, dx                  ; cut the bottom
    add ax, si
    cmp ax, SCREEN_H
    jle fr_yok2
    mov si, SCREEN_H
    sub si, dx
fr_yok2:
    cmp si, 0
    jle fr_end

    mov di, dx
    shl di, 8                   ; y * 256
    shl dx, 6                   ; y * 64
    add di, dx
    add di, bx                  ; + x
    mov es, [frameseg]
    mov al, [bp+4]
    cld
fr_row:
    push cx
    rep stosb
    pop cx
    add di, SCREEN_W
    sub di, cx                  ; go to the start of the next row
    dec si
    jnz fr_row
fr_end:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

; name:    DrawRectList
; purpose: draw a list of rectangles (x, y, w, h, colour) ending with 0FFh
; inputs:  stack: screen x, screen y, address of the list
; outputs: none
; changes: none
DrawRectList:
    push bp
    mov bp, sp
    push ax
    push si
    mov si, [bp+4]
drl_next:
    mov al, [si]
    cmp al, 0FFh
    je drl_end
    xor ah, ah
    add ax, [bp+8]              ; x + screen x
    push ax
    mov al, [si+1]
    xor ah, ah
    add ax, [bp+6]              ; y + screen y
    push ax
    mov al, [si+2]
    xor ah, ah
    push ax                     ; width
    mov al, [si+3]
    xor ah, ah
    push ax                     ; height
    mov al, [si+4]
    xor ah, ah
    push ax                     ; colour
    call FillRect
    add si, 5
    jmp drl_next
drl_end:
    pop si
    pop ax
    pop bp
    ret 6

; name:    DrawTile
; purpose: draw one 16 x 16 tile
; inputs:  stack: tile code, screen x, screen y
; outputs: none
; changes: none
DrawTile:
    push bp
    mov bp, sp
    push bx
    push si
    mov bx, [bp+8]              ; tile code
    cmp bx, TILE_COUNT
    jae dt_end
    shl bx, 1                   ; table of words
    mov si, [tilelist + bx]
    push word [bp+6]
    push word [bp+4]
    push si
    call DrawRectList
dt_end:
    pop si
    pop bx
    pop bp
    ret 6

; name:    GetTile
; purpose: find the tile code at a pixel position of the level
; inputs:  stack: pixel x, pixel y (world position)
; outputs: AX = tile code (sky if outside the map)
; changes: AX
GetTile:
    push bp
    mov bp, sp
    push bx
    push dx
    mov bx, [bp+6]              ; pixel x
    cmp bx, MAP_PX_W
    jae gt_sky
    mov ax, [bp+4]              ; pixel y
    cmp ax, MAP_PX_H
    jae gt_sky
    shr bx, 4                   ; column
    shr ax, 4                   ; row
    mov dx, ax
    shl ax, 6                   ; row * 64
    shl dx, 2                   ; row * 4
    sub ax, dx                  ; row * 60
    add bx, ax                  ; + column
    mov al, [workmap + bx]
    xor ah, ah
    jmp gt_end
gt_sky:
    mov ax, T_SKY
gt_end:
    pop dx
    pop bx
    pop bp
    ret 4

; name:    InitLevel
; purpose: change the characters of origmap into tile codes
; inputs:  none
; outputs: origmap holds tile codes
; changes: none
InitLevel:
    push ax
    push cx
    push si
    mov si, origmap
    mov cx, MAP_SIZE
il_loop:
    mov al, [si]
    sub al, '0'
    cmp al, 9
    jbe il_store
    sub al, 7                   ; 'A' becomes 10, 'F' becomes 15
il_store:
    mov [si], al
    inc si
    loop il_loop
    pop si
    pop cx
    pop ax
    ret

; name:    ResetMap
; purpose: copy the original map over the working map
; inputs:  none
; outputs: workmap is the same as origmap
; changes: none
ResetMap:
    push ax
    push cx
    push si
    push di
    push es
    mov ax, ds
    mov es, ax
    mov si, origmap
    mov di, workmap
    mov cx, MAP_SIZE
    cld
    rep movsb
    pop es
    pop di
    pop si
    pop cx
    pop ax
    ret

; name:    DrawMap
; purpose: draw the visible part of the working map (rows 1 to 11)
; inputs:  stack: camera x
; outputs: none
; changes: none
; first column = camera / 16, it starts at screen x = -(camera mod 16)
DrawMap:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov ax, [bp+4]
    mov si, ax
    shr si, 4                   ; first column
    and ax, 15
    neg ax
    mov di, ax                  ; screen x of the first column
    mov dx, 1                   ; row (row 0 is the hud)
dm_row:
    xor cx, cx                  ; column counter 0 to 20
dm_col:
    mov ax, si
    add ax, cx                  ; map column
    cmp ax, MAP_W
    jb _sk1
    jmp dm_nextrow
_sk1:
    mov bx, dx
    shl bx, 6                   ; row * 64
    push ax
    mov ax, dx
    shl ax, 2                   ; row * 4
    sub bx, ax                  ; row * 60
    pop ax
    add bx, ax                  ; + column
    mov al, [workmap + bx]
    xor ah, ah
    cmp ax, T_SKY
    je dm_skip
    push ax                     ; tile code
    mov ax, cx
    shl ax, 4
    add ax, di
    push ax                     ; screen x
    mov ax, dx
    shl ax, 4
    push ax                     ; screen y
    call DrawTile
dm_skip:
    inc cx
    cmp cx, 21
    jae _sk2
    jmp dm_col
_sk2:
dm_nextrow:
    inc dx
    cmp dx, MAP_H
    jae _sk3
    jmp dm_row
_sk3:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 2

; name:    DrawColorBar
; purpose: test bar, black strip with one square for every game colour
; inputs:  none
; outputs: none
; changes: none
DrawColorBar:
    push ax
    push bx
    push 0
    push 0
    push SCREEN_W
    push 16
    push C_BLACK
    call FillRect
    xor bx, bx
cb_loop:
    mov ax, bx
    shl ax, 5                   ; bx * 32
    add ax, 8
    push ax                     ; x
    push 3                      ; y
    push 24                     ; width
    push 10                     ; height
    mov al, [testcolors + bx]
    xor ah, ah
    push ax                     ; colour
    call FillRect
    inc bx
    cmp bx, 9
    jb cb_loop
    pop bx
    pop ax
    ret

; name:    InitFont
; purpose: get the address of the 8 x 8 letter shapes stored in the BIOS
; inputs:  none
; outputs: fontseg and fontoff are filled
; changes: none
InitFont:
    push ax
    push bx
    push cx
    push dx
    push bp
    push es
    mov ax, 1130h
    mov bh, 3
    int 10h
    mov [fontseg], es
    mov [fontoff], bp
    pop es
    pop bp
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; name:    InitSprites
; purpose: change the characters of the sprite data into colour numbers
; inputs:  none
; outputs: sprite data holds colour numbers
; changes: none
InitSprites:
    push ax
    push cx
    push si
    mov si, sprites_begin
    mov cx, sprites_end - sprites_begin
isp_loop:
    mov al, [si]
    cmp al, '.'
    jne isp_hex
    xor al, al
    jmp isp_store
isp_hex:
    sub al, '0'
    cmp al, 9
    jbe isp_store
    sub al, 7                   ; 'A' becomes 10, 'F' becomes 15
isp_store:
    mov [si], al
    inc si
    loop isp_loop
    pop si
    pop cx
    pop ax
    ret

; name:    DrawSprite
; purpose: draw a sprite in the frame buffer, colour 0 is not drawn
; inputs:  stack: x, y, address of the sprite, flags (pushed in this order)
;          flags: bit 0 = mirror (face left), bit 1 = 32 rows high,
;                 bit 2 = blink (not drawn on every second frame)
; outputs: none
; changes: none
; x and y can be negative, every pixel outside the screen is skipped
DrawSprite:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    test word [bp+4], 4        ; blink flag
    jz ds_go
    test word [tickcount], 1
    jz ds_go
    jmp ds_end                 ; odd frame: draw nothing
ds_go:
    mov es, [frameseg]
    mov dx, 16                 ; number of rows
    test word [bp+4], 2
    jz ds_height
    mov dx, 32
ds_height:
    mov si, [bp+6]             ; start of the current row of the sprite
    mov bx, [bp+8]             ; screen y of the current row
ds_row:
    cmp bx, SCREEN_H
    jb _sk4
    jmp ds_nextrow   ; row is outside the screen
_sk4:
    mov di, bx
    shl di, 8
    mov ax, bx
    shl ax, 6
    add di, ax                 ; di = y * 320
    xor cx, cx                 ; column 0 to 15
ds_col:
    mov ax, [bp+10]
    add ax, cx                 ; screen x
    cmp ax, SCREEN_W
    jae ds_nextcol             ; pixel is outside the screen
    push di
    add di, ax                 ; offset in the frame buffer
    push si
    test word [bp+4], 1
    jz ds_normal
    add si, 15                 ; mirrored: read the row from the right
    sub si, cx
    jmp ds_fetch
ds_normal:
    add si, cx
ds_fetch:
    mov al, [si]
    pop si
    cmp al, 0
    je ds_nowrite
    mov [es:di], al
ds_nowrite:
    pop di
ds_nextcol:
    inc cx
    cmp cx, 16
    jae _sk5
    jmp ds_col
_sk5:
ds_nextrow:
    add si, 16
    inc bx
    dec dx
    jz ds_end
    jmp ds_row
ds_end:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 8

; name:    DrawChar
; purpose: draw one 8 x 8 letter or digit
; inputs:  stack: x, y, ASCII code, colour (pushed in this order)
; outputs: none
; changes: none
DrawChar:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push es
    mov es, [fontseg]
    mov ax, [bp+6]
    xor ah, ah
    shl ax, 3                  ; 8 bytes for every character
    add ax, [fontoff]
    mov si, ax
    xor bx, bx                 ; row 0 to 7
ch_row:
    mov dl, [es:si+bx]         ; the 8 pixels of this row
    xor cx, cx                 ; column 0 to 7
ch_col:
    test dl, 80h
    jz ch_next
    mov ax, [bp+10]
    add ax, cx
    push ax                    ; x
    mov ax, [bp+8]
    add ax, bx
    push ax                    ; y
    push word [bp+4]           ; colour
    call PutPixel
ch_next:
    shl dl, 1
    inc cx
    cmp cx, 8
    jb ch_col
    inc bx
    cmp bx, 8
    jb ch_row
    pop es
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 8

; name:    DrawText
; purpose: draw a text that ends with a zero byte
; inputs:  stack: x, y, address of the text, colour
; outputs: none
; changes: none
DrawText:
    push bp
    mov bp, sp
    push ax
    push bx
    push si
    mov si, [bp+6]
    mov bx, [bp+10]            ; current x
txt_loop:
    mov al, [si]
    cmp al, 0
    je txt_end
    xor ah, ah
    push bx
    push word [bp+8]
    push ax
    push word [bp+4]
    call DrawChar
    add bx, 8
    inc si
    jmp txt_loop
txt_end:
    pop si
    pop bx
    pop ax
    pop bp
    ret 8

; name:    ToDecimal
; purpose: turn a 32 bit number into decimal digits (text in numbuf).
;          The number is divided by 10 again and again. Every remainder is
;          pushed on the stack, then popped in reverse order, so the most
;          significant digit comes out first.
;          32 bit / 10 is done in two DIV steps: the high word first, then
;          the low word together with the remainder of the first step.
; inputs:  stack: low word, high word, number of digits (1 to 6)
; outputs: numbuf = the digits (zero padded) and a 0 at the end
; changes: none
ToDecimal:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov bx, [bp+8]             ; low word
    mov si, [bp+6]             ; high word
    mov cx, [bp+4]             ; number of digits
    mov di, cx
td_div:
    mov ax, si
    xor dx, dx
    div word [ten]             ; high word / 10
    mov si, ax
    mov ax, bx
    div word [ten]             ; (remainder:low word) / 10
    mov bx, ax
    add dl, '0'                ; DX = remainder = one digit
    push dx
    loop td_div
    mov bx, numbuf
    mov cx, di
td_pop:
    pop dx
    mov [bx], dl
    inc bx
    loop td_pop
    mov byte [bx], 0
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6

; name:    DrawNumber
; purpose: draw a number with a fixed count of digits (zero padded)
; inputs:  stack: x, y, value, number of digits (1 to 6), colour
; outputs: none
; changes: none
DrawNumber:
    push bp
    mov bp, sp
    push word [bp+8]           ; low word = the value
    push 0                     ; high word
    push word [bp+6]           ; digits
    call ToDecimal
    push word [bp+12]
    push word [bp+10]
    push numbuf
    push word [bp+4]
    call DrawText
    pop bp
    ret 10

; name:    DrawScore
; purpose: draw the 32 bit score as 6 digits
; inputs:  stack: x, y
; outputs: none
; changes: none
DrawScore:
    push bp
    mov bp, sp
    push word [score]          ; low word
    push word [score + 2]      ; high word
    push 6
    call ToDecimal
    push word [bp+6]
    push word [bp+4]
    push numbuf
    push C_WHITE
    call DrawText
    pop bp
    ret 4

; name:    UpdateClock
; purpose: count ticks and take one from the clock every TICKS_PER_SEC ticks
; inputs:  stack: number of ticks since the last frame
; outputs: clock and secticks change
; changes: none
UpdateClock:
    push bp
    mov bp, sp
    push ax
    mov ax, [secticks]
    add ax, [bp+4]
clk_loop:
    cmp ax, TICKS_PER_SEC
    jb clk_done
    sub ax, TICKS_PER_SEC
    cmp word [clock], 0
    je clk_loop
    dec word [clock]
    jmp clk_loop
clk_done:
    mov [secticks], ax
    pop ax
    pop bp
    ret 2

; name:    UpdateCamera
; purpose: camera rule of section 5.3 (follow Mario past screen x 160,
;          never go back, stop at the end of the level, left wall)
; inputs:  none (uses mariox, camerax)
; outputs: camerax, and mariox / marioxspeed at the left wall
; changes: none
UpdateCamera:
    push ax
    push bx
    mov ax, [mariox]
    mov bx, ax
    sub bx, [camerax]          ; screen x
    cmp bx, CAM_MIDDLE
    jle cam_wall
    sub ax, CAM_MIDDLE         ; new camera
    cmp ax, MAX_CAMERA
    jle cam_max
    mov ax, MAX_CAMERA
cam_max:
    cmp ax, [camerax]
    jle cam_wall               ; the camera never moves back
    mov [camerax], ax
cam_wall:
    mov ax, [mariox]
    cmp ax, [camerax]
    jge cam_end
    mov ax, [camerax]
    mov [mariox], ax           ; stop at the left edge of the screen
    mov word [marioxspeed], 0
cam_end:
    pop bx
    pop ax
    ret

; name:    UpdateMario
; purpose: module 9, Mario's movement and physics (Section 5.2).
;          Walk / run with acceleration and friction, jump on the ground
;          only, variable jump height, gravity, maximum fall speed.
;          Positions use whole pixels + fraction, speeds are 8.8.
; inputs:  none (uses keystate and the hero data)
; outputs: hero data
; changes: none
; module 10 parts: CollideX, CollideY and CheckPitFlag
UpdateMario:
    push ax
    push bx
    push dx
    mov ax, [marioy]
    mov [prevfeety], ax         ; for the stomp test

    ; ---- horizontal speed ----
    mov ax, MAX_WALK            ; ax = speed limit
    cmp byte [keystate + KEY_LSHIFT], 0
    je um_limit
    mov ax, MAX_RUN
um_limit:
    mov bx, [marioxspeed]
    cmp byte [keystate + KEY_RIGHT], 0
    je um_noright
    cmp byte [keystate + KEY_LEFT], 0
    jne um_friction             ; both keys held: same as no key
    mov byte [facing], 0
    add bx, WALK_ACCEL
    cmp bx, ax
    jg _sk6
    jmp um_hdone
_sk6:
    mov bx, ax                  ; not faster than the limit
    jmp um_hdone
um_noright:
    cmp byte [keystate + KEY_LEFT], 0
    je um_friction
    mov byte [facing], 1
    sub bx, WALK_ACCEL
    mov dx, ax
    neg dx                      ; dx = -limit
    cmp bx, dx
    jge um_hdone
    mov bx, dx
    jmp um_hdone
um_friction:
    cmp bx, 0
    jle um_fneg
    sub bx, FRICTION            ; moving right: slow down
    jge um_hdone
    xor bx, bx
    jmp um_hdone
um_fneg:
    je um_hdone                 ; already 0
    add bx, FRICTION            ; moving left: slow down
    jle um_hdone
    xor bx, bx
um_hdone:
    mov [marioxspeed], bx

    ; ---- move in x: fraction byte first, the carry goes to the whole part
    mov al, [marioxspeed]
    add [marioxfrac], al
    mov al, [marioxspeed + 1]   ; whole pixels of the speed (signed)
    cbw
    adc ax, 0
    add [mariox], ax

    cmp word [mariox], 0        ; the level has two ends
    jge um_xmax
    mov word [mariox], 0
    mov word [marioxspeed], 0
um_xmax:
    cmp word [mariox], MARIO_MAX_X
    jle um_collx
    mov word [mariox], MARIO_MAX_X
    mov word [marioxspeed], 0
um_collx:
    call CollideX               ; walls (one axis at a time, x first)

    ; ---- jump: Space must be pressed again, and Mario must be on the ground
um_jump:
    cmp byte [keystate + KEY_SPACE], 0
    je um_nojump
    cmp byte [spaceprev], 0
    jne um_nojump               ; Space was already down
    cmp byte [onground], 0
    je um_nojump                ; no jump in the air
    mov word [marioyspeed], JUMP_START
    mov byte [onground], 0
um_nojump:
    mov al, [keystate + KEY_SPACE]
    mov [spaceprev], al

    ; ---- variable jump height: Space released while rising fast
    cmp word [marioyspeed], 0
    jge um_gravity              ; not rising
    cmp byte [keystate + KEY_SPACE], 0
    jne um_gravity              ; Space still held
    cmp word [marioyspeed], JUMP_CUTOFF
    jge um_gravity              ; already slower than the cut-off
    mov word [marioyspeed], JUMP_CUTOFF

    ; ---- gravity
um_gravity:
    mov bx, [marioyspeed]
    add bx, GRAVITY
    cmp bx, MAX_FALL
    jle um_ystore
    mov bx, MAX_FALL
um_ystore:
    mov [marioyspeed], bx

    ; ---- move in y
    mov al, [marioyspeed]
    add [marioyfrac], al
    mov al, [marioyspeed + 1]
    cbw
    adc ax, 0
    add [marioy], ax

    ; ---- floors, ceilings, pit, flag pole
    call CollideY
    call CheckPitFlag
    pop dx
    pop bx
    pop ax
    ret

; name:    MarioHeight
; purpose: height of Mario's hitbox in pixels (16 Small, 32 Super)
; inputs:  none
; outputs: AX = 16 or 32
; changes: AX
MarioHeight:
    mov ax, 16
    cmp byte [form], 0
    je mh_end
    mov ax, 32
mh_end:
    ret

; name:    TestPoint
; purpose: look at the tile at a pixel of the level (uses GetTile)
; inputs:  stack: pixel x, pixel y, mode (MODE_SOLID or MODE_FLAG)
; outputs: AX = 1 if the tile is solid (mode 0) or is the flag pole (mode 1)
;          solid tiles: ground, brick, ? blocks, empty block, pipes, stairs
;          and the flag base block
; changes: AX
TestPoint:
    push bp
    mov bp, sp
    push word [bp+8]            ; pixel x
    push word [bp+6]            ; pixel y
    call GetTile                ; AX = tile code
    cmp word [bp+4], 0
    jne tp_flag
    cmp ax, T_GROUND
    jb tp_no                    ; sky
    cmp ax, T_STAIR
    jbe tp_yes                  ; codes 1 to 10
    cmp ax, T_FLAGBASE
    je tp_yes
    jmp tp_no
tp_flag:
    cmp ax, T_POLE
    je tp_yes
    cmp ax, T_POLETOP
    je tp_yes
tp_no:
    xor ax, ax
    jmp tp_end
tp_yes:
    mov ax, 1
tp_end:
    pop bp
    ret 6

; name:    ScanColumn
; purpose: test Mario's body along one pixel column. The points are the
;          bottom row, then every 16 rows up, and the top row, so no tile
;          row of his body is skipped.
; inputs:  stack: pixel x, mode (MODE_SOLID or MODE_FLAG)
; outputs: AX = 1 if any point matches, 0 if none
; changes: AX
ScanColumn:
    push bp
    mov bp, sp
    push bx
    push dx
    call MarioHeight
    mov dx, [marioy]
    sub dx, ax                  ; dx = top row of Mario
    mov bx, [marioy]
    dec bx                      ; bx = bottom row of Mario
scol_loop:
    cmp bx, dx
    jl scol_top
    push word [bp+6]
    push bx
    push word [bp+4]
    call TestPoint
    cmp ax, 0
    jne scol_end
    sub bx, 16
    jmp scol_loop
scol_top:
    push word [bp+6]
    push dx
    push word [bp+4]
    call TestPoint
scol_end:
    pop dx
    pop bx
    pop bp
    ret 4

; name:    CollideX
; purpose: after Mario moved sideways: if the side he moves towards is inside
;          a solid tile, put him against the wall and set his x speed to 0.
;          The hitbox is 12 pixels wide (x + 2 to x + 13).
; inputs:  none
; outputs: mariox, marioxfrac, marioxspeed
; changes: none
CollideX:
    push ax
    push bx
    cmp word [marioxspeed], 0
    jne _sk7
    jmp cdx_end
_sk7:
    jl cdx_left
    mov bx, [mariox]
    add bx, 13                  ; right edge of the hitbox
    push bx
    push MODE_SOLID
    call ScanColumn
    cmp ax, 0
    je cdx_end
    shr bx, 4
    shl bx, 4                   ; left side of the wall tile
    sub bx, 14                  ; right edge of Mario touches the wall
    mov [mariox], bx
    jmp cdx_stop
cdx_left:
    mov bx, [mariox]
    add bx, 2                   ; left edge of the hitbox
    push bx
    push MODE_SOLID
    call ScanColumn
    cmp ax, 0
    je cdx_end
    shr bx, 4
    inc bx
    shl bx, 4                   ; right side of the wall tile
    sub bx, 2
    mov [mariox], bx
cdx_stop:
    mov byte [marioxfrac], 0
    mov word [marioxspeed], 0
cdx_end:
    pop bx
    pop ax
    ret

; name:    CollideY
; purpose: after Mario moved up or down.
;          Falling or standing: put him on top of the tile, onground = 1,
;          speed 0, stomp chain 0.
;          Rising: if his head is inside a solid tile, put him under it,
;          speed 0 and call HitBlock for the tile above the middle of
;          his head.
; inputs:  none
; outputs: marioy, marioyfrac, marioyspeed, onground, stompchain
; changes: none
CollideY:
    push ax
    push bx
    push cx
    push dx
    cmp word [marioyspeed], 0
    jge cdy_down
    jmp cdy_up
cdy_down:
    mov bx, [marioy]
    dec bx                      ; bottom pixel row of Mario
    mov cx, [mariox]
    add cx, 2                   ; left foot
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne cdy_snap
    mov cx, [mariox]
    add cx, 13                  ; right foot
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je cdy_probe
cdy_snap:
    shr bx, 4
    shl bx, 4                   ; top of the tile he sank into
    mov [marioy], bx
    mov byte [marioyfrac], 0
cdy_probe:
    mov bx, [marioy]            ; is there ground right under the feet?
    mov cx, [mariox]
    add cx, 2
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne cdy_ground
    mov cx, [mariox]
    add cx, 13
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne cdy_ground
    mov byte [onground], 0
    jmp cdy_end
cdy_ground:
    mov byte [onground], 1
    mov word [marioyspeed], 0
    mov byte [marioyfrac], 0
    mov word [stompchain], 0    ; landing resets the stomp chain
    jmp cdy_end
cdy_up:
    mov byte [onground], 0
    call MarioHeight
    mov dx, ax                  ; dx = height
    mov bx, [marioy]
    sub bx, dx                  ; top pixel row of Mario
    mov cx, [mariox]
    add cx, 2
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne cdy_bump
    mov cx, [mariox]
    add cx, 13
    push cx
    push bx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je cdy_end
cdy_bump:
    shr bx, 4                   ; bx = map row of the tile he hit
    mov ax, bx
    inc ax
    shl ax, 4                   ; bottom edge of that tile
    add ax, dx                  ; feet = bottom edge + height
    mov [marioy], ax
    mov byte [marioyfrac], 0
    mov word [marioyspeed], 0   ; he starts to fall
    mov cx, [mariox]
    add cx, 8
    shr cx, 4                   ; column under the middle of his head
    push cx
    push bx
    call HitBlock
cdy_end:
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; name:    CheckPitFlag
; purpose: pit: the top of Mario is below the bottom of the map (y >= 192),
;          sets dead = 1. Flag pole: his hitbox overlaps the pole, sets
;          flagtouch = 1 and flagrow = map row of his feet (first time only).
; inputs:  none
; outputs: dead, flagtouch, flagrow
; changes: none
CheckPitFlag:
    push ax
    push bx
    call MarioHeight
    mov bx, [marioy]
    sub bx, ax                  ; top of Mario
    cmp bx, MAP_PX_H
    jl cpf_flag
    mov byte [dead], 1
    mov byte [deathpit], 1
cpf_flag:
    mov bx, [mariox]
    add bx, 2
    push bx
    push MODE_FLAG
    call ScanColumn
    cmp ax, 0
    jne cpf_touch
    mov bx, [mariox]
    add bx, 13
    push bx
    push MODE_FLAG
    call ScanColumn
    cmp ax, 0
    je cpf_end
cpf_touch:
    cmp byte [flagtouch], 0
    jne cpf_end                 ; already touched
    mov byte [flagtouch], 1
    mov ax, [marioy]
    dec ax
    shr ax, 4                   ; map row of Mario's feet
    mov [flagrow], ax
cpf_end:
    pop bx
    pop ax
    ret

; name:    HitBlock
; purpose: Section 5.9. Mario's head hit a tile from below. The working map
;          changes, the original map stays as it is.
;          Brick: Small nothing, Super breaks it (+50).
;          ? coin block: becomes an empty block, coin +200, coins +1.
;          ? mushroom block: becomes an empty block, a mushroom appears.
;          Empty block: nothing.
; inputs:  stack: map column, map row
; outputs: working map, score, coins
; changes: none
HitBlock:
    push bp
    mov bp, sp
    push ax
    push bx
    cmp word [bp+6], MAP_W
    jb _sk8
    jmp hb_end
_sk8:
    cmp word [bp+4], MAP_H
    jb _sk9
    jmp hb_end
_sk9:
    push word [bp+6]
    push word [bp+4]
    call TileIndex
    mov bx, ax
    mov al, [workmap + bx]
    cmp al, T_BRICK
    jne hb_qcoin
    cmp byte [form], 0
    je hb_end                   ; Small Mario: nothing
    mov byte [workmap + bx], T_SKY
    push 50
    call AddScore
    jmp hb_end
hb_qcoin:
    cmp al, T_QCOIN
    jne hb_qmush
    mov byte [workmap + bx], T_EMPTY
    call AddCoin
    jmp hb_end
hb_qmush:
    cmp al, T_QMUSH
    jne hb_end
    mov byte [workmap + bx], T_EMPTY
    push word [bp+6]
    push word [bp+4]
    call SpawnMushroom
hb_end:
    pop bx
    pop ax
    pop bp
    ret 4

; name:    RectOverlap
; purpose: do two rectangles overlap? (used for Mario against enemies,
;          mushrooms and coins)
; inputs:  stack: x1, y1, width1, height1, x2, y2, width2, height2
; outputs: AX = 1 if they overlap, 0 if not
; changes: AX
RectOverlap:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+18]             ; x1
    mov ax, [bp+10]
    add ax, [bp+6]              ; x2 + width2
    cmp bx, ax
    jge ro_no
    mov bx, [bp+10]             ; x2
    mov ax, [bp+18]
    add ax, [bp+14]             ; x1 + width1
    cmp bx, ax
    jge ro_no
    mov bx, [bp+16]             ; y1
    mov ax, [bp+8]
    add ax, [bp+4]              ; y2 + height2
    cmp bx, ax
    jge ro_no
    mov bx, [bp+8]              ; y2
    mov ax, [bp+16]
    add ax, [bp+12]             ; y1 + height1
    cmp bx, ax
    jge ro_no
    mov ax, 1
    jmp ro_end
ro_no:
    xor ax, ax
ro_end:
    pop bx
    pop bp
    ret 16

; name:    StompOrHurt
; purpose: Section 5.6: it is a stomp if Mario is moving down and in the
;          last frame his feet were above the upper half of the enemy.
;          Otherwise Mario is hurt.
; inputs:  stack: enemy top y, enemy height
; outputs: AX = 1 stomp, 0 hurt
; changes: AX
StompOrHurt:
    push bp
    mov bp, sp
    push bx
    cmp word [marioyspeed], 0
    jle sh_hurt                 ; not moving down
    mov bx, [bp+4]
    shr bx, 1
    add bx, [bp+6]              ; middle of the enemy
    cmp [prevfeety], bx
    jg sh_hurt                  ; feet were already lower than the middle
    mov ax, 1
    jmp sh_end
sh_hurt:
    xor ax, ax
sh_end:
    pop bx
    pop bp
    ret 4

; name:    AddScore
; purpose: add points to the 32 bit score (ADD then ADC), never above 999999
; inputs:  stack: points (a word)
; outputs: score
; changes: none
AddScore:
    push bp
    mov bp, sp
    push ax
    mov ax, [bp+4]
    add [score], ax
    adc word [score + 2], 0
    cmp word [score + 2], 0Fh   ; 999999 = 000F423Fh
    jb as_end
    ja as_clamp
    cmp word [score], 423Fh
    jbe as_end
as_clamp:
    mov word [score + 2], 0Fh
    mov word [score], 423Fh
as_end:
    pop ax
    pop bp
    ret 2

; name:    AddLife
; purpose: one more life, never more than MAX_LIVES
; inputs:  none
; outputs: lives
; changes: none
AddLife:
    cmp word [lives], MAX_LIVES
    jae addlife_end
    inc word [lives]
addlife_end:
    ret

; name:    StompScore
; purpose: points for one stomp from the stomp chain table. The chain
;          counter is the index. The 11th stomp gives a life.
; inputs:  none
; outputs: score or lives, stompchain goes up
; changes: none
;Show the points as a pop-up above the enemy for about 1 sec. This is a small varaible set and a draw call
StompScore:
    push ax
    push bx
    mov bx, [stompchain]
    cmp bx, 10
    jae ss_life
    shl bx, 1                   ; table of words
    push word [stomppoints + bx]
    call AddScore
    jmp ss_inc
ss_life:
    call AddLife
ss_inc:
    cmp word [stompchain], 20
    jae ss_end
    inc word [stompchain]
ss_end:
    pop bx
    pop ax
    ret

; name:    HurtMario
; purpose: Section 5.7. Nothing while invulnerable. Super becomes Small and
;          blinks for 2 seconds. Small dies (dead = 1).
; inputs:  none
; outputs: form, health, invulntimer, dead
; changes: none
HurtMario:
    cmp word [invulntimer], 0
    jne hm_end
    cmp byte [form], 0
    jne hm_super
    mov byte [dead], 1
    ret
hm_super:
    mov byte [form], 0
    mov word [health], 1
    mov word [invulntimer], INVULN_TIME
hm_end:
    ret

; name:    UpdateInvuln
; purpose: lower the invulnerability timer by 1 every frame
; inputs:  none
; outputs: invulntimer
; changes: none
UpdateInvuln:
    cmp word [invulntimer], 0
    je ui_end
    dec word [invulntimer]
ui_end:
    ret

; name:    BounceMario
; purpose: Mario bounces up after a stomp. His feet go on top of the enemy.
;          Space held gives a higher bounce through the jump cut-off rule.
; inputs:  stack: y of the top of the enemy
; outputs: marioy, marioyspeed, onground
; changes: none
BounceMario:
    push bp
    mov bp, sp
    push ax
    mov ax, [bp+4]
    mov [marioy], ax
    mov byte [marioyfrac], 0
    mov word [marioyspeed], STOMP_BOUNCE
    mov byte [onground], 0
    pop ax
    pop bp
    ret 2

; name:    ResetEnemies
; purpose: copy the start table over the enemy table with one block move
; inputs:  none
; outputs: enemies
; changes: none
ResetEnemies:
    push ax
    push cx
    push si
    push di
    push es
    mov ax, ds
    mov es, ax
    mov si, enemyinit
    mov di, enemies
    mov cx, ENEMY_SIZE * ENEMY_SLOTS / 2
    cld
    rep movsw
    pop es
    pop di
    pop si
    pop cx
    pop ax
    ret

; name:    EnemyMove
; purpose: move an enemy sideways by its speed in its direction
;          (fraction first, the carry goes to the whole part)
; inputs:  stack: offset of the enemy record
; outputs: E_X, E_XFRAC
; changes: none
EnemyMove:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    mov ax, [enemies + bx + E_SPEED]
    cmp byte [enemies + bx + E_DIR], 0
    je em_go
    neg ax                      ; moving left
em_go:
    add [enemies + bx + E_XFRAC], al
    mov al, ah
    cbw
    adc ax, 0
    add [enemies + bx + E_X], ax
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemyFall
; purpose: gravity for an enemy. It stands on solid tiles (tile under the
;          middle of the enemy) and falls where there are none.
; inputs:  stack: offset of the enemy record
; outputs: E_Y, E_YFRAC, E_YSPEED
; changes: none
EnemyFall:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    mov bx, [bp+4]
    mov ax, [enemies + bx + E_YSPEED]
    add ax, GRAVITY
    cmp ax, MAX_FALL
    jle efl_store
    mov ax, MAX_FALL
efl_store:
    mov [enemies + bx + E_YSPEED], ax
    add [enemies + bx + E_YFRAC], al
    mov al, ah
    cbw
    adc ax, 0
    add [enemies + bx + E_Y], ax
    mov cx, [enemies + bx + E_X]
    add cx, 8                   ; middle of the enemy
    mov dx, [enemies + bx + E_Y]
    add dx, 15                  ; bottom pixel row
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je efl_probe
    shr dx, 4
    shl dx, 4
    sub dx, 16                  ; stand on top of that tile
    mov [enemies + bx + E_Y], dx
    mov byte [enemies + bx + E_YFRAC], 0
    mov word [enemies + bx + E_YSPEED], 0
efl_probe:
    mov dx, [enemies + bx + E_Y]
    add dx, 16                  ; the row under the feet
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je efl_end
    mov word [enemies + bx + E_YSPEED], 0
    mov byte [enemies + bx + E_YFRAC], 0
efl_end:
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemiesOverlap
; purpose: do two enemy records overlap (both are 16 x 16)?
; inputs:  stack: offset of enemy A, offset of enemy B
; outputs: AX = 1 or 0
; changes: AX
EnemiesOverlap:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+6]
    push word [enemies + bx + E_X]
    push word [enemies + bx + E_Y]
    push 16
    push 16
    mov bx, [bp+4]
    push word [enemies + bx + E_X]
    push word [enemies + bx + E_Y]
    push 16
    push 16
    call RectOverlap
    pop bx
    pop bp
    ret 4

; name:    EnemyHitsOther
; purpose: does this enemy overlap another walking enemy or a standing shell?
; inputs:  stack: offset of the enemy record
; outputs: AX = 1 or 0
; changes: AX
EnemyHitsOther:
    push bp
    mov bp, sp
    push bx
    push di
    mov bx, [bp+4]
    xor di, di
eho_loop:
    cmp di, bx
    je eho_next                 ; not itself
    cmp byte [enemies + di + E_TYPE], 0
    je eho_next
    cmp byte [enemies + di + E_TYPE], ET_MUSHROOM
    je eho_next
    mov al, [enemies + di + E_STATE]
    cmp al, ES_WALK
    je eho_check
    cmp al, ES_SHELL
    jne eho_next
eho_check:
    push bx
    push di
    call EnemiesOverlap
    cmp ax, 0
    jne eho_end
eho_next:
    add di, ENEMY_SIZE
    cmp di, ENEMY_SIZE * ENEMY_SLOTS
    jb eho_loop
    xor ax, ax
eho_end:
    pop di
    pop bx
    pop bp
    ret 2

; name:    EnemyBlocked
; purpose: has the enemy just walked into a wall or another enemy? A Koopa
;          also stops at the edge of a platform (no ground in front).
; inputs:  stack: offset of the enemy record
; outputs: AX = 1 if it must turn round
; changes: AX
EnemyBlocked:
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    mov bx, [bp+4]
    mov cx, [enemies + bx + E_X]
    cmp byte [enemies + bx + E_DIR], 0
    jne eb_front
    add cx, 15                  ; moving right: look at the right edge
eb_front:
    mov dx, [enemies + bx + E_Y]
    add dx, 8                   ; half way up the enemy
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne eb_end                  ; wall
    cmp byte [enemies + bx + E_TYPE], ET_KOOPA
    jne eb_others
    cmp word [enemies + bx + E_YSPEED], 0
    jne eb_others               ; falling: no edge test
    mov dx, [enemies + bx + E_Y]
    add dx, 16                  ; the row under the front foot
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    jne eb_others               ; there is ground
    mov ax, 1                   ; platform edge
    jmp eb_end
eb_others:
    push bx
    call EnemyHitsOther
eb_end:
    pop dx
    pop cx
    pop bx
    pop bp
    ret 2

; name:    EnemyWait
; purpose: an enemy stands still until it is within one tile of the screen
; inputs:  stack: offset of the enemy record
; outputs: E_STATE
; changes: none
EnemyWait:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    mov ax, [camerax]
    add ax, 336                 ; screen width + one tile
    cmp [enemies + bx + E_X], ax
    jge ewt_end
    mov byte [enemies + bx + E_STATE], ES_WALK
ewt_end:
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemyWalk
; purpose: a walking Goomba or Koopa: move, turn round if blocked, fall
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
EnemyWalk:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    mov ax, [enemies + bx + E_X]
    mov [eoldx], ax
    mov al, [enemies + bx + E_XFRAC]
    mov [eoldfrac], al
    push bx
    call EnemyMove
    push bx
    call EnemyBlocked
    cmp ax, 0
    je ewk_ok
    mov ax, [eoldx]             ; go back and turn round
    mov [enemies + bx + E_X], ax
    mov al, [eoldfrac]
    mov [enemies + bx + E_XFRAC], al
    xor byte [enemies + bx + E_DIR], 1
ewk_ok:
    push bx
    call EnemyFall
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemyFlat
; purpose: a stomped Goomba stays flat for about 1 second, then it is removed
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
EnemyFlat:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+4]
    dec word [enemies + bx + E_TIMER]
    jnz efa_end
    mov byte [enemies + bx + E_TYPE], 0
efa_end:
    pop bx
    pop bp
    ret 2

; name:    EnemyShell
; purpose: a standing shell: count the kick grace time, fall if there is no ground
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
EnemyShell:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+4]
    cmp word [enemies + bx + E_TIMER], 0
    je esh_fall
    dec word [enemies + bx + E_TIMER]
esh_fall:
    push bx
    call EnemyFall
    pop bx
    pop bp
    ret 2

; name:    EnemyKills
; purpose: a sliding shell removes every walking enemy it touches (+500 each)
; inputs:  stack: offset of the sliding shell
; outputs: enemy table, score
; changes: none
EnemyKills:
    push bp
    mov bp, sp
    push ax
    push bx
    push di
    mov bx, [bp+4]
    xor di, di
ek_loop:
    cmp di, bx
    je ek_next                  ; not itself
    cmp byte [enemies + di + E_TYPE], 0
    je ek_next
    cmp byte [enemies + di + E_TYPE], ET_MUSHROOM
    je ek_next
    cmp byte [enemies + di + E_STATE], ES_WALK
    jne ek_next
    push bx
    push di
    call EnemiesOverlap
    cmp ax, 0
    je ek_next
    mov byte [enemies + di + E_TYPE], 0
    push 500
    call AddScore
ek_next:
    add di, ENEMY_SIZE
    cmp di, ENEMY_SIZE * ENEMY_SLOTS
    jb ek_loop
    pop di
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemySlide
; purpose: a sliding shell: fast, bounces off walls, kills enemies it touches
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
EnemySlide:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    mov bx, [bp+4]
    cmp word [enemies + bx + E_TIMER], 0
    je esl_move
    dec word [enemies + bx + E_TIMER]
esl_move:
    mov ax, [enemies + bx + E_X]
    mov [eoldx], ax
    mov al, [enemies + bx + E_XFRAC]
    mov [eoldfrac], al
    push bx
    call EnemyMove
    mov cx, [enemies + bx + E_X]
    cmp byte [enemies + bx + E_DIR], 0
    jne esl_front
    add cx, 15
esl_front:
    mov dx, [enemies + bx + E_Y]
    add dx, 8
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je esl_kill
    mov ax, [eoldx]             ; wall: go back and bounce
    mov [enemies + bx + E_X], ax
    mov al, [eoldfrac]
    mov [enemies + bx + E_XFRAC], al
    xor byte [enemies + bx + E_DIR], 1
esl_kill:
    push bx
    call EnemyKills
    push bx
    call EnemyFall
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 2

; name:    UpdateOneEnemy
; purpose: remove the enemy if it is far left of the camera or below the map,
;          otherwise run the code of its state
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
UpdateOneEnemy:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    mov ax, [camerax]
    sub ax, 32
    cmp [enemies + bx + E_X], ax
    jl uo_remove                ; more than 32 pixels left of the screen
    cmp word [enemies + bx + E_Y], MAP_PX_H
    jl uo_alive
uo_remove:
    mov byte [enemies + bx + E_TYPE], 0
    jmp uo_end
uo_alive:
    cmp byte [enemies + bx + E_TYPE], ET_MUSHROOM
    jne uo_notm
    push bx
    call EnemyMushroom
    jmp uo_end
uo_notm:
    mov al, [enemies + bx + E_STATE]
    cmp al, ES_WAIT
    jne uo_n1
    push bx
    call EnemyWait
    jmp uo_end
uo_n1:
    cmp al, ES_WALK
    jne uo_n2
    push bx
    call EnemyWalk
    jmp uo_end
uo_n2:
    cmp al, ES_FLAT
    jne uo_n3
    push bx
    call EnemyFlat
    jmp uo_end
uo_n3:
    cmp al, ES_SHELL
    jne uo_n4
    push bx
    call EnemyShell
    jmp uo_end
uo_n4:
    push bx
    call EnemySlide
uo_end:
    pop bx
    pop ax
    pop bp
    ret 2

; name:    UpdateEnemies
; purpose: walk through the enemy table and update every used record
; inputs:  none
; outputs: enemy table
; changes: none
UpdateEnemies:
    push si
    xor si, si
ue_loop:
    cmp byte [enemies + si + E_TYPE], 0
    je ue_next
    push si
    call UpdateOneEnemy
ue_next:
    add si, ENEMY_SIZE
    cmp si, ENEMY_SIZE * ENEMY_SLOTS
    jb ue_loop
    pop si
    ret

; name:    MarioOverlaps
; purpose: does Mario's hitbox (12 wide, 16 or 32 high) overlap an enemy?
; inputs:  stack: offset of the enemy record
; outputs: AX = 1 or 0
; changes: AX
MarioOverlaps:
    push bp
    mov bp, sp
    push bx
    push cx
    mov bx, [bp+4]
    call MarioHeight            ; AX = height
    mov cx, [mariox]
    add cx, 2
    push cx                     ; x1
    mov cx, [marioy]
    sub cx, ax
    push cx                     ; y1 = top of Mario
    push 12                     ; width1
    push ax                     ; height1
    push word [enemies + bx + E_X]
    push word [enemies + bx + E_Y]
    push 16
    push 16
    call RectOverlap
    pop cx
    pop bx
    pop bp
    ret 2

; name:    StompEnemy
; purpose: Mario stomped a walking enemy. A Goomba becomes flat, a Koopa
;          becomes a standing shell. Stomp chain points, Mario bounces.
; inputs:  stack: offset of the enemy record
; outputs: enemy record, score, Mario
; changes: none
StompEnemy:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+4]
    cmp byte [enemies + bx + E_TYPE], ET_GOOMBA
    jne se_koopa
    mov byte [enemies + bx + E_STATE], ES_FLAT
    mov word [enemies + bx + E_TIMER], FLAT_TIME
    jmp se_common
se_koopa:
    mov byte [enemies + bx + E_STATE], ES_SHELL
    mov word [enemies + bx + E_SPEED], 0
    mov word [enemies + bx + E_TIMER], KICK_GRACE
se_common:
    call StompScore
    push word [enemies + bx + E_Y]
    call BounceMario
    pop bx
    pop bp
    ret 2

; name:    KickShell
; purpose: Mario kicks a standing shell: +400, it slides away from Mario
;          and ignores him for 8 frames. A kick by stomping also bounces him.
; inputs:  stack: offset of the enemy record
; outputs: enemy record, score
; changes: none
KickShell:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    push 400
    call AddScore
    mov byte [enemies + bx + E_STATE], ES_SLIDE
    mov word [enemies + bx + E_SPEED], SHELL_SPEED
    mov word [enemies + bx + E_TIMER], KICK_GRACE
    mov byte [enemies + bx + E_DIR], 1      ; away from Mario: left
    mov ax, [mariox]
    cmp ax, [enemies + bx + E_X]
    jge ks_bounce
    mov byte [enemies + bx + E_DIR], 0      ; Mario is on the left: right
ks_bounce:
    cmp word [marioyspeed], 0
    jle ks_end                  ; only if Mario was coming down
    push word [enemies + bx + E_Y]
    call BounceMario
ks_end:
    pop bx
    pop ax
    pop bp
    ret 2

; name:    ResolveContact
; purpose: Mario touches an enemy (Section 5.6)
;          walking enemy: stomp or hurt.  standing shell: kick.
;          sliding shell: stomp stops it, otherwise Mario is hurt.
;          A shell in its kick grace time ignores Mario.
; inputs:  stack: offset of the enemy record
; outputs: enemy record, score, Mario
; changes: none
ResolveContact:
    push bp
    mov bp, sp
    push ax
    push bx
    mov bx, [bp+4]
    cmp byte [enemies + bx + E_STATE], ES_WALK
    jne rc_shell
    push word [enemies + bx + E_Y]
    push 16
    call StompOrHurt
    cmp ax, 0
    je rc_hurt
    push bx
    call StompEnemy
    jmp rc_end
rc_hurt:
    call HurtMario
    jmp rc_end
rc_shell:
    cmp word [enemies + bx + E_TIMER], 0
    jne rc_end                  ; grace time
    cmp byte [enemies + bx + E_STATE], ES_SLIDE
    je rc_slide
    push bx
    call KickShell
    jmp rc_end
rc_slide:
    push word [enemies + bx + E_Y]
    push 16
    call StompOrHurt
    cmp ax, 0
    je rc_hurt
    mov byte [enemies + bx + E_STATE], ES_SHELL
    mov word [enemies + bx + E_SPEED], 0
    mov word [enemies + bx + E_TIMER], KICK_GRACE
    call StompScore
    push word [enemies + bx + E_Y]
    call BounceMario
rc_end:
    pop bx
    pop ax
    pop bp
    ret 2

; name:    EnemiesVsMario
; purpose: frame step 5: test Mario against every active enemy
; inputs:  none
; outputs: enemy table, Mario, score
; changes: none
EnemiesVsMario:
    push ax
    push si
    cmp byte [dead], 0
    je _sk10
    jmp evm_end
_sk10:
    xor si, si
evm_loop:
    cmp byte [enemies + si + E_TYPE], 0
    jne _sk11
    jmp evm_next
_sk11:
    cmp byte [enemies + si + E_TYPE], ET_MUSHROOM
    jne evm_enemy
    push si                     ; a mushroom: Mario collects it
    call MarioOverlaps
    cmp ax, 0
    je evm_next
    push si
    call CollectMushroom
    jmp evm_next
evm_enemy:
    mov al, [enemies + si + E_STATE]
    cmp al, ES_WALK
    je evm_check
    cmp al, ES_SHELL
    je evm_check
    cmp al, ES_SLIDE
    jne evm_next
evm_check:
    push si
    call MarioOverlaps
    cmp ax, 0
    je evm_next
    push si
    call ResolveContact
evm_next:
    add si, ENEMY_SIZE
    cmp si, ENEMY_SIZE * ENEMY_SLOTS
    jae evm_end
    jmp evm_loop
evm_end:
    pop si
    pop ax
    ret

; name:    DrawEnemies
; purpose: draw every enemy that is on the screen (-16 < screen x < 320)
; inputs:  none
; outputs: none
; changes: none
DrawEnemies:
    push ax
    push bx
    push dx
    push si
    xor si, si
de_loop:
    cmp byte [enemies + si + E_TYPE], 0
    jne _sk12
    jmp de_next
_sk12:
    mov bx, [enemies + si + E_X]
    sub bx, [camerax]           ; screen x
    cmp bx, -16
    jg _sk13
    jmp de_next
_sk13:
    cmp bx, SCREEN_W
    jl _sk14
    jmp de_next
_sk14:
    xor dx, dx                  ; flags: 1 = mirror
    cmp byte [enemies + si + E_TYPE], ET_MUSHROOM
    jne de_notm
    mov ax, spr_mushroom
    jmp de_draw
de_notm:
    cmp byte [enemies + si + E_TYPE], ET_KOOPA
    je de_koopa
    mov ax, spr_goomba_flat
    cmp byte [enemies + si + E_STATE], ES_FLAT
    je de_draw
    mov ax, spr_goomba
    test word [tickcount], 8    ; walking: mirror every 8 ticks
    jz de_draw
    mov dx, 1
    jmp de_draw
de_koopa:
    mov ax, spr_koopa
    cmp byte [enemies + si + E_STATE], ES_WALK
    je de_kdir
    mov ax, spr_shell
de_kdir:
    cmp byte [enemies + si + E_DIR], 0
    jne de_draw
    mov dx, 1                   ; the pictures face left
de_draw:
    push bx
    push word [enemies + si + E_Y]
    push ax
    push dx
    call DrawSprite
de_next:
    add si, ENEMY_SIZE
    cmp si, ENEMY_SIZE * ENEMY_SLOTS
    jae de_end
    jmp de_loop
de_end:
    pop si
    pop dx
    pop bx
    pop ax
    ret

; name:    AddCoin
; purpose: one coin: +200 points, coins + 1. At 100 coins the counter goes
;          back to 0 and Mario gets a life (no points for that).
; inputs:  none
; outputs: score, coins, lives
; changes: none
AddCoin:
    push 200
    call AddScore
    inc word [coins]
    cmp word [coins], COIN_LIFE
    jb addcoin_end
    mov word [coins], 0
    call AddLife
addcoin_end:
    ret

; name:    TileIndex
; purpose: position of a tile in the map table: row * 60 + column
; inputs:  stack: map column, map row
; outputs: AX = index
; changes: AX
TileIndex:
    push bp
    mov bp, sp
    push bx
    mov ax, [bp+4]              ; row
    mov bx, ax
    shl ax, 6                   ; row * 64
    shl bx, 2                   ; row * 4
    sub ax, bx                  ; row * 60
    add ax, [bp+6]              ; + column
    pop bx
    pop bp
    ret 4

; name:    SpawnMushroom
; purpose: put a mushroom on top of the block that was hit. It uses a free
;          record of the enemy table (nothing happens if there is none).
; inputs:  stack: map column, map row of the block
; outputs: enemy table
; changes: none
SpawnMushroom:
    push bp
    mov bp, sp
    push ax
    push si
    xor si, si
sm_find:
    cmp byte [enemies + si + E_TYPE], 0
    je sm_slot
    add si, ENEMY_SIZE
    cmp si, ENEMY_SIZE * ENEMY_SLOTS
    jb sm_find
    jmp sm_end
sm_slot:
    mov byte [enemies + si + E_TYPE], ET_MUSHROOM
    mov byte [enemies + si + E_STATE], ES_WALK
    mov ax, [bp+6]
    shl ax, 4                   ; column * 16
    mov [enemies + si + E_X], ax
    mov ax, [bp+4]
    dec ax                      ; the row above the block
    shl ax, 4
    mov [enemies + si + E_Y], ax
    mov byte [enemies + si + E_XFRAC], 0
    mov byte [enemies + si + E_YFRAC], 0
    mov word [enemies + si + E_SPEED], MUSHROOM_SPEED
    mov byte [enemies + si + E_DIR], 0
    mov word [enemies + si + E_TIMER], 0
    mov word [enemies + si + E_YSPEED], 0
sm_end:
    pop si
    pop ax
    pop bp
    ret 4

; name:    EnemyMushroom
; purpose: the mushroom moves right at 1 pixel a frame, turns round at walls
;          and falls with gravity. It is removed in UpdateOneEnemy when it
;          falls into a pit or leaves the screen on the left.
; inputs:  stack: offset of the enemy record
; outputs: enemy record
; changes: none
EnemyMushroom:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    mov bx, [bp+4]
    mov ax, [enemies + bx + E_X]
    mov [eoldx], ax
    mov al, [enemies + bx + E_XFRAC]
    mov [eoldfrac], al
    push bx
    call EnemyMove
    mov cx, [enemies + bx + E_X]
    cmp byte [enemies + bx + E_DIR], 0
    jne emu_front
    add cx, 15
emu_front:
    mov dx, [enemies + bx + E_Y]
    add dx, 8
    push cx
    push dx
    push MODE_SOLID
    call TestPoint
    cmp ax, 0
    je emu_fall
    mov ax, [eoldx]             ; wall: go back and turn round
    mov [enemies + bx + E_X], ax
    mov al, [eoldfrac]
    mov [enemies + bx + E_XFRAC], al
    xor byte [enemies + bx + E_DIR], 1
emu_fall:
    push bx
    call EnemyFall
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 2

; name:    CollectMushroom
; purpose: Mario touches a mushroom: +1000 and the mushroom is removed.
;          Small becomes Super (HP 2). If he is already Super nothing else
;          changes. His feet stay where they are (marioy is the feet).
; inputs:  stack: offset of the enemy record
; outputs: score, form, health, enemy table
; changes: none
CollectMushroom:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+4]
    mov byte [enemies + bx + E_TYPE], 0
    push 1000
    call AddScore
    cmp byte [form], 0
    jne cm_end
    mov byte [form], 1
    mov word [health], 2
cm_end:
    pop bx
    pop bp
    ret 2

; name:    CollectCoins
; purpose: collect every coin tile that Mario's hitbox overlaps: +200,
;          coins + 1, the tile becomes sky in the working map
; inputs:  none
; outputs: workmap, score, coins
; changes: none
CollectCoins:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov di, [marioy]
    dec di                      ; bottom pixel row of Mario
    cmp di, MAP_PX_H
    jb _sk15
    jmp cc_end   ; below the map (or above it): nothing
_sk15:
    shr di, 4                   ; bottom tile row
    call MarioHeight
    mov dx, [marioy]
    sub dx, ax                  ; top pixel row
    cmp dx, 0
    jge cc_top
    xor dx, dx
cc_top:
    shr dx, 4                   ; top tile row
    mov bx, [mariox]
    add bx, 2
    shr bx, 4                   ; left tile column
    mov si, [mariox]
    add si, 13
    shr si, 4                   ; right tile column
cc_row:
    mov cx, bx
cc_col:
    push cx
    push dx
    call TileIndex
    push bx
    mov bx, ax
    cmp byte [workmap + bx], T_COIN
    jne cc_nocoin
    mov byte [workmap + bx], T_SKY
    pop bx
    call AddCoin
    jmp cc_next
cc_nocoin:
    pop bx
cc_next:
    inc cx
    cmp cx, si
    jle cc_col
    inc dx
    cmp dx, di
    jle cc_row
cc_end:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; name:    ToggleForm
; purpose: test only (key S): switch between Small and Super Mario.
;          The feet stay where they are because marioy is the feet position
; inputs:  none
; outputs: form and health change
; changes: none
ToggleForm:
    cmp byte [form], 0
    jne tf_small
    mov byte [form], 1
    mov word [health], 2
    ret
tf_small:
    mov byte [form], 0
    mov word [health], 1
    ret

; name:    ResetLevelState
; purpose: put Mario, the camera and the clock back to the level start
; inputs:  none
; outputs: variables are reset
; changes: none
ResetLevelState:
    mov word [mariox], MARIO_START_X
    mov byte [marioxfrac], 0
    mov word [marioy], MARIO_START_Y
    mov byte [marioyfrac], 0
    mov word [marioxspeed], 0
    mov word [marioyspeed], 0
    mov byte [facing], 0
    mov byte [onground], 0
    mov byte [form], 0          ; after a death Mario is always Small
    mov word [health], 1
    mov word [invulntimer], 0
    mov word [stompchain], 0
    mov byte [spaceprev], 0
    mov byte [dead], 0
    mov byte [deathpit], 0
    mov byte [mariohidden], 0
    mov byte [winphase], 0
    mov byte [flagtouch], 0
    mov word [flagrow], 0
    mov word [camerax], 0
    mov word [clock], START_TIME
    mov word [secticks], 0
    call ResetEnemies
    ret

; name:    DrawMario
; purpose: draw Mario at screen x = world x - camera x. The picture depends
;          on Small / Super, on the ground or in the air, and on running.
;          The top of the sprite is the feet position minus the height.
; inputs:  none
; outputs: none
; changes: none
DrawMario:
    push ax
    push bx
    push cx
    push dx
    push si
    cmp byte [mariohidden], 0
    je _sk16
    jmp mar_end
_sk16:
    mov bx, [mariox]
    sub bx, [camerax]           ; screen x
    cmp bx, -16
    jg _sk17
    jmp mar_end   ; draw only if -16 < screen x < 320
_sk17:
    cmp bx, SCREEN_W
    jl _sk18
    jmp mar_end
_sk18:

    xor ax, ax                  ; pose 0 = stand
    cmp byte [onground], 0
    jne mar_ground
    mov ax, 2                   ; pose 2 = jump
    jmp mar_posedone
mar_ground:
    cmp word [marioxspeed], 0
    je mar_posedone
    test word [tickcount], 4    ; running: change picture every 4 ticks
    jz mar_posedone
    mov ax, 1                   ; pose 1 = run
mar_posedone:
    mov cx, [marioy]
    sub cx, 16                  ; top of a Small Mario
    mov dl, [facing]            ; flags: bit 0 = mirror
    xor dh, dh
    cmp byte [form], 0
    je mar_lookup
    add ax, 3                   ; Super pictures come after the Small ones
    sub cx, 16                  ; Super Mario is 32 rows high
    or dx, 2                    ; flags: bit 1 = 32 rows
mar_lookup:
    shl ax, 1                   ; table of words
    mov si, ax
    mov si, [posetable + si]
    cmp word [invulntimer], 0
    je mar_draw
    or dx, 4                    ; flags: bit 2 = blink
mar_draw:
    push bx                     ; x
    push cx                     ; y
    push si                     ; picture
    push dx                     ; flags
    call DrawSprite
mar_end:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; name:    DrawHUD
; purpose: draw the top strip: score, coins, world, time, lives, health
; inputs:  none
; outputs: none
; changes: none
; 
DrawHUD:
    push ax
    push 0
    push 0
    push SCREEN_W
    push 16
    push C_BLACK
    call FillRect

    push 4
    push 0
    push lblscore
    push C_YELLOW
    call DrawText
    push 64
    push 0
    push lblcoins
    push C_YELLOW
    call DrawText
    push 116
    push 0
    push lblworld
    push C_YELLOW
    call DrawText
    push 168
    push 0
    push lbltime
    push C_YELLOW
    call DrawText
    push 212
    push 0
    push lbllives
    push C_YELLOW
    call DrawText
    push 264
    push 0
    push lblhealth
    push C_YELLOW
    call DrawText

    push 4
    push 8
    call DrawScore

    push 64
    push 8
    push 'x'
    push C_WHITE
    call DrawChar
    push 72
    push 8
    push word [coins]
    push 2
    push C_WHITE
    call DrawNumber

    push 116
    push 8
    push txtworld
    push C_WHITE
    call DrawText

    push 168
    push 8
    push word [clock]
    push 3
    push C_WHITE
    call DrawNumber

    push 212
    push 8
    push 'x'
    push C_WHITE
    call DrawChar
    mov ax, 1                  ; one digit, two if lives are 10 or more
    cmp word [lives], 10
    jb hud_lives
    mov ax, 2
hud_lives:
    push 220
    push 8
    push word [lives]
    push ax
    push C_WHITE
    call DrawNumber

    push 272
    push 9
    push art_heart_full
    call DrawRectList
    mov ax, art_heart_empty    ; second heart is full only with health 2
    cmp word [health], 2
    jne hud_heart2
    mov ax, art_heart_full
hud_heart2:
    push 284
    push 9
    push ax
    call DrawRectList
    pop ax
    ret

; name:    DrawKeyTest
; purpose: three squares at the bottom, white while Right, Shift, Space are held
; inputs:  none
; outputs: none
; changes: none
DrawKeyTest:
    push ax
    push bx
    push dx
    push si
    xor bx, bx
kt_loop:
    mov ax, bx
    shl ax, 4
    add ax, 200
    push ax                    ; x
    push 192                   ; y
    push 12                    ; width
    push 8                     ; height
    mov dl, [testkeys + bx]
    xor dh, dh
    mov si, dx
    mov ax, C_GRAY
    cmp byte [keystate + si], 0
    je kt_draw
    mov ax, C_WHITE
kt_draw:
    push ax                    ; colour
    call FillRect
    inc bx
    cmp bx, 3
    jb kt_loop
    pop si
    pop dx
    pop bx
    pop ax
    ret

; name:    DrawDebug
; purpose: test line at the bottom: Mario x, camera x, Mario screen x, keys
; inputs:  none
; outputs: none
; changes: none
DrawDebug:
    push ax
    push 0
    push 192
    push txtmx
    push C_WHITE
    call DrawText
    push 16
    push 192
    push word [mariox]
    push 4
    push C_WHITE
    call DrawNumber
    push 56
    push 192
    push txtcx
    push C_WHITE
    call DrawText
    push 72
    push 192
    push word [camerax]
    push 4
    push C_WHITE
    call DrawNumber
    push 112
    push 192
    push txtsx
    push C_WHITE
    call DrawText
    mov ax, [mariox]
    sub ax, [camerax]
    push 128
    push 192
    push ax
    push 4
    push C_WHITE
    call DrawNumber
    mov al, [dead]
    xor ah, ah
    push 268
    push 192
    push ax
    push 1
    push C_WHITE
    call DrawNumber
    mov al, [flagtouch]
    xor ah, ah
    push 280
    push 192
    push ax
    push 1
    push C_WHITE
    call DrawNumber
    push 292
    push 192
    push word [flagrow]
    push 2
    push C_WHITE
    call DrawNumber
    call DrawKeyTest
    pop ax
    ret

; name:    DrawSpriteTest
; purpose: draw every sprite from the spritetests table
; inputs:  none
; outputs: none
; changes: none
DrawSpriteTest:
    push ax
    push si
    mov si, spritetests
sprt_loop:
    mov ax, [si]
    cmp ax, 7FFFh
    je sprt_end
    push ax
    push word [si+2]
    push word [si+4]
    push word [si+6]
    call DrawSprite
    add si, 8
    jmp sprt_loop
sprt_end:
    pop si
    pop ax
    ret

; name:    DebugKeys
; purpose: debug keys (write them in the README):
;          T sprite test screen, S Small / Super, C coins = 99, K clock = 5 s
; inputs:  none
; outputs: none
; changes: none
; Added debug key F(scan code 21h)that Moves mario near the flag so to test high and low flag touches quickly.
DebugKeys:
    push ax
    mov al, [keystate + KEY_T]
    cmp al, [lastt]
    je dk_s
    mov [lastt], al
    cmp al, 0
    je dk_s
    xor byte [testmode], 1     ; T was just pressed
dk_s:
    mov al, [keystate + KEY_S]
    cmp al, [lasts]
    je dk_c
    mov [lasts], al
    cmp al, 0
    je dk_c
    call ToggleForm            ; S was just pressed
dk_c:
    cmp byte [keystate + KEY_C], 0
    je dk_k
    mov word [coins], 99
dk_k:
    cmp byte [keystate + KEY_K], 0
    je dk_end
    mov word [clock], 5
dk_end:
    pop ax
    ret

; name:    DrawScene
; purpose: clear the frame buffer and draw everything into it
; inputs:  none
; outputs: none
; changes: none
DrawScene:
    push C_SKY
    call ClearBuffer
    cmp byte [testmode], 0
    jne scn_test
    push word [camerax]
    call DrawMap
    call DrawEnemies
    call DrawMario
    call DrawHUD
    call DrawDebug
    ret
scn_test:
    call DrawSpriteTest
    call DrawColorBar
    ret

; ---------------- main ----------------
; ---------------- module 14: game states ----------------

; name:    KeyHit
; purpose: was the key pressed in this frame? (down now, not down before)
; inputs:  stack: scan code
; outputs: AX = 1 or 0
; changes: AX
KeyHit:
    push bp
    mov bp, sp
    push bx
    mov bx, [bp+4]
    xor ax, ax
    cmp byte [keycur + bx], 0   ; snapshot of this frame, NOT the live table
    je kh_end
    cmp byte [keyprev + bx], 0
    jne kh_end
    mov ax, 1
kh_end:
    pop bx
    pop bp
    ret 2

; name:    UpdateKeyPrev
; purpose: take the key snapshot for this frame (call it ONCE, at the START of
;          the frame). keyprev = the snapshot of the last frame, keycur = the keys
;          held right now. KeyHit compares the two, so a key that goes down
;          while the frame is being drawn is still seen as new in the next frame.
; inputs:  none
; outputs: keyprev, keycur
; changes: none
UpdateKeyPrev:
    push ax
    push cx
    push si
    push di
    push es
    mov ax, ds
    mov es, ax
    cld
    mov si, keycur              ; old snapshot becomes the previous one
    mov di, keyprev
    mov cx, 128
    rep movsb
    cli                         ; copy the live table without a key slipping in
    mov si, keystate            ; live keys become the new snapshot
    mov di, keycur
    mov cx, 128
    rep movsb
    sti
    pop es
    pop di
    pop si
    pop cx
    pop ax
    ret

; name:    ResetLevel
; purpose: start the level again: map, enemies, mushrooms, clock, camera and
;          Mario. Score, coins and lives are kept.
; inputs:  none
; outputs: all level variables
; changes: none
ResetLevel:
    call ResetMap
    call ResetLevelState
    ret

; name:    NewGame
; purpose: new game: score 0, coins 0, lives 3, and the level from the start
; inputs:  none
; outputs: score, coins, lives and the level
; changes: none
NewGame:
    mov word [score], 0
    mov word [score + 2], 0
    mov word [coins], 0
    mov word [lives], START_LIVES
    call ResetLevel
    ret

; name:    RunState
; purpose: jump table: call the code of the current game state
; inputs:  none (uses gamestate)
; outputs: none
; changes: none
RunState:
    push bx
    mov bl, [gamestate]
    xor bh, bh
    shl bx, 1                   ; table of words
    call word [statetable + bx]
    pop bx
    ret

; name:    DrawFrame
; purpose: draw a rectangle outline, 2 pixels thick
; inputs:  stack: x, y, width, height, colour
; outputs: none
; changes: none
DrawFrame:
    push bp
    mov bp, sp
    push ax
    push word [bp+12]
    push word [bp+10]
    push word [bp+8]
    push 2
    push word [bp+4]
    call FillRect               ; top
    push word [bp+12]
    mov ax, [bp+10]
    add ax, [bp+6]
    sub ax, 2
    push ax
    push word [bp+8]
    push 2
    push word [bp+4]
    call FillRect               ; bottom
    push word [bp+12]
    push word [bp+10]
    push 2
    push word [bp+6]
    push word [bp+4]
    call FillRect               ; left
    mov ax, [bp+12]
    add ax, [bp+8]
    sub ax, 2
    push ax
    push word [bp+10]
    push 2
    push word [bp+6]
    push word [bp+4]
    call FillRect               ; right
    pop ax
    pop bp
    ret 10

; name:    DrawTitle
; purpose: title screen: brick border, name, menu with highlight, ground
;          with Mario and a Goomba, team names
; inputs:  none (uses menusel)
; outputs: none
; changes: none
DrawTitle:
    push ax
    push bx
    push C_SKY
    call ClearBuffer
    xor bx, bx
dt_hor:
    mov ax, bx
    shl ax, 4
    push T_BRICK
    push ax
    push 0
    call DrawTile               ; top row
    mov ax, bx
    shl ax, 4
    push T_BRICK
    push ax
    push 176
    call DrawTile               ; bottom row
    inc bx
    cmp bx, 20
    jb dt_hor
    mov bx, 1
dt_ver:
    mov ax, bx
    shl ax, 4
    push T_BRICK
    push 0
    push ax
    call DrawTile               ; left column
    mov ax, bx
    shl ax, 4
    push T_BRICK
    push 304
    push ax
    call DrawTile               ; right column
    inc bx
    cmp bx, 11
    jb dt_ver
    mov bx, 1
dt_gnd:
    mov ax, bx
    shl ax, 4
    push T_GROUND
    push ax
    push 160
    call DrawTile               ; ground
    inc bx
    cmp bx, 19
    jb dt_gnd

    push 24                     ; Mario and a Goomba on the ground
    push 144
    push spr_small_stand
    push 0
    call DrawSprite
    push 272
    push 144
    push spr_goomba
    push 0
    call DrawSprite

    push 122                    ; name with a shadow, drawn bold
    push 20
    push s_title
    push C_BLACK
    call DrawText
    push 120
    push 18
    push s_title
    push C_RED
    call DrawText
    push 121
    push 18
    push s_title
    push C_RED
    call DrawText
    push 116
    push 32
    push s_engine
    push C_WHITE
    call DrawText

    push 100                    ; menu box
    push 44
    push 120
    push 40
    push C_WHITE
    call FillRect
    push 102
    push 46
    push 116
    push 36
    push C_BLACK
    call FillRect
    mov ax, C_YELLOW            ; the selected item is yellow
    mov bx, C_WHITE
    cmp byte [menusel], 0
    je dt_colours
    xchg ax, bx
dt_colours:
    push 124
    push 52
    push s_start
    push ax
    call DrawText
    push 124
    push 68
    push s_exit
    push bx
    call DrawText
    mov ax, 52                  ; the arrow
    cmp byte [menusel], 0
    je dt_arrow
    mov ax, 68
dt_arrow:
    push 108
    push ax
    push '>'
    push C_YELLOW
    call DrawChar

    push 16                     ; controls panel: key : purpose
    push 89
    push 288
    push 50
    push C_BLACK
    call FillRect
    push 124
    push 91
    push s_ctl
    push C_YELLOW
    call DrawText
    push 22
    push 101
    push s_c1
    push C_WHITE
    call DrawText
    push 22
    push 110
    push s_c2
    push C_WHITE
    call DrawText
    push 22
    push 119
    push s_c3
    push C_WHITE
    call DrawText
    push 22
    push 128
    push s_c4
    push C_WHITE
    call DrawText
    push 172
    push 101
    push s_c5
    push C_WHITE
    call DrawText
    push 172
    push 110
    push s_c6
    push C_WHITE
    call DrawText
    push 172
    push 119
    push s_c7
    push C_WHITE
    call DrawText
    push 172
    push 128
    push s_c8
    push C_WHITE
    call DrawText

    push 49                     ; team names, black shadow
    push 143
    push s_team1
    push C_BLACK
    call DrawText
    push 48
    push 142
    push s_team1
    push C_WHITE
    call DrawText
    push 77
    push 152
    push s_team2
    push C_BLACK
    call DrawText
    push 76
    push 151
    push s_team2
    push C_WHITE
    call DrawText
    pop bx
    pop ax
    ret

; name:    StateTitle
; purpose: TITLE state. Up / Down move the highlight, Enter on START begins a
;          new game, Enter on EXIT or Esc leaves the program.
; inputs:  none
; outputs: gamestate, menusel
; changes: none
StateTitle:
    push ax
    push KEY_UP
    call KeyHit
    cmp ax, 0
    je stt_down
    mov byte [menusel], 0
stt_down:
    push KEY_DOWN
    call KeyHit
    cmp ax, 0
    je stt_enter
    mov byte [menusel], 1
stt_enter:
    push KEY_ENTER
    call KeyHit
    cmp ax, 0
    je stt_esc
    cmp byte [menusel], 0
    jne stt_leave
    call NewGame
    mov byte [gamestate], ST_PLAYING
    jmp stt_end
stt_leave:
    mov byte [gamestate], ST_EXIT
    jmp stt_end
stt_esc:
    push KEY_ESC
    call KeyHit
    cmp ax, 0
    je stt_draw
    mov byte [gamestate], ST_EXIT
    jmp stt_end
stt_draw:
    call DrawTitle
stt_end:
    pop ax
    ret

; name:    CheckEndings
; purpose: frame step 7: Mario dead (enemy, pit) or the clock at 0, or the
;          flag pole touched. Starts the matching state.
; inputs:  none
; outputs: gamestate
; changes: none
CheckEndings:
    cmp word [clock], 0
    jne ce_dead
    mov byte [dead], 1          ; the clock at 0 kills Mario
ce_dead:
    cmp byte [dead], 0
    je ce_flag
    call StartDying
    ret
ce_flag:
    cmp byte [flagtouch], 0
    je ce_end
    call StartWin
ce_end:
    ret

; name:    StatePlaying
; purpose: PLAYING state, the frame order of Section 5.13
; inputs:  none
; outputs: all game variables
; changes: none
StatePlaying:
    push ax
    push KEY_ESC
    call KeyHit
    cmp ax, 0
    je sp_p
    mov byte [gamestate], ST_TITLE
    jmp sp_end
sp_p:
    push KEY_P
    call KeyHit
    cmp ax, 0
    je sp_run
    mov byte [gamestate], ST_PAUSED
    jmp sp_draw                 ; the picture stays visible
sp_run:
    call DebugKeys
    call UpdateMario            ; 3: Mario (keys are read from keystate)
    call UpdateEnemies          ; 4: enemies, shells, mushrooms
    call EnemiesVsMario         ; 5: stomp, damage, kick, collect
    call CollectCoins
    push word [frameticks]      ; 6: clock and invulnerability
    call UpdateClock
    call UpdateInvuln
    call CheckEndings           ; 7: death, flag pole
    cmp byte [gamestate], ST_PLAYING
    jne sp_draw
    call UpdateCamera           ; 8: camera
sp_draw:
    call DrawScene              ; 9: draw everything
sp_end:
    pop ax
    ret

; name:    DrawPauseBox
; purpose: the PAUSED message on top of the frozen picture
; inputs:  none
; outputs: none
; changes: none
DrawPauseBox:
    push 64
    push 72
    push 192
    push 48
    push C_BLACK
    call FillRect
    push 64
    push 72
    push 192
    push 48
    push C_WHITE
    call DrawFrame
    push 124
    push 82
    push s_paused
    push C_YELLOW
    call DrawText
    push 76
    push 100
    push s_pausehelp
    push C_WHITE
    call DrawText
    ret

; name:    StatePaused
; purpose: PAUSED state. Nothing updates. P resumes, Esc goes to the title.
; inputs:  none
; outputs: gamestate
; changes: none
StatePaused:
    push ax
    push KEY_P
    call KeyHit
    cmp ax, 0
    je spa_esc
    mov byte [gamestate], ST_PLAYING
    jmp spa_end
spa_esc:
    push KEY_ESC
    call KeyHit
    cmp ax, 0
    je spa_draw
    mov byte [gamestate], ST_TITLE
    jmp spa_end
spa_draw:
    call DrawScene
    call DrawPauseBox
spa_end:
    pop ax
    ret

; name:    StartDying
; purpose: Mario died: freeze everything, jumping pose, a hop of about 48
;          pixels (no hop after a pit)
; inputs:  none
; outputs: gamestate, statetimer, Mario
; changes: none
StartDying:
    mov byte [gamestate], ST_DYING
    mov word [statetimer], DYING_TIME
    mov word [marioxspeed], 0
    mov byte [onground], 0
    mov word [marioyspeed], 0
    cmp byte [deathpit], 0
    jne sdy_nohop
    mov word [marioyspeed], DEATH_HOP
sdy_nohop:
    ret

; name:    StateDying
; purpose: DYING state (Section 5.8): Mario goes up and falls off the screen
;          with gravity and no collisions. Enemies, clock and keys are frozen.
;          After the animation: lives - 1, then LIFE LOST or GAME OVER.
; inputs:  none
; outputs: gamestate, lives
; changes: none
StateDying:
    push ax
    mov ax, [marioyspeed]
    add ax, GRAVITY
    cmp ax, MAX_FALL
    jle sdy_store
    mov ax, MAX_FALL
sdy_store:
    mov [marioyspeed], ax
    add [marioyfrac], al
    mov al, ah
    cbw
    adc ax, 0
    add [marioy], ax
    call DrawScene
    dec word [statetimer]
    jnz sdy_end
    dec word [lives]
    mov word [statetimer], LIFELOST_TIME
    cmp word [lives], 0
    je sdy_over
    mov byte [gamestate], ST_LIFELOST
    jmp sdy_end
sdy_over:
    mov byte [gamestate], ST_GAMEOVER
sdy_end:
    pop ax
    ret

; name:    StateLifeLost
; purpose: LIFE LOST state: world name, Mario icon and lives left for about
;          2 seconds, then the level starts again (score and coins are kept)
; inputs:  none
; outputs: gamestate
; changes: none
StateLifeLost:
    push ax
    push C_BLACK
    call ClearBuffer
    call DrawHUD
    push 124
    push 72
    push s_world
    push C_WHITE
    call DrawText
    push 116
    push 96
    push spr_small_stand
    push 0
    call DrawSprite
    push 140
    push 100
    push 'x'
    push C_WHITE
    call DrawChar
    mov ax, 1
    cmp word [lives], 10
    jb sll_num
    mov ax, 2
sll_num:
    push 152
    push 100
    push word [lives]
    push ax
    push C_WHITE
    call DrawNumber
    dec word [statetimer]
    jnz sll_end
    call ResetLevel
    mov byte [gamestate], ST_PLAYING
sll_end:
    pop ax
    ret

; name:    StartWin
; purpose: Mario touched the flag pole: flag points by height, he snaps to
;          the pole. The clock stops because it only runs while PLAYING.
; inputs:  none
; outputs: gamestate, score, Mario
; changes: none
StartWin:
    push bx
    mov byte [gamestate], ST_WIN
    mov byte [winphase], 0
    mov bx, [flagrow]
    cmp bx, 11
    jbe sw_points
    mov bx, 11
sw_points:
    shl bx, 1
    push word [flagpts + bx]
    call AddScore
    mov word [mariox], POLE_COL * TILE_SIZE
    mov byte [marioxfrac], 0
    mov word [marioxspeed], 0
    mov word [marioyspeed], 0
    mov byte [onground], 1
    mov byte [facing], 0
    pop bx
    ret

; name:    StartComplete
; purpose: end of the win sequence: time left x 50 is added to the score
; inputs:  none
; outputs: gamestate, score, timebonus
; changes: none
StartComplete:
    push ax
    push bx
    push dx
    mov ax, [clock]
    mov bx, 50
    mul bx                      ; at most 300 * 50, fits in AX
    mov [timebonus], ax
    push ax
    call AddScore
    mov byte [gamestate], ST_COMPLETE
    pop dx
    pop bx
    pop ax
    ret

; name:    StateWin
; purpose: WIN SEQUENCE state (Section 5.11): Mario slides down the pole
;          (about 1 s), walks to the castle (about 1 s) and disappears.
;          Clock and keys are frozen.
; inputs:  none
; outputs: gamestate
; changes: none
StateWin:
    cmp byte [winphase], 0
    jne stw_walk
    add word [marioy], 3        ; slide down
    cmp word [marioy], BASE_FEET_Y
    jl stw_draw
    mov word [marioy], BASE_FEET_Y
    mov byte [winphase], 1
    mov word [statetimer], WIN_WALK
    mov word [marioxspeed], 1   ; any speed above 0 shows the run picture
    jmp stw_draw
stw_walk:
    add word [mariox], 2
    dec word [statetimer]
    jnz stw_draw
    mov byte [mariohidden], 1   ; he is inside the castle
    call StartComplete
stw_draw:
    call DrawScene
    ret

; name:    StateComplete
; purpose: LEVEL COMPLETE state: score, coins, time left and the bonus.
;          Enter goes back to the title.
; inputs:  none
; outputs: gamestate
; changes: none
;Add the final-score row and show the score before the bonus. 
StateComplete:
    push ax
    push KEY_ENTER
    call KeyHit
    cmp ax, 0
    je stc_draw
    mov byte [gamestate], ST_TITLE
    jmp stc_end
stc_draw:
    push C_BLACK
    call ClearBuffer
    push 8
    push 8
    push 304
    push 184
    push C_YELLOW
    call DrawFrame
    push 104
    push 32
    push s_complete
    push C_YELLOW
    call DrawText
    push 72
    push 72
    push s_score
    push C_WHITE
    call DrawText
    push 160
    push 72
    call DrawScore
    push 72
    push 88
    push s_coins
    push C_WHITE
    call DrawText
    push 160
    push 88
    push word [coins]
    push 2
    push C_WHITE
    call DrawNumber
    push 72
    push 104
    push s_timeleft
    push C_WHITE
    call DrawText
    push 160
    push 104
    push word [clock]
    push 3
    push C_WHITE
    call DrawNumber
    push 192
    push 104
    push s_times50
    push C_WHITE
    call DrawText
    push 72
    push 120
    push s_bonus
    push C_WHITE
    call DrawText
    push 160
    push 120
    push word [timebonus]
    push 5
    push C_LGREEN
    call DrawNumber
    push 116
    push 160
    push s_enter
    push C_LGREEN
    call DrawText
stc_end:
    pop ax
    ret

; name:    StateGameOver
; purpose: GAME OVER state: final score. Enter goes back to the title.
; inputs:  none
; outputs: gamestate
; changes: none
;Added both coin and time with DrawNumber 
StateGameOver:
    push ax
    push KEY_ENTER
    call KeyHit
    cmp ax, 0
    je sgo_draw
    mov byte [gamestate], ST_TITLE
    jmp sgo_end
sgo_draw:
    push C_BLACK
    call ClearBuffer
    push 8
    push 8
    push 304
    push 184
    push C_RED
    call DrawFrame
    push 124
    push 72
    push s_gameover
    push C_RED
    call DrawText
    push 84
    push 100
    push s_final
    push C_WHITE
    call DrawText
    push 188
    push 100
    call DrawScore
    push 116
    push 150
    push s_enter
    push C_LGREEN
    call DrawText
sgo_end:
    pop ax
    ret

; name:    StateExit
; purpose: EXIT state: the main loop leaves the game (clean exit)
; inputs:  none
; outputs: none
; changes: none
StateExit:
    ret

main:
    call SetupMemory
    jnc memory_ok
    jmp nomemory
memory_ok:
    call InitFont
    call InitLevel
    call InitSprites
    call ResetMap
    call ResetLevelState

    push 13h
    call SetVideoMode

    call InstallHandlers
    sti
    mov ax, [tickcount]
    mov [lasttick], ax

gameloop:
    mov ax, [tickcount]        ; wait until the tick counter changes
    cmp ax, [lasttick]
    je gameloop
    mov bx, ax
    sub bx, [lasttick]         ; ticks since the last frame
    mov [lasttick], ax
    mov [frameticks], bx
    call UpdateKeyPrev         ; key snapshot of this frame (once, at the start)
    call RunState              ; the code of the current game state
    call CopyBufferToScreen
    cmp byte [gamestate], ST_EXIT
    je exitprogram
    jmp gameloop

exitprogram:
    cli
    call RestoreHandlers
    sti
    push 03h
    call SetVideoMode
    call FreeMemory
    mov ax, 4C00h
    int 21h

nomemory:
    mov dx, msgnomem
    mov ah, 09h
    int 21h
    mov ax, 4C01h
    int 21h
