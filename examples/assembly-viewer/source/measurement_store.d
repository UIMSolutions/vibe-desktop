module measurement_store;

import vibe.webview.graphics.measurement_registry;
import std.json : parseJSON;
import std.string : toStringz;
import std.exception : enforce;

private extern(C) nothrow @nogc {
    int sqlite3_open(const(char)*,void**);
    int sqlite3_close(void*);
    int sqlite3_exec(void*,const(char)*,void*,void*,char**);
    int sqlite3_prepare_v2(void*,const(char)*,int,void**,const(char)**);
    int sqlite3_bind_text(void*,int,const(char)*,int,void*);
    int sqlite3_step(void*);
    const(ubyte)* sqlite3_column_text(void*,int);
    int sqlite3_column_bytes(void*,int);
    int sqlite3_finalize(void*);
}
private void check(int rc) { enforce(rc==0,"SQLite measurement store failure"); }

/// Each operation owns its connection; no database handles survive the call.
final class MeasurementStore {
    private string path;
    private string assemblyId;
    this(string path, string assemblyId) {
        this.path=path;
        this.assemblyId=assemblyId;
        auto db=open();
        scope(exit) sqlite3_close(db);
        check(sqlite3_exec(db,"CREATE TABLE IF NOT EXISTS measurement_protocol(assembly_id TEXT PRIMARY KEY, payload TEXT NOT NULL);",null,null,null));
    }
    private void* open() {
        void* db;
        auto rc=sqlite3_open(path.toStringz,&db);
        if(rc!=0){if(db)sqlite3_close(db);check(rc);}
        return db;
    }
    private static void* prepare(void* db,string sql) {
        void* stmt;
        check(sqlite3_prepare_v2(db,sql.toStringz,-1,&stmt,null));
        return stmt;
    }
    private static void bind(void* stmt,int i,string value) {
        enforce(value.length<=8*1024*1024,"Protocol too large");
        check(sqlite3_bind_text(stmt,i,value.toStringz,cast(int)value.length,cast(void*)(-1)));
    }
    MeasurementRegistry load() {
        auto db=open(); scope(exit) sqlite3_close(db);
        auto stmt=prepare(db,"SELECT payload FROM measurement_protocol WHERE assembly_id=?");
        scope(exit) sqlite3_finalize(stmt);
        bind(stmt,1,assemblyId);
        auto rc=sqlite3_step(stmt);
        if(rc==101)return new MeasurementRegistry(assemblyId);
        enforce(rc==100,"SQLite measurement read failed");
        auto length=sqlite3_column_bytes(stmt,0);
        enforce(length>0 && length<=8*1024*1024,"Invalid stored protocol size");
        auto ptr=sqlite3_column_text(stmt,0);
        enforce(ptr !is null,"Missing protocol");
        auto payload=(cast(const(char)*)ptr)[0..length].idup;
        return MeasurementRegistry.restore(assemblyId,parseJSON(payload));
    }
    void save(MeasurementRegistry registry) {
        auto protocol=registry.protocol();
        enforce(protocol["assemblyId"].str==assemblyId,"Assembly mismatch");
        auto payload=protocol.toString();
        auto db=open(); scope(exit) sqlite3_close(db);
        auto stmt=prepare(db,"INSERT INTO measurement_protocol(assembly_id,payload) VALUES(?,?) ON CONFLICT(assembly_id) DO UPDATE SET payload=excluded.payload");
        scope(exit) sqlite3_finalize(stmt);
        bind(stmt,1,assemblyId); bind(stmt,2,payload);
        enforce(sqlite3_step(stmt)==101,"SQLite measurement write failed");
    }
}

unittest {
    import std.file : tempDir, mkdir, rmdirRecurse;
    import std.path : buildPath;
    import std.uuid : randomUUID;
    import std.conv : to;
    auto dir=buildPath(tempDir(),"vibe-measurements-" ~ randomUUID().to!string);
    mkdir(dir);
    scope(exit) rmdirRecurse(dir);
    auto path=buildPath(dir,"measurements.sqlite");
    auto store=new MeasurementStore(path,"ASM");
    auto registry=store.load();
    auto a=MeasurementAnchor("A",[0.0,0,0],[0.0,0,0]);
    auto b=MeasurementAnchor("B",[0.0,0,0],[3.0,4,0]);
    auto id=registry.add("Gap",MeasurementKind.distance,[a,b],10,0);
    store.save(registry);
    auto reopened=(new MeasurementStore(path,"ASM")).load();
    assert(reopened.list()[0].id==id && reopened.list()[0].value==50);
    assert(reopened.remove(id)); store.save(reopened);
    auto empty=store.load();
    assert(empty.list().length==0);
    assert(empty.add("Next",MeasurementKind.distance,[a,b],1,0)>id);
    assert((new MeasurementStore(path,"OTHER")).load().list().length==0);
}
