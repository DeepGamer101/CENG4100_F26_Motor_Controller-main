/* case1_sweep -- Verification for Case 1 beyond the recorded data.
 *
 * The brief warns: "The recorded inputs are not every input" and "a design
 * that is constant-time only for today's gains is a risk worth writing down."
 * This program:
 *   1. runs control_step() on 4,000 inputs the harness never uses (random
 *      12-bit setpoints and speeds, plus extremes that drive the integrator
 *      and the duty cycle into both clamps), checks every output against
 *      the client's original if/else controller, and checks that every pass
 *      takes the same number of cycles;
 *   2. measures the pass time for other gain settings, to show how much
 *      budget a retune would use.
 * Returns 0 (PASS) if outputs match and cycles are constant for each gain.
 */
#include <stdint.h>
#include "mmio.h"
#include "uart.h"
#include "../case1_motor/firmware.c"   /* the firmware under test */

#define N_RANDOM 4000

/* The client's original controller, used as the reference model. */
static int32_t ref_integ;
static uint32_t ref_step(int32_t sp, int32_t meas)
{
    int32_t err = sp - meas;
    int32_t p = gains.kp * err;
    ref_integ += gains.ki * err;
    if (ref_integ > gains.ilim) ref_integ = gains.ilim;
    else if (ref_integ < -gains.ilim) ref_integ = -gains.ilim;
    int32_t u = (p + ref_integ) >> 8;
    if (u < 0) u = 0;
    else if (u > PWM_RANGE) u = PWM_RANGE;
    return (uint32_t)u;
}

static uint32_t seed = 12345u;
static uint32_t rnd(void)
{
    seed = seed * 1103515245u + 12345u;
    return seed >> 8;
}

/* Run n passes; return 1 if all outputs match and cycles are constant. */
static int sweep(const char *label, int n, uint32_t *cycles_out)
{
    uint32_t mn = 0xFFFFFFFFu, mx = 0, wrong = 0;
    control_reset();
    ref_integ = 0;
    for (int i = 0; i < n; i++) {
        int32_t sp, meas;
        switch (i & 7) {                 /* mix extremes into the random run */
        case 0:  sp = 4095; meas = 0;    break;   /* max error: clamp high */
        case 1:  sp = 0;    meas = 4095; break;   /* min error: clamp low  */
        default: sp = (int32_t)(rnd() % 4096u); meas = (int32_t)(rnd() % 4096u);
        }
        uint32_t t0 = TIMER_COUNT;
        uint32_t duty = control_step(sp, meas);
        uint32_t t1 = TIMER_COUNT;
        uint32_t dt = t1 - t0;
        if (dt < mn) mn = dt;
        if (dt > mx) mx = dt;
        if (duty != ref_step(sp, meas)) wrong++;
    }
    printf("%s: %d passes, wrong %u, cycles min %u max %u\n",
           label, n, wrong, mn, mx);
    *cycles_out = mx;
    return (wrong == 0) && (mn == mx);
}

int main(void)
{
    int ok = 1;
    uint32_t c;

    printf("\n=== Case 1 sweep: inputs and gains the harness never uses ===\n");
    PWM_PERIOD = PWM_RANGE;
    PWM_CTRL = 1;

    /* 1. Today's gains, unseen inputs */
    ok &= sweep("Gains kp=300 ki=12 (shipped)", N_RANDOM, &c);

    /* 2. Retuned gains: constant within each setting, but how many cycles? */
    static const int32_t kp_list[] = { 1, 255, 1023, 4095, 65535 };
    static const int32_t ki_list[] = { 1, 63,  255,  1023, 65535 };
    for (int g = 0; g < 5; g++) {
        gains.kp = kp_list[g];
        gains.ki = ki_list[g];
        ok &= sweep("Retuned gains", 400, &c);
        printf("  kp=%d ki=%d -> %u cycles = %u ns at CPU_HZ (budget 2900 ns)\n",
               gains.kp, gains.ki, c,
               (uint32_t)(((uint64_t)c * 1000000000ull) / CPU_HZ));
    }

    puts(ok ? "SWEEP: PASS" : "SWEEP: FAIL");
    return ok ? 0 : 1;
}