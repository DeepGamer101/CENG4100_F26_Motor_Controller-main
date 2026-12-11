/* case_util.c -- shared helpers for the case-study acceptance harnesses. */
#include <stdint.h>
#include "mmio.h"
#include "uart.h"
#include "case_util.h"

uint32_t cycles_to_ns(uint32_t cycles)
{
    /* ns = cycles * (1e9 / CPU_HZ), done as a multiply by a Q16 fixed-point
       constant instead of a 64-bit divide. libgcc's 64-bit divide routine is
       about 1.7 KB, which overflows the 4 KB IMEM for most CPU_HZ values.
       NS_PER_CYCLE_Q16 is computed by the compiler; error < 1 ns per 65k ns. */
    const uint32_t NS_PER_CYCLE_Q16 =
        (uint32_t)(((1000000000ull << 16) + CPU_HZ / 2) / CPU_HZ);
    return (uint32_t)(((uint64_t)cycles * NS_PER_CYCLE_Q16) >> 16);
}

void print_us(const char *label, uint32_t ns)
{
    printf("%s: %u.%03u us\n", label, ns / 1000u, ns % 1000u);
}

void print_header(const char *case_name)
{
    printf("\n=== %s acceptance test ===\n", case_name);
    printf("CPU clock (CPU_HZ): %u Hz", (uint32_t)CPU_HZ);
#if defined(__riscv_mul) || defined(__riscv_zmmul)
    printf(", hardware multiply\n");
#else
    printf(", software multiply\n");
#endif
}
