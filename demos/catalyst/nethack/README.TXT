NetHack for the Propeller 2
---------------------------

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

A zip file containing a complete port of NetHack 5.0.0 (the latest and
greatest) to the Propeller 2. Plus a special version of Catalina's program 
loader (Catalyst) capable of running it from an SD card. Plus a Windows
vt100 terminal emulator (comms.exe) in the vt100 folder (see the README.TXT
in that folder for details when using Linux).

NetHack 5.0.0 is available at https://www.nethack.org/v500/downloads.html. 
To comply with the NetHack license, a patch file of all Catalina's current 
mods to the NetHack 5.0.0 source code is included. these are not much use 
because building NetHack from source for the Propeller requires a modified
version of Catalina (not yet released), a modified version of Cake (not yet
available) and to run it requires a modified version of Catalyst (included,
but only in binary form).

However, fear not! All of these things will be included in both source and 
binary form as part of the next Catalina release.

What you need
-------------

This version of NetHack is compiled for the P2 Edge with 32Kb of PSRAM (i.e. 
a P2-EC32MB) or the P2 Evaluaton board with the HyperFlash/HyperRAM add-on
boeard.

This version is compiled to run at 300Mhz to improve gamne speed, but this 
should be fine on any P2 Edge or P2 Eval board.

This version is compiled to use the onboard standard Propeller 2 SD card, and 
the standard serial port at 230400 baud.

You should use a reasonably fast SD card. This port was developed on a 32Gb 
Sandisk Extreme, but Catalyst and NetHack only occupy a few dozen megabytes 
on the SD card. The SD card MUST be formatted as FAT32 with a 32kb cluster 
size, or Catalyst may run but NetHack will not load.

You need a color VT100 terminal emulator. Catalina's Comms.exe is included in 
the zip file, but this works on Windows only. You can also use payload.exe 
(also included) with the -o2 -Inone options in a Windows Terminal windows. 
On Linux you can use any sufficiently compatible VT100 emulator, such as puTTY 
or Minicom. In all cases, set the terminal screen size to 80x24. 

If you have an RTC add-on board, put it on pins 32 .. 40. Otherwise leave this
pin group vacant, because Catalina uses some pins in this range as smart pins 
for internal cog-to-cog communications.

How to get started
------------------

Load the files onto an SD card, and set the Propeller to boot from it. When 
you reboot the Propeller, you should see a Catalyst prompt:

   Catalyst 9.4(nh)
   >

All the usual Catalyst utilities are available (ls, rm, mv, cat, vi etc).
The NetHack documentation is also on the SD card, and can be read using cat 
or vi (you may need to use xl_vi on large files). For example, try:

   ls -l nethack*
or
   cat -i nethack/guide.txt
or
   xl_vi nethack/nethack.txt

To play the game itself, just enter nethack at the Catalyst prompt, follow
the on-screen instruction, and away you go. To your doom, most likely!

This version of NetHack expects a VT100 display of 80x24 rows and uses a DEC 
style keyboad layout. Use the numeric keypad for movement (you may need to 
press Num Lock) and pay attention to the screen - prompts can appear anywhere.
Generally, whenever you see an (end) or --more-- prompt, NetHack is waiting 
for a SPACE, RETURN or ESC to be entered. 

In the game, type ? for help, or / to explain what you see on the screen. 

Note that just loading NetHack from the SD card into the PSRAM can take
around 20 seconds, and this is highly dependent on the speed of the SD card, 
so don't be dismayed if it is slow to get started. The game is fast enough
to play after initialization, even on a slower SD card. If the game appears
frozen, make sure there is not a prompt somewhere on the screen waiting for
a response.

Also note that in order to keep your current game state, you must exit NetHack
gracefully - e.g. use the save command (capital S) to save your game - do not 
simply reset the Propeller 2 because the program caches information in PSRAM 
during game play and writes it back to the SD only at certain points in the
game or on program exit.

There is a good introduction to NetHack, complete with illustrations, to be 
found here:

   https://en.wikibooks.org/wiki/NetHack/Beginning

Good luck. You're going to need it!

Building NetHack for the Propeller 2
====================================

Because of its size, NetHack itself is not included here. Follow the 
instructions below to download it from GitHup, patch it for Catalina, 
and then build it. More information (e.g. about additional options)
can be found in README.TXT.

Windows instructions for building NetHack for Catalina
=======================================================

Open a Catalina Command line window. In that window:

   cd %LCCDIR%
   cd demos\catalyst\nethack
   git clone https://github.com/NetHack/NetHack.git --branch NetHack-5.0.0_Released
   cd NetHack
   git apply ..\nethack-5.0.0-catalina.patch

Leave that window open, and open an MSYS2 MINGW64 window. In that window:

   cd "/C/Program Files (x86)/Catalina_9.5/demos/catalyst/nethack/NetHack"
   sh sys/catalina/hosttools.sh

We only ever need to do that once, so close the MSYS2 window.

Back in the Catalina Command line window. For a P2_EDGE:

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EDGE
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -StageSd -Platform P2_EDGE

The output, ready to copy to a Catalyst SD card, will be in:

   build-catalina\sd_edge

Or, for a P2_EVAL:

   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1 -Platform P2_EVAL
   powershell -ExecutionPolicy Bypass -File sys\catalina\build.ps1  -StageSD -Platform P2_EVAL

The output, ready to copy to a Catalyst SD card, will be in:

   build-catalina\sd_eval

Build Catalyst as usual, and copy the contents of sd_edge or sd_eval folder
to it.


Linux instructions for building NetHack for Catalina
====================================================

Open a Catalina Command line window. In that window:

   cd $LCCDIR
   cd demos/catalyst/nethack
   git clone https://github.com/NetHack/NetHack.git --branch NetHack-5.0.0_Released
   cd NetHack
   git apply ../nethack-5.0.0-catalina.patch

   sh sys/catalina/hosttools.sh

For a P2_EDGE:

   bash sys/catalina/build.sh --platform P2_EDGE
   bash sys/catalina/build.sh --platform P2_EDGE --stage-sd

The output, ready to copy to a Catalyst SD card, will be in:

   build-catalina\sd_edge
      
Or, for a P2_EVAL:

   bash sys/catalina/build.sh --platform P2_EVAL
   bash sys/catalina/build.sh --platform P2_EVAL --stage-sd

The output, ready to copy to a Catalyst SD card, will be in:

   build-catalina\sd_eval

Build Catalyst as usual, and copy the contents of sd_edge or sd_eval folder
to it.
