module vibe.webview.graphics.scene;

import vibe.webview.graphics.assembly;
import std.math : sin, cos, isFinite;
import std.exception : enforce;

/// Column-major matrix, column vectors, compatible with Three.js Matrix4.
struct Matrix4 {
    double[16] values = [1.0,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1];

    Matrix4 multiply(Matrix4 rhs) const {
        Matrix4 result;
        foreach (c; 0 .. 4)
            foreach (r; 0 .. 4) {
                double sum = 0;
                foreach (k; 0 .. 4)
                    sum += values[k*4+r] * rhs.values[c*4+k];
                enforce(isFinite(sum), "Scene matrix overflow");
                result.values[c*4+r] = sum;
            }
        return result;
    }

    double[3] transformPoint(double[3] point) const {
        double[3] result;
        foreach (r; 0 .. 3) {
            result[r] = values[r]*point[0] + values[4+r]*point[1]
                      + values[8+r]*point[2] + values[12+r];
            enforce(isFinite(result[r]), "Scene point overflow");
        }
        return result;
    }
}

/// Local matrix T * Rx * Ry * Rz * S, Euler order XYZ in radians.
Matrix4 localMatrix(AssemblyNode node) {
    auto x = node.rotation[0], y = node.rotation[1], z = node.rotation[2];
    auto a = cos(x), b = sin(x), c = cos(y), d = sin(y), e = cos(z), f = sin(z);
    Matrix4 rx, ry, rz, scaling, translation;
    rx.values[5]=a; rx.values[6]=b; rx.values[9]=-b; rx.values[10]=a;
    ry.values[0]=c; ry.values[2]=-d; ry.values[8]=d; ry.values[10]=c;
    rz.values[0]=e; rz.values[1]=f; rz.values[4]=-f; rz.values[5]=e;
    foreach (i; 0 .. 3) {
        enforce(isFinite(node.translation[i]) && isFinite(node.rotation[i])
                && isFinite(node.scale[i]) && node.scale[i] > 0, "Invalid local transform");
        scaling.values[i*5]=node.scale[i];
        translation.values[12+i]=node.translation[i];
    }
    return translation.multiply(rx).multiply(ry).multiply(rz).multiply(scaling);
}

struct SceneNode {
    string id;
    string parentId;
    string modelResource;
    Matrix4 local;
    Matrix4 world;
}

/// Parent-first snapshot. One graphic node per occurrence, not per BOM unit.
/// No renderer objects, filesystem access or recursive traversal.
SceneNode[] buildSceneGraph(AssemblyModel model) {
    enforce(model !is null, "Assembly model required");
    auto nodes = model.occurrences();
    size_t[][string] children;
    size_t root;
    foreach (i, ref node; nodes) {
        if (node.parentId.length) children[node.parentId] ~= i;
        else root = i;
    }
    struct Work { size_t index; Matrix4 parent; }
    Work[] stack = [Work(root, Matrix4.init)];
    SceneNode[] result;
    result.reserve(nodes.length);
    while (stack.length) {
        auto work = stack[$-1]; stack.length--;
        auto node = nodes[work.index];
        auto local = localMatrix(node);
        auto world = work.parent.multiply(local);
        result ~= SceneNode(node.id, node.parentId, node.modelResource, local, world);
        auto descendants = children.get(node.id, null);
        foreach_reverse (child; descendants) stack ~= Work(child, world);
    }
    return result;
}

unittest {
    import std.math : PI, abs;
    AssemblyNode root; root.id="r"; root.name="Root";
    root.translation=[10.0,0,0]; root.rotation=[0.0,0,PI/2];
    root.scale=[2.0,2,2];
    AssemblyNode child; child.id="c"; child.parentId="r"; child.name="Part";
    child.partNumber="P"; child.translation=[1.0,0,0];
    auto graph=buildSceneGraph(new AssemblyModel([child,root]));
    assert(graph.length==2 && graph[0].id=="r" && graph[1].id=="c");
    auto point=graph[1].world.transformPoint([0.0,0,0]);
    assert(abs(point[0]-10)<1e-10 && abs(point[1]-2)<1e-10);
    auto local=graph[1].local.transformPoint([0.0,0,0]);
    assert(local[0]==1);
}
