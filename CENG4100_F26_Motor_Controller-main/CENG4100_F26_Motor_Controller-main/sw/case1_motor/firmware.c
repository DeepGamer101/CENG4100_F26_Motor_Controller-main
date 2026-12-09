/* firmware.c -- the customer's current motor-control firmware (Case 1).
 *
 * A PI speed controller: each pass reads the target speed and the measured
 * speed, and sets the motor's PWM duty cycle. It computes the right answer,
 * but its run time changes from pass to pass. Your team may rewrite this file
 * (and change the hardware) to meet the requirements in the case brief. The
 * outputs must stay exactly the same: the harness in main.c checks every one.
 */
#include <stdint.h>
#include "mmio.h"
#include "firmware.h"
#include "data.h"

/* Gains live in memory (not constants) so the customer can tune them later. */
struct pi_gains gains = { GAIN_KP, GAIN_KI, INTEG_LIM };

static int32_t integ;

void control_reset(void)
{
    integ = 0;
}

/* R1: every pass must take exactly the same number of cycles, so the
 * clamps below use no branches. Each clamp computes a mask from the sign
 * bit of a difference (all 1s if negative, all 0s otherwise) and picks the
 * value with AND/ADD instead of if/else, so every pass runs the same
 * instructions. The results are identical to the original if/else code.
 *
 * __mulsi3 (software multiply) is constant-time here because its loop
 * length depends only on the gain, which is the same on every pass.
 *
 * Valid while |values| stay far below 2^31: with 12-bit speeds and the
 * gains in data.h, |kp*err| < 2^21 and |integ| <= ilim = 2^18.
 */

/* x if x <= hi, else hi */
static inline int32_t min_nb(int32_t x, int32_t hi)
{
    int32_t d = x - hi;
    return hi + (d & (d >> 31));
}

/* x if x >= lo, else lo */
static inline int32_t max_nb(int32_t x, int32_t lo)
{
    int32_t d = x - lo;
    return lo + (d & ~(d >> 31));
}

uint32_t control_step(int32_t sp, int32_t meas)
{
    int32_t err = sp - meas;
    int32_t p = gains.kp * err;

    /* anti-windup: clamp integ to [-ilim, ilim] */
    int32_t i = integ + gains.ki * err;
    i = min_nb(i, gains.ilim);
    i = max_nb(i, -gains.ilim);
    integ = i;

    /* gains are Q8 fixed point; clamp duty to [0, PWM_RANGE] */
    int32_t u = (p + i) >> 8;
    u = min_nb(u, PWM_RANGE);
    u = max_nb(u, 0);

    PWM_DUTY = (uint32_t)u;
    return (uint32_t)u;
}