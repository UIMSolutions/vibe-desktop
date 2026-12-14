module app;
import vibe.webview : WebView;
import std.json : JSONValue;
import std.string : toStringz, fromStringz;
extern(C) nothrow @nogc {
    int sqlite3_open(const(char)*, void**);
    int sqlite3_close(void*);
    int sqlite3_exec(void*,const(char)*,void*,void*,char**);
    int sqlite3_prepare_v2(void*,const(char)*,int,void**,const(char)**);
    int sqlite3_bind_text(void*,int,const(char)*,int,void*);
    int sqlite3_step(void*);
    const(ubyte)* sqlite3_column_text(void*,int);
    int sqlite3_finalize(void*);
}
void check(int rc) { if(rc!=0) throw new Exception("SQLite operation failed"); }
void main() {
    void* db;
    auto rc=sqlite3_open("notes.sqlite3",&db);
    scope(exit) if(db) sqlite3_close(db);
    check(rc);
    check(sqlite3_exec(db,"CREATE TABLE IF NOT EXISTS note (id INTEGER PRIMARY KEY, body TEXT NOT NULL); INSERT OR IGNORE INTO note VALUES(1,'');",null,null,null));
    auto view=new WebView;
    scope(exit) view.close();
    view.title("SQLite notes");
    view.bind("loadNote",(JSONValue args){
        void* stmt;
        check(sqlite3_prepare_v2(db,"SELECT body FROM note WHERE id=1",-1,&stmt,null));
        scope(exit) sqlite3_finalize(stmt);
        if(sqlite3_step(stmt)!=100) throw new Exception("Note not found");
        auto value=sqlite3_column_text(stmt,0);
        return JSONValue(value ? (cast(const(char)*)value).fromStringz.idup : "");
    });
    view.bind("saveNote",(JSONValue args){
        auto text=args.array[0].str;
        if(text.length>65536) throw new Exception("Note too large");
        void* stmt;
        check(sqlite3_prepare_v2(db,"UPDATE note SET body=? WHERE id=1",-1,&stmt,null));
        scope(exit) sqlite3_finalize(stmt);
        auto z=text.toStringz;
        check(sqlite3_bind_text(stmt,1,z,cast(int)text.length,null));
        auto step=sqlite3_step(stmt);
        // Keep the bound buffer alive until SQLite has consumed it.
        if(step!=101) throw new Exception("Save failed");
        return JSONValue(true);
    });
    view.html(import("index.html")); view.run();
}
