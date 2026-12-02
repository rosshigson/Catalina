/*
Copyright 2018 Embedded Microprocessor Benchmark Consortium (EEMBC)

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

Original Author: Shay Gal-on
*/
#include "coremark.h"
#include "core_portme.h"
#include <time.h>
#include <int64.h>
#include <prop2.h>

#if (MEM_METHOD == MEM_MALLOC)
#include <stdlib.h>
#endif

#if VALIDATION_RUN
volatile ee_s32 seed1_volatile = 0x3415;
volatile ee_s32 seed2_volatile = 0x3415;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PERFORMANCE_RUN
volatile ee_s32 seed1_volatile = 0x0;
volatile ee_s32 seed2_volatile = 0x0;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PROFILE_RUN
volatile ee_s32 seed1_volatile = 0x8;
volatile ee_s32 seed2_volatile = 0x8;
volatile ee_s32 seed3_volatile = 0x8;
#endif
volatile ee_s32 seed4_volatile = ITERATIONS;
volatile ee_s32 seed5_volatile = 0;
/* Porting : Timing functions
        How to capture time and convert to seconds must be ported to whatever is
   supported by the platform. e.g. Read value from on board RTC, read value from
   cpu clock cycles performance counter etc. Sample implementation for standard
   time.h and windows.h definitions included.
*/

static Uint64 zero_ticks;
static CORETIMETYPE ticks_per_sec;

/*
 * _cnt64() : Return the system counter as a Uint64. 
 *            Uses the existing _cnthl() function, but this
 *            version allows 64 bit arithmetic, comparison
 *            and bitwise operations to be performed on the 
 *            result. Works in all memory models.
 */
Uint64 _cnt64() {
   counter64_t cnt = _cnthl();
   return _int64(cnt.high, cnt.low);
}


CORETIMETYPE
barebones_clock()
{
  Uint64 current_ticks = _cnt64();
  CORETIMETYPE time;
  time = _low(_div64(_sub64(current_ticks, zero_ticks), _int32(ticks_per_sec)));
  return time;
}
/* Define : TIMER_RES_DIVIDER
        Divider to trade off timer resolution and total time that can be
   measured.

        Use lower values to increase resolution, but make sure that overflow
   does not occur. If there are issues with the return value overflowing,
   increase this value.
        */
#define GETMYTIME(_t)              (*_t = barebones_clock())
#define MYTIMEDIFF(fin, ini)       ((fin) - (ini))
#define TIMER_RES_DIVIDER          1
#define SAMPLE_TIME_IMPLEMENTATION 1
#define EE_TICKS_PER_SEC           (CLOCKS_PER_SEC / TIMER_RES_DIVIDER)

/** Define Host specific (POSIX), or target specific global time variables. */
static CORETIMETYPE start_time_val, stop_time_val;

/* Function : start_time
        This function will be called right before starting the timed portion of
   the benchmark.

        Implementation may be capturing a system timer (as implemented in the
   example code) or zeroing some system parameters - e.g. setting the cpu clocks
   cycles to 0.
*/
void
start_time(void)
{
    GETMYTIME(&start_time_val);
}
/* Function : stop_time
        This function will be called right after ending the timed portion of the
   benchmark.

        Implementation may be capturing a system timer (as implemented in the
   example code) or other system parameters - e.g. reading the current value of
   cpu cycles counter.
*/
void
stop_time(void)
{
    GETMYTIME(&stop_time_val);
}
/* Function : get_time
        Return an abstract "ticks" number that signifies time on the system.

        Actual value returned may be cpu cycles, milliseconds or any other
   value, as long as it can be converted to seconds by <time_in_secs>. This
   methodology is taken to accommodate any hardware or simulated platform. The
   sample implementation returns millisecs by default, and the resolution is
   controlled by <TIMER_RES_DIVIDER>
*/
CORE_TICKS
get_time(void)
{
    CORE_TICKS elapsed
        = (CORE_TICKS)(MYTIMEDIFF(stop_time_val, start_time_val));
    return elapsed;
}
/* Function : time_in_secs
        Convert the value returned by get_time to seconds.

        The <secs_ret> type is used to accommodate systems with no support for
   floating point. Default implementation implemented by the EE_TICKS_PER_SEC
   macro above.
*/
secs_ret
time_in_secs(CORE_TICKS ticks)
{
    secs_ret retval = ((secs_ret)ticks) / (secs_ret)EE_TICKS_PER_SEC;
    return retval;
}

ee_u32 default_num_contexts = MULTITHREAD;

/* Function : portable_init
        Target specific initialization code
        Test for some common mistakes.
*/
void
portable_init(core_portable *p, int *argc, char *argv[])
{

    (void)argc; // prevent unused warning
    (void)argv; // prevent unused warning

    zero_ticks = _cnt64();
    ticks_per_sec = _clockfreq() / 1000;

    if (sizeof(ee_ptr_int) != sizeof(ee_u8 *))
    {
        ee_printf(
            "ERROR! Please define ee_ptr_int to a type that holds a "
            "pointer!\n");
    }
    if (sizeof(ee_u32) != 4)
    {
        ee_printf("ERROR! Please define ee_u32 to a 32b unsigned type!\n");
    }
    p->portable_id = 1;
}
/* Function : portable_fini
        Target specific final code
*/
void
portable_fini(core_portable *p)
{
    p->portable_id = 0;
    fflush(stdin);
    _waitsec(1); // give messages a chance to be sent
}

#if (MULTITHREAD > 1)

/* Function: core_start_parallel
        Start benchmarking in a parallel context.

        Two implementations are provided, one using pthreads, one using cogs.
*/
/* Function: core_stop_parallel
        Stop a parallel context execution of coremark, and gather the results.

        Two implementations are provided, one using pthreads, one using cogs.
*/
#if USE_PTHREAD
ee_u8
core_start_parallel(core_results *res)
{
    return (ee_u8)pthread_create(
        &(res->port.thread), NULL, iterate, (void *)res);
}
ee_u8
core_stop_parallel(core_results *res)
{
    void *retval;
    return (ee_u8)pthread_join(res->port.thread, &retval);
}
#elif USE_COGS
#define STACK_SIZE 1000
int id = 0;
unsigned long stacks[STACK_SIZE* 8]; // MUST BE IN HUB RAM!!!

// define a version of iterate that can be called as a 
// cog function that signals when it is done!
void
cog_iterate(void *res) {
  core_results *r = res;
  //ee_printf("iterating %d times on cog %d starting\n", r->iterations, _cogid());
  iterate(r);
  //ee_printf("iterating on cog %d complete\n", _cogid());
  r->port.done = 1;
  while(1); // never return!
}

#if defined(__CATALINA_NO_INTERRUPTS) && defined(__CATALINA_FAST_SAVE_RESTORE)
#define cogstart _cogstart_fast_C // can use fast kernel
#else
#define cogstart _cogstart_C // use normal kernel
#endif

ee_u8
core_start_parallel(core_results *res)
{
    res->port.id  = ++id;
    res->port.res = 0;
    res->port.done = 0;
    res->port.cog = cogstart(&cog_iterate, res, &stacks[STACK_SIZE*(res->port.id)], STACK_SIZE);
    if (res->port.cog < 0) {
       //ee_printf("cog %d started (this cog)\n", _cogid());
       iterate(res);
       res->port.done = 1;
    }
    else {
       //ee_printf("cog %d started\n", res->port.cog);
    }
    return res->port.cog;
}

ee_u8
core_stop_parallel(core_results *res)
{
    do {} while (res->port.done == 0); // wait till done!
    //ee_printf("cog %d stopped\n", res->port.cog);
    return res->port.res;
}

#else /* no standard multicore implementation */
#error \
    "Please implement multicore functionality in core_portme.c to use multiple contexts."
#endif /* multithread implementations */
#endif

#if (MEM_METHOD == MEM_MALLOC)
/* Function: portable_malloc
        Provide malloc() functionality in a platform specific way.
*/
void *
portable_malloc(size_t size)
{
    return malloc(size);
}
/* Function: portable_free
        Provide free() functionality in a platform specific way.
*/
void
portable_free(void *p)
{
    free(p);
}
#else
void *
portable_malloc(size_t size)
{
    return NULL;
}
void
portable_free(void *p)
{
    p = NULL;
}
#endif

