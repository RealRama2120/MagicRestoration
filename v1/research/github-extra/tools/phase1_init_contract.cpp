// Narrow, opt-in developer experiment. Not an installer or distributable patcher.
// Only known test-copy processes, before execution of the replaced routines.
// No fabricated Windows identity, registry writes, blanket feature unlock,
// mapping/render/timing changes, or saved executable edits.
#pragma once
#include "phase1_init_code.cpp"
namespace phase1_init {
struct Spec {const wchar_t* name;const char* sha256;DWORD identityRva,readerRva;};
const Spec specs[]={
    {L"magic.exe","db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a",0x3c36b,0x3c6bc},
    {L"shandalar.exe","bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37",0x40a29,0x40d7a},
    {L"deckdll.dll","3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2",0x14119,0x1446a}
};
// Our x86 cdecl implementation: identity integration succeeds without machine
// data; read_flags(nonnull_out) returns the exact verified edition mask.
// Original contract also requires a nonnull output. Nonvolatile registers and
// caller stack are preserved; EAX/status and the documented output are changed.
template<class Harness> void replace(Harness& t,DWORD address,const std::vector<BYTE>& code,const char* label){
    auto original=t.read(address,3);
    if(original!=std::vector<BYTE>({0x55,0x8b,0xec}))throw std::runtime_error("expected original cdecl entry missing");
    DWORD old=0;if(!VirtualProtectEx(t.process,(LPVOID)(uintptr_t)address,code.size(),PAGE_EXECUTE_READWRITE,&old))throw std::runtime_error("scoped code protection failed");
    SIZE_T written=0;BOOL ok=WriteProcessMemory(t.process,(LPVOID)(uintptr_t)address,code.data(),code.size(),&written);
    DWORD ignored=0;BOOL restored=VirtualProtectEx(t.process,(LPVOID)(uintptr_t)address,code.size(),old,&ignored);
    if(!ok||written!=code.size()||!restored||!FlushInstructionCache(t.process,(LPCVOID)(uintptr_t)address,code.size())||t.read(address,code.size())!=code)
        throw std::runtime_error("scoped init replacement failed; terminate experiment");
    Record r;r.text("event","phase1_init_replacement");r.text("contract",label);r.number("address",address);r.number("bytes",code.size());r.number("restored_page_protection",old);
    r.number("verified_disc_flags",duelsFlags);r.boolean("registry_writes",false);r.boolean("persistent_binary_write",false);t.emit(r);
}
template<class Harness> void install(Harness& t,const fs::path& path,DWORD base){
    for(const auto& spec:specs)if(lower(path.filename().wstring())==spec.name){
        if(!fs::equivalent(path,t.testProgram/spec.name)||digest(path)!=spec.sha256)throw std::runtime_error("init contract requires exact local test-copy module");
        replace(t,base+spec.identityRva,identityCode(),"remove_obsolete_os_identity_dependency");
        replace(t,base+spec.readerRva,readerCode(),"verified_duels_edition_flags");
    }
}
}
