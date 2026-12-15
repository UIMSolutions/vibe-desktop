module vibe.webview.graphics.tolerance;

import std.exception : enforce;
import std.math : isFinite;

enum ToleranceUnit { millimeter, degree }
enum ToleranceStatus { belowLimit, withinLimits, aboveLimit }

struct ToleranceSpec {
    double nominal;
    double lowerDeviation;
    double upperDeviation;
    ToleranceUnit unit;

    static ToleranceSpec symmetric(double nominal, double tolerance, ToleranceUnit unit) {
        enforce(isFinite(tolerance) && tolerance >= 0, "Invalid symmetric tolerance");
        auto spec = ToleranceSpec(nominal, -tolerance, tolerance, unit);
        spec.validate();
        return spec;
    }

    void validate() const {
        enforce(unit == ToleranceUnit.millimeter || unit == ToleranceUnit.degree, "Unknown tolerance unit");
        enforce(isFinite(nominal) && isFinite(lowerDeviation) && isFinite(upperDeviation), "Nonfinite tolerance");
        enforce(lowerDeviation <= upperDeviation, "Reversed tolerance interval");
        enforce(isFinite(nominal + lowerDeviation) && isFinite(nominal + upperDeviation), "Tolerance limit overflow");
        enforce(lowerLimit() >= 0, "Negative distance or angle limit");
        if (unit == ToleranceUnit.degree)
            enforce(nominal >= 0 && nominal <= 180 && upperLimit() <= 180, "Angle outside supported range");
        else enforce(nominal >= 0, "Negative nominal distance");
    }
    double lowerLimit() const { return nominal + lowerDeviation; }
    double upperLimit() const { return nominal + upperDeviation; }
}

struct ToleranceResult {
    double actual;
    double deviation;
    double lowerLimit;
    double upperLimit;
    ToleranceUnit unit;
    ToleranceStatus status;
    bool accepted() const { return status == ToleranceStatus.withinLimits; }
}

/// Inclusive limits; no implicit rounding, epsilon or uncertainty guard band.
ToleranceResult evaluateTolerance(ToleranceSpec spec, double actual, ToleranceUnit unit) {
    spec.validate();
    enforce(unit == spec.unit, "Measurement unit mismatch");
    enforce(isFinite(actual) && actual >= 0, "Invalid actual value");
    if (unit == ToleranceUnit.degree) enforce(actual <= 180, "Angle outside supported range");
    auto deviation = actual - spec.nominal;
    enforce(isFinite(deviation), "Deviation overflow");
    auto low = spec.lowerLimit(), high = spec.upperLimit();
    auto status = actual < low ? ToleranceStatus.belowLimit :
                  actual > high ? ToleranceStatus.aboveLimit : ToleranceStatus.withinLimits;
    return ToleranceResult(actual, deviation, low, high, unit, status);
}

unittest {
    import std.exception : assertThrown;
    auto spec = ToleranceSpec(100, -0.5, 1, ToleranceUnit.millimeter);
    assert(evaluateTolerance(spec,99.5,spec.unit).accepted());
    assert(evaluateTolerance(spec,101,spec.unit).accepted());
    assert(evaluateTolerance(spec,99.49,spec.unit).status == ToleranceStatus.belowLimit);
    assert(evaluateTolerance(spec,101.01,spec.unit).status == ToleranceStatus.aboveLimit);
    assert(evaluateTolerance(spec,100.5,spec.unit).deviation == 0.5);
    auto angle = ToleranceSpec.symmetric(90,1,ToleranceUnit.degree);
    assert(evaluateTolerance(angle,91,angle.unit).accepted());
    assertThrown(evaluateTolerance(angle,90,ToleranceUnit.millimeter));
    assertThrown(evaluateTolerance(angle,double.nan,angle.unit));
    assertThrown(evaluateTolerance(angle,181,angle.unit));
    assertThrown(ToleranceSpec.symmetric(0,1,ToleranceUnit.millimeter));
    assertThrown(evaluateTolerance(ToleranceSpec(10,2,-2,spec.unit),10,spec.unit));
    auto zero = ToleranceSpec.symmetric(10,0,spec.unit);
    assert(evaluateTolerance(zero,10,spec.unit).accepted());
    assert(!evaluateTolerance(zero,10.01,spec.unit).accepted());
}
