module vibe.webview.graphics.measurement;

import vibe.webview.graphics.scene : Matrix4;
import std.math : isFinite, abs, sqrt, atan2;
import std.exception : enforce;

alias Point3 = double[3];

private void validatePoint(Point3 p) {
    foreach (v; p) enforce(isFinite(v), "Nonfinite measurement coordinate");
}
private Point3 difference(Point3 a, Point3 b) {
    validatePoint(a); validatePoint(b);
    Point3 result;
    foreach (i; 0 .. 3) result[i] = a[i] - b[i];
    validatePoint(result);
    return result;
}
private double magnitude(Point3 p) {
    validatePoint(p);
    double scale = 0;
    foreach (v; p) if (abs(v) > scale) scale = abs(v);
    if (scale == 0) return 0;
    double sum = 0;
    foreach (v; p) { auto n = v / scale; sum += n*n; }
    auto result = scale * sqrt(sum);
    enforce(isFinite(result), "Measurement overflow");
    return result;
}

/// Euclidean distance in the coordinate system's length units.
double distance3D(Point3 a, Point3 b) {
    return magnitude(difference(a,b));
}

/// Angle ABC in radians, in [0, pi]. Coincident endpoints are rejected.
double angle3D(Point3 a, Point3 b, Point3 c) {
    auto u = difference(a,b), v = difference(c,b);
    auto nu = magnitude(u), nv = magnitude(v);
    enforce(nu > 0 && nv > 0, "Angle requires nonzero vectors");
    foreach (i; 0 .. 3) { u[i] /= nu; v[i] /= nv; }
    Point3 cross = [u[1]*v[2]-u[2]*v[1],
                    u[2]*v[0]-u[0]*v[2],
                    u[0]*v[1]-u[1]*v[0]];
    auto dot = u[0]*v[0]+u[1]*v[1]+u[2]*v[2];
    return atan2(magnitude(cross),dot);
}

/// Axis-aligned bounds; initialized only from explicit finite points.
struct Bounds3D {
    private Point3 low;
    private Point3 high;
    private bool initialized;

    bool valid() const { return initialized; }
    Point3 minimum() const { enforce(initialized,"Empty bounds"); return low; }
    Point3 maximum() const { enforce(initialized,"Empty bounds"); return high; }
    void includePoint(Point3 p) {
        validatePoint(p);
        if (!initialized) { low=p; high=p; initialized=true; return; }
        foreach (i; 0 .. 3) {
            if (p[i]<low[i]) low[i]=p[i];
            if (p[i]>high[i]) high[i]=p[i];
        }
    }
    void includeBounds(Bounds3D other) {
        if (other.valid()) { includePoint(other.minimum()); includePoint(other.maximum()); }
    }
    Point3 dimensions() const { return difference(maximum(),minimum()); }
    double diagonal() const { return magnitude(dimensions()); }
    /// Bounding-box volume, not actual solid volume.
    double volume() const {
        auto d=dimensions();
        if (d[0]==0 || d[1]==0 || d[2]==0) return 0;
        // Extended intermediate precision reduces avoidable intermediate overflow.
        auto result=cast(double)(cast(real)d[0]*d[1]*d[2]);
        enforce(isFinite(result), "Bounding volume overflow");
        return result;
    }
    /// Conservative world-space AABB of this local box under an affine transform.
    Bounds3D transformed(Matrix4 matrix) const {
        enforce(initialized, "Empty bounds");
        enforce(matrix.values[3]==0 && matrix.values[7]==0 &&
                matrix.values[11]==0 && matrix.values[15]==1, "Affine matrix required");
        Bounds3D result;
        foreach (corner; 0 .. 8) {
            Point3 point;
            foreach (i; 0 .. 3) point[i]=(corner & (1<<i)) ? high[i] : low[i];
            result.includePoint(matrix.transformPoint(point));
        }
        return result;
    }
}

Bounds3D boundsOf(const(Point3)[] points) {
    enforce(points.length>0, "Points required");
    Bounds3D result;
    foreach (p; points) result.includePoint(p);
    return result;
}

unittest {
    import std.math : PI;
    import std.exception : assertThrown;
    assert(distance3D([0.0,0,0],[3.0,4,0])==5);
    assert(abs(angle3D([1.0,0,0],[0.0,0,0],[0.0,1,0])-PI/2)<1e-12);
    assert(abs(angle3D([1.0,0,0],[0.0,0,0],[-1.0,0,0])-PI)<1e-12);
    assertThrown(angle3D([0.0,0,0],[0.0,0,0],[1.0,0,0]));
    assertThrown(distance3D([double.nan,0,0],[0.0,0,0]));
    Bounds3D box;
    assertThrown(box.volume());
    box.includePoint([-1.0,-2,-3]); box.includePoint([1.0,2,3]);
    assert(box.dimensions()==[2.0,4,6] && box.volume()==48);
    Matrix4 m;
    m.values[0]=0; m.values[1]=1; m.values[4]=-1; m.values[5]=0;
    m.values[12]=10;
    auto world=box.transformed(m);
    assert(world.minimum()==[8.0,-1,-3] && world.maximum()==[12.0,1,3]);
    assert(world.volume()==48);
    assertThrown(distance3D([double.max,0,0],[-double.max,0,0]));
}
