/* periph_test -- checks every memory-mapped peripheral through top.v's bus decode.
 * Run in simulation with typed input:
 *   python sw/build.py periph_test
 *   python scripts/sim.py --program sw/build/periph_test --uart-in sw/periph_test/input.txt
 * Returns 0 (PASS via tohost) when every check matches.
 */
#include <stdint.h>
#include "mmio.h"
#include "uart.h"

static int failures;

static void expect(const char *what, uint32_t got, uint32_t want)
{
    if (got != want) {
        printf("  FAIL %s: got 0x%08x, expected 0x%08x\n", what, got, want);
        failures++;
    } else {
        printf("  ok   %s\n", what);
    }
}

int main(void)
{
    printf("Peripheral test\n");

    /* GPIO: LED and SEG read back, upper bits ignored */
    LED = 0xFFFF1234u;
    expect("LED readback", LED, 0x1234u);
    SEG = 0x0000BEEFu;
    expect("SEG readback", SEG, 0xBEEFu);
    expect("SW reads 0 in sim", SW, 0u);

    /* Timer: counts up, and CTRL=1 resets it */
    uint32_t t0 = TIMER_COUNT;
    uint32_t t1 = TIMER_COUNT;
    expect("timer counts up", t1 > t0, 1u);
    TIMER_CTRL = 1;
    uint32_t t2 = TIMER_COUNT;
    expect("timer reset is small", t2 < 20u, 1u);

    /* PWM: registers read back, 16-bit fields */
    PWM_PERIOD = 0x00010064u;          /* 100, upper bits dropped */
    PWM_DUTY   = 25;
    PWM_CTRL   = 1;
    expect("PWM_PERIOD readback", PWM_PERIOD, 100u);
    expect("PWM_DUTY readback",   PWM_DUTY,   25u);
    expect("PWM_CTRL readback",   PWM_CTRL,   1u);
    PWM_CTRL = 0;

    /* UART RX: typed bytes arrive in order through the FIFO */
    printf("Type: ");
    char a = (char)getchar();
    char b = (char)getchar();
    char c = (char)getchar();
    printf("%c%c%c\n", a, b, c);
    expect("RX byte 1", (uint32_t)a, 'a');
    expect("RX byte 2", (uint32_t)b, 'b');
    expect("RX byte 3", (uint32_t)c, 'c');
    expect("RX empty after reads", UART_STATUS & 2u, 0u);

    printf("%s\n", failures ? "Peripheral test FAILED" : "Peripheral test passed");
    return failures;
}