module vibe.webview.graphics.models;

import std.exception : enforce;
import std.digest.sha : sha256Of;
import vibe.webview.graphics.assembly;

struct ModelResource {
    string id;
    immutable(ubyte)[] bytes;
    ubyte[32] digest;
}

private uint little32(const(ubyte)[] b, size_t i) {
    return cast(uint)b[i] | (cast(uint)b[i+1]<<8) |
           (cast(uint)b[i+2]<<16) | (cast(uint)b[i+3]<<24);
}

/// Container framing only; not a full glTF schema or geometry validator.
bool validGlbContainer(const(ubyte)[] bytes) {
    if (bytes.length < 20 || bytes.length > 32*1024*1024) return false;
    if (little32(bytes,0)!=0x46546c67 || little32(bytes,4)!=2 ||
        little32(bytes,8)!=bytes.length) return false;
    size_t pos=12;
    bool first=true, binary=false;
    while (pos < bytes.length) {
        if (bytes.length-pos < 8) return false;
        auto length=little32(bytes,pos), kind=little32(bytes,pos+4);
        pos+=8;
        if (length%4 || length>bytes.length-pos) return false;
        if (first) {
            if (kind!=0x4e4f534a || !length) return false;
            first=false;
        } else {
            if (kind!=0x004e4942 || binary) return false;
            binary=true;
        }
        pos+=length;
    }
    return !first;
}

final class ModelRegistry {
    private ModelResource[string] entries;
    private size_t totalBytes;
    private bool sealed;
    void add(string id, const(ubyte)[] bytes) {
        enforce(!sealed, "Model registry sealed");
        enforce(id.length && id.length<=80 && (id in entries) is null, "Invalid or duplicate model ID");
        foreach(c; id)
            enforce((c>='a'&&c<='z')||(c>='A'&&c<='Z')||
                    (c>='0'&&c<='9')||c=='-'||c=='_', "Invalid model ID");
        enforce(validGlbContainer(bytes), "Invalid GLB container");
        enforce(bytes.length<=128*1024*1024-totalBytes, "Model registry size exceeded");
        auto data=bytes.idup;
        entries[id]=ModelResource(id,data,sha256Of(data));
        totalBytes+=data.length;
    }
    void seal() { sealed=true; }
    ModelResource lookup(string id) {
        auto entry=id in entries;
        enforce(entry !is null, "Unknown model resource");
        return *entry;
    }
    void validateReferences(AssemblyModel model) {
        enforce(model !is null, "Assembly model required");
        foreach(node; model.occurrences())
            if(node.modelResource.length) lookup(node.modelResource);
    }
}

unittest {
    import std.exception : assertThrown;
    ubyte[] sample=[0x67,0x6c,0x54,0x46,2,0,0,0,24,0,0,0,
                    4,0,0,0,0x4a,0x53,0x4f,0x4e,0x7b,0x7d,0x20,0x20];
    assert(validGlbContainer(sample));
    auto registry=new ModelRegistry;
    registry.add("sample",sample);
    sample[0]=0;
    assert(registry.lookup("sample").bytes[0]==0x67);
    assert(!validGlbContainer(sample));
    assertThrown(registry.lookup("missing"));
    AssemblyNode n; n.id="a"; n.name="Part"; n.partNumber="P"; n.modelResource="sample";
    registry.validateReferences(new AssemblyModel([n]));
    n.modelResource="missing";
    assertThrown(registry.validateReferences(new AssemblyModel([n])));
    registry.seal();
    assertThrown(registry.add("other",sample));
}
