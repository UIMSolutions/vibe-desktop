module vibe.webview.graphics.assembly;

import std.algorithm.sorting : sort;
import std.exception : enforce;
import std.math : isFinite;

/// One occurrence in a product tree. Quantities are positive whole units.
struct AssemblyNode {
    string id;
    string parentId;
    string partNumber;
    string name;
    ulong quantity = 1;
    string material;
    string modelResource;
    double[3] translation = [0.0, 0.0, 0.0];
    double[3] rotation = [0.0, 0.0, 0.0]; // radians, XYZ
    double[3] scale = [1.0, 1.0, 1.0];
}
struct BomLine {
    string partNumber;
    ulong quantity;
}

/// Validates a single rooted tree, independent of input order.
/// IDs identify occurrences, part numbers identify reusable products.
final class AssemblyModel {
    private AssemblyNode[] nodes;
    private size_t[string] indices;
    private size_t[][] children;
    private size_t rootIndex;

    this(const(AssemblyNode)[] input) {
        enforce(input.length > 0 && input.length <= 100_000, "Invalid assembly size");
        nodes = input.dup;
        children.length = nodes.length;
        size_t roots;
        foreach (i, ref n; nodes) {
            enforce(n.id.length && n.name.length && n.quantity > 0, "Invalid assembly node");
            enforce((n.id in indices) is null, "Duplicate occurrence ID");
            indices[n.id] = i;
            foreach (v; n.translation) enforce(isFinite(v), "Invalid translation");
            foreach (v; n.rotation) enforce(isFinite(v), "Invalid rotation");
            foreach (v; n.scale) enforce(isFinite(v) && v > 0, "Invalid scale");
            if (!n.parentId.length) { rootIndex = i; ++roots; }
        }
        enforce(roots == 1, "Assembly needs exactly one root");
        foreach (i, ref n; nodes) {
            if (!n.parentId.length) continue;
            auto parent = n.parentId in indices;
            enforce(parent !is null && *parent != i, "Invalid assembly parent");
            children[*parent] ~= i;
        }
        // Iterative traversal avoids recursion limits. Disconnected cycles fail.
        size_t[] stack = [rootIndex];
        size_t visited;
        while (stack.length) {
            auto i = stack[$-1]; stack.length--;
            ++visited;
            if (!children[i].length)
                enforce(nodes[i].partNumber.length > 0, "Leaf requires part number");
            stack ~= children[i];
        }
        enforce(visited == nodes.length, "Disconnected or cyclic assembly");
    }

    AssemblyNode[] occurrences() { return nodes.dup; }
    AssemblyNode root() { return nodes[rootIndex]; }

    /// Flatten leaf quantities, multiplying all occurrence quantities along paths.
    BomLine[] billOfMaterials() {
        struct Work { size_t index; ulong multiplier; }
        Work[] stack = [Work(rootIndex, 1)];
        ulong[string] totals;
        while (stack.length) {
            auto work = stack[$-1]; stack.length--;
            auto n = nodes[work.index];
            enforce(work.multiplier <= ulong.max / n.quantity, "BOM quantity overflow");
            auto count = work.multiplier * n.quantity;
            if (!children[work.index].length) {
                auto existing = totals.get(n.partNumber, 0UL);
                enforce(existing <= ulong.max - count, "BOM total overflow");
                totals[n.partNumber] = existing + count;
            } else {
                foreach (child; children[work.index]) stack ~= Work(child, count);
            }
        }
        BomLine[] result;
        foreach (number, quantity; totals) result ~= BomLine(number, quantity);
        result.sort!((a,b) => a.partNumber < b.partNumber);
        return result;
    }
}

unittest {
    import std.exception : assertThrown;
    AssemblyNode r; r.id="root"; r.name="Assembly";
    AssemblyNode g; g.id="group"; g.parentId="root"; g.name="Group"; g.quantity=3;
    AssemblyNode p; p.id="p1"; p.parentId="group"; p.name="Bolt"; p.partNumber="B"; p.quantity=2;
    auto q=p; q.id="p2"; q.parentId="root"; q.quantity=1;
    auto model=new AssemblyModel([p,r,q,g]);
    auto bom=model.billOfMaterials();
    assert(bom.length==1 && bom[0].partNumber=="B" && bom[0].quantity==7);
    auto copy=model.occurrences(); copy[0].quantity=99;
    assert(model.billOfMaterials()[0].quantity==7);
    assertThrown(new AssemblyModel([r,g,p,p]));
    auto missing=p; missing.parentId="absent";
    assertThrown(new AssemblyModel([r,missing]));
    auto cycle=g; cycle.parentId="p1";
    assertThrown(new AssemblyModel([r,cycle,p]));
    auto huge=g; huge.quantity=ulong.max;
    auto overflow=new AssemblyModel([r,huge,p]);
    assertThrown(overflow.billOfMaterials());
}
