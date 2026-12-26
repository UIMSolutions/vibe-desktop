#include "pdf_download_policy.hpp"
#include <cassert>
int main() {
    using namespace vibe_pdf_download;
    const std::string origin = "http://127.0.0.1:18793";
    const std::string uuid = "12345678-1234-ABCD-9876-1234567890ab";
    assert(local_blob(("blob:"+origin+"/"+uuid).c_str(),origin));
    for (const auto& invalid : {
        std::string("blob:null/")+uuid,
        std::string("blob:http://127.0.0.1:187930/")+uuid,
        std::string("blob:http://127.0.0.1:18793@evil.example/")+uuid,
        std::string("blob:https://evil.example/")+uuid,
        origin+"/"+uuid,
        std::string("blob:")+origin+"/"+uuid+"?x",
        std::string("blob:")+origin+"/../"+uuid,
        std::string("blob:")+origin+"/not-a-uuid",
        std::string("data:application/pdf;base64,JVBERg==")})
        assert(!local_blob(invalid.c_str(),origin));
    assert(!local_blob(nullptr,origin));
    assert(pdf_response("application/pdf",1));
    assert(pdf_response("application/pdf",max_bytes));
    assert(!pdf_response("application/pdf",0));
    assert(!pdf_response("application/pdf",max_bytes+1));
    assert(!pdf_response("text/html",100));
    assert(!pdf_response(nullptr,100));
}
