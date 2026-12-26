module uim.inventory.domain.types;

import uim.inventory.domain.exceptions : DomainException;
import std.conv : to;

/// Stock keeping unit: 3–20 characters, A–Z, 0–9 and '-'. Normalized to upper case.
struct Sku {
    private string value_;

    this(string raw) {
        import std.string : strip, toUpper;
        auto v = raw.strip.toUpper;
        if (v.length < 3 || v.length > 20) throw new DomainException("error.sku.invalid", ["sku": raw]);
        foreach (c; v)
            if (!(c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-'))
                throw new DomainException("error.sku.invalid", ["sku": raw]);
        value_ = v;
    }

    string toString() const { return value_; }
}

/// Non-negative amount in minor units (cents) of a fixed currency.
/// Integer arithmetic avoids binary floating point rounding.
struct Money {
    long cents;
    string currency = "EUR";

    this(long cents, string currency = "EUR") {
        if (cents < 0) throw new DomainException("error.price.negative");
        if (cents > 100_000_000_00) throw new DomainException("error.price.tooHigh");
        this.cents = cents;
        this.currency = currency;
    }

    Money times(long quantity) const {
        import core.checkedint : muls;
        bool overflow;
        auto result = muls(cents, quantity, overflow);
        if (overflow) throw new DomainException("error.price.tooHigh");
        Money m;
        m.cents = result;
        m.currency = currency;
        return m;
    }

    Money plus(Money other) const {
        if (other.currency != currency) throw new DomainException("error.currency.mismatch");
        Money m;
        m.cents = cents + other.cents;
        m.currency = currency;
        return m;
    }
}

unittest {
    import std.exception : assertThrown;
    assert(Sku(" ab-12 ").toString == "AB-12");
    assertThrown!DomainException(Sku("a"));
    assertThrown!DomainException(Sku("AB_12"));
    assert(Money(250).times(4).cents == 1000);
    assert(Money(100).plus(Money(50)).cents == 150);
    assertThrown!DomainException(Money(-1));
}
