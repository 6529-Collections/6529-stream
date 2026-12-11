"""Specialize OpenZeppelin Math.mul512 and Math.mulDiv to the royalty denominator."""

import z3

from .proof import D, MAX, WORD, uint


def prove_royalties(prove, trees):
    # Work with the mathematical product. MUL is its low word and MULMOD uses
    # the full product. All later obligations are linear or fixed-width.
    price, rate, p = z3.Ints("price rate product")
    prove("product fits and quotient cannot exceed price",
          [uint(price), 0 <= rate, rate <= D, p == price * rate],
          z3.And(0 <= p, p <= price * D, p < D * WORD, p / D <= price))
    domain = [0 <= p, p < D * WORD]
    high, low = p / WORD, p % WORD
    mm = p % MAX
    reconstructed = (mm - low - z3.If(mm < low, 1, 0)) % WORD
    prove("mul512 reconstructs high word", domain, reconstructed == high)
    prove("single word division", domain + [high == 0], low / D == p / D)
    large = domain + [high != 0]
    prove("large product passes overflow guard", large, z3.And(high < D, uint(p / D)))

    # Subtract the remainder with a borrow. Each sub wraps modulo one word.
    r = p % D
    h = (high - z3.If(r > low, 1, 0)) % WORD
    l = (low - r) % WORD
    prove("subtract remainder with borrow", large, h * WORD + l == D * (p / D))

    # Evaluate the constant path of the assembly and all six Newton steps.
    twos = D & (-D % WORD)
    odd = D // twos
    shift = ((-twos % WORD) // twos + 1) % WORD
    inverse = (3 * odd) ^ 2
    for _ in range(6):
        inverse = (inverse * (2 - odd * inverse)) % WORD
    if D != odd * twos or shift * twos != WORD or odd * inverse % WORD != 1:
        raise ValueError("The fixed denominator or inverse changed")

    hi, lo, q = z3.Ints("hi lo quotient")
    exact = [uint(hi), uint(lo), uint(q), hi * WORD + lo == D * q]
    prove("factor out powers of two", exact,
          z3.And(lo % twos == 0, lo / twos < shift, lo / twos + hi * shift == odd * q))
    # The low part fits below the lowest possible set bit of the shifted high word.
    a, b = z3.BitVecs("lowPart highWord", 256)
    prove("bitwise merge equals word addition", [z3.ULT(a, shift)],
          (a | (b * shift)) == a + b * shift)
    merged = (lo / twos + (hi * shift) % WORD) % WORD
    prove("merged word is the reduced dividend", exact, merged == (odd * q) % WORD)
    prove("inverse returns the full quotient", [uint(q)],
          ((odd * q) % WORD * inverse) % WORD == q)
