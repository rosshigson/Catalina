NetHack for the Propeller 2
===========================

If that prospect does not send a shiver of anticipation up your spine then 
begone, callow youth! Your elders and betters will gather here to relive 
their glory days. Or nights more likely, huddled in darkened university halls
lit only by the mysterious glow of the magical cathode ray lanterns. Row upon 
row of anxious youths, prepared to risk their all in the Mazes of Madness. 
The only sounds to be heard the furious tapping of keyboards, the chatter 
of teletypes, or the occasional cry of anguish as one of the valiant was 
vanquished by a vicious villain, or (far less often) a triumphant cry of 
victory!

Before Grand Theft Auto. Before Minecraft. Before Doom. Before Zork. Before 
pretty much anything except the original Rogue on which it was based, came 
Hack, which begat NetHack. Inspired by Dungeons and Dragons, NetHack is one 
of the oldest computer games still in active development.

Enter the Dungeons of Doom if you dare!

What you have
-------------

A complete port of NetHack 5.0.0 (the latest and greatest) to the Propeller 2,
plus compiled binaries for a P2 Edge board with PSRAM (i.e. a PC-EC32MB) or 
a P2 Evaluation board with the HyperFlash/HyperRAM add-on board. The compiled
nethack binaries are in the precompiled Serial HMI P2 demos (i.e. P2_EVAL.ZIP
and P2_EDGE.ZIP). If there are no compiled nethack binaries in the precompiled
VGA demos (i.e. P2_EVAL_VGA.ZIP and P2_EDGE_VGA.ZIP) then you will have to 
compile them from source. See the instructions later in this document.

What you need
-------------

A P2 Edge board with PSRAM (i.e. a PC-EC32MB) or a P2 Evaluation board
with the HyperFlash/HyperRAM add-on board.

A reasonably fast SD card. This port was developed on a 32Gb Sandisk Extreme,
but Catalyst and NetHack only occupy a few dozen megabytes on the SD card, 
so a smaller card is fine - it is the speed that is important. The SD card 
MUST be formatted as FAT32 with a 32kb cluster size, or Catalyst may run 
but NetHack will not load.

To play the Serial HMI versions you need a color VT100 terminal emulator. 
On Windows, Catalina's Comms.exe is ideal. You can also use payload.exe with 
the -o2 -Inone options in a Windows Terminal windows. On Linux you can use 
any sufficiently compatible VT100 emulator, such as puTTY or Minicom. In all 
cases, set the terminal screen size to 80x24. 

To play the VGA version you need the P2 A/V and Serial Host add-on boards
fitted to the appropriate pins (see the pin definitions in the relevant
platform configuration file (target/p2/P2EDGE.inc or target/p2/P2EVAL.inv) 
plus a VGA monitor and USB keyboard connected.

Notes about this version
------------------------

This version of NetHack uses a DEC style keyboad layout. Use the numeric 
keypad for movement (you may need to press Num Lock) and pay attention to 
the screen because prompts can appear anywhere. Generally, whenever you see 
an (end) or --more-- prompt, NetHack is waiting for a SPACE, RETURN or ESC 
to be entered. 

Note that this version of NetHack does not implement the ALT key, which 
NetHack refers to as the "meta" key, so to enter meta commands you must use
the # version of the same command. For example enter # s instead of ALT-s 
for the "sit" command.

In the game, type ? for help, or / to explain what you see on the screen. 

Note that just loading NetHack from the SD card into PSRAM and initializing 
the game can take 10 to 20 seconds, and this is highly dependent on the speed
of the SD card, so don't be dismayed if it is slow to get started. The game is
fast enough to play after initialization, even on a slower SD card. If the 
game appears frozen, make sure there is not a prompt somewhere on the screen 
waiting for a response.

Also note that in order to keep your current game state, you must exit NetHack
gracefully - e.g. use the save command (capital S) to save your game or # q
to quit - do not simply reset the Propeller 2 because the program caches SD
information in PSRAM during game play and only writes it back to the SD only 
at certain points in the game or on program exit.

There is a good introduction to NetHack, complete with illustrations, to be 
found here:

   https://en.wikibooks.org/wiki/NetHack/Beginning

The illustrations on that site use DEC graphics, which are not enabled by 
default. To use them in a single game use the O command (capital O) and then 
look for the symset option, choose it and select DECgraphics. This option can 
also be permanently set in nethack/nethack.cnf (for full details, see the 
NetHack documentation). Here are some options you may want to add to use
DECgraphics and speed up the program startup:

   OPTIONS=symset:DECgraphics
   OPTIONS=!legacy
   OPTIONS=!tutorial

Good luck. You're going to need it!

Building NetHack for the Propeller 2
====================================

This distribution does not contain the NetHack 5.0.0 sources, only the
Catalina patches to those sources. To compile NetHack from source you 
can download the sources from https://www.nethack.org/v500/downloads.html
or use Git to fetch them from GitHub (recommendeD). 

Be sure to get NetHack 5.0.0. The patches apply to that version only.

Follow the instructions below to download it from GitHub, patch it for 
Catalina,  and then build it. More information (e.g. about additional 
options) can be found in PATCH.TXT.

Note that some of the commands below have to build a local copy of the 
Catalina library, and so can take some time to complete (~5 minutes).

Windows instructions for building NetHack for Catalina
------------------------------------------------------

Open a Catalina Command line window. In that window:

   cd %LCCDIR%
   cd demos\catalyst\nethack
   git clone https://github.com/NetHack/NetHack.git --branch NetHack-5.0.0_Released
   cd NetHack
   git apply ..\nethack-5.0.0-catalina.patch

   powershell -ExecutionPolicy Bypass -File sys\catalina\hosttools.ps1

Then, for a P2_EDGE (Serial HMI only):

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE -StageSd

Or, for a P2_EDGE (VGA HMI only):

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE -Vga
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE -StageSd  -Vga

Or, for a P2_EDGE (both Serial HMI and VGA HMI):

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE -Vga
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE -StageSd  -All

The output will be in the following staging folder:

   build-catalina\sd_edge

Copy the entire contents of this staging folder to a Catalyst SD card.

The compiled NetHack binaries use long file names (e.g. nethack_vga.bin) 
which can be renamed (e.g. to nethack.bin) before or after copying them to a 
Catalyst SD card (or they will appear in Catalyst as NETHAC~1.BIN etc).

Or, for a P2_EVAL (Serial HMI):

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EVAL
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EVAL -StageSD 

Or, for a P2_EVAL (VGA HMI):

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EVAL -Vga
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EVAL -StageSD -Vga

The output will be in the following staging folder:

   build-catalina\sd_eval

Copy the entire contents of this staging folder to a Catalyst SD card.

The compiled NetHack binaries use long file names (e.g. nethack_vga_eval.bin)
which can be renamed (e.g. to nethack.bin) before or after copying them to a 
Catalyst SD card (or they will appear in Catalyst as NETHAC~1.BIN etc).

Linux instructions for building NetHack for Catalina
----------------------------------------------------

Open a Catalina Command line window. In that window:

   cd $LCCDIR
   cd demos/catalyst/nethack
   git clone https://github.com/NetHack/NetHack.git --branch NetHack-5.0.0_Released
   cd NetHack
   git apply ../nethack-5.0.0-catalina.patch

   sh sys/catalina/hosttools.sh

For a P2_EDGE (Serial HMI):

   bash sys/catalina/build.sh --platform P2_EDGE
   bash sys/catalina/build.sh --platform P2_EDGE --stage-sd

Or, for a P2_EDGE (VGA HMI):

   bash sys/catalina/build.sh --platform P2_EDGE --vga
   bash sys/catalina/build.sh --platform P2_EDGE --stage-sd

Or, for a P2_EDGE (both Serial HMI and VGA HMI):

   bash sys/catalina/build.sh --platform P2_EDGE
   bash sys/catalina/build.sh --platform P2_EDGE --vga
   bash sys/catalina/build.sh --platform P2_EDGE --stage-sd -all

The output will be in the following staging folder:

   build-catalina/sd_edge

Copy the entire contents of this staging folder to a Catalyst SD card.

The compiled NetHack binaries use long file names (e.g. nethack_vga.bin) 
which can be renamed (e.g. to nethack.bin) before or after copying them to a 
Catalyst SD card (or they will appear in Catalyst as NETHAC~1.BIN etc).

Or, for a P2_EVAL (serial HMI):

   bash sys/catalina/build.sh --platform P2_EVAL
   bash sys/catalina/build.sh --platform P2_EVAL --stage-sd

Or, for a P2_EVAL (VGA HMI):

   bash sys/catalina/build.sh --platform P2_EVAL --vga
   bash sys/catalina/build.sh --platform P2_EVAL --stage-sd

The output will be in the following staging folder:

   build-catalina/sd_val

Copy the entire contents of this staging folder to a Catalyst SD card.

The compiled NetHack binaries use long file names (e.g. nethack_vga_eval.bin) 
which can be renamed (e.g. to nethack.bin) before or after copying them to a 
Catalyst SD card (or they will appear in Catalyst as NETHAC~1.BIN etc).
