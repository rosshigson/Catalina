#include <stdint.h>
#include <cog.h>

/*
 * _cogstart_NMM_fast : Start a NMM C program in any cog.
 *                      Note that the program must already be loaded  
 *                     into the correct location in Hub RAM
 *
 * NOTE: The kernel used was built with NO_INTERRUPTS and FAST_SAVE_RESTORE
 *
 * On entry:
 *    PC   : address of the main function in Hub RAM
 *    SP   : initial stack pointer (i.e. the top of the stack)
 *    arg  : argument to C main function (ends up in r2)
 * On exit:
 *    returns : cog used, or -1 on any error
 *
 */
int _cogstart_NMM_fast(uint32_t PC, uint32_t SP, void *arg) {
   return _cogstart_NMM_fast_cog(PC, SP, arg, ANY_COG);
}

