// Enumerated, exact-build image-loader correction. Opt-in diagnostics only.
// Four bytes of a protection immediate per matched loaded image; no API hook,
// paging-file allocation change, saved-file/registry write, or other repair.
#pragma once
namespace l6_pattern {
struct Spec {const wchar_t* name;const char* sha256;DWORD callRva,protectRva,iatRva;};
const Spec specs[]={
    {L"magic.exe","db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a",0x92f39,0x92f2f,0x541914},
    {L"deckdll.dll","3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2",0x30b24,0x30b1a,0x252894},
    {L"shandalar.exe","bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37",0x636d4,0x636ca,0x55b93c}
};
constexpr DWORD original=SEC_COMMIT,corrected=SEC_COMMIT|PAGE_READONLY;
template<class Harness> void install(Harness& t,const fs::path& path,DWORD base){
    for(const auto& spec:specs)if(lower(path.filename().wstring())==spec.name){
        if(!fs::equivalent(path,t.testProgram/spec.name)||digest(path)!=spec.sha256)
            throw std::runtime_error("L6 pattern requires exact test-copy module; no correction applied");
        DWORD call=base+spec.callRva,address=base+spec.protectRva;
        auto instruction=t.read(call,6);
        if(spec.protectRva!=spec.callRva-10 || t.read(address-1,1)[0]!=0x68 || t.u32(address)!=original ||
           instruction[0]!=0xff || instruction[1]!=0x15 || t.u32(call+2)!=base+spec.iatRva)
            throw std::runtime_error("L6 differs from enumerated character; stop without correcting it");
        // Exact file SHA locks the entire statically verified GENERIC_READ /
        // unnamed whole-file / FILE_MAP_READ / bitmap-header loader context.
        auto before=t.read(address-1,11);DWORD old=0;
        if(!VirtualProtectEx(t.process,(LPVOID)(uintptr_t)address,4,PAGE_EXECUTE_READWRITE,&old))
            throw std::runtime_error("L6 scoped immediate protection failed");
        SIZE_T written=0;DWORD value=corrected;
        BOOL ok=WriteProcessMemory(t.process,(LPVOID)(uintptr_t)address,&value,4,&written);
        DWORD ignored=0;BOOL restored=VirtualProtectEx(t.process,(LPVOID)(uintptr_t)address,4,old,&ignored);
        auto expected=before;memcpy(expected.data()+1,&value,4);
        if(!ok||written!=4||!restored||!FlushInstructionCache(t.process,(LPCVOID)(uintptr_t)address,4)||t.read(address-1,11)!=expected)
            throw std::runtime_error("L6 immediate correction/read-back failed; terminate test");
        ++t.patternInstalls;
        Record r;r.text("event","l6_pattern_immediate_correction");r.text("module",narrow(spec.name));r.text("module_sha256",spec.sha256);
        r.number("image_base",base);r.number("call_rva",spec.callRva);r.number("protection_rva",spec.protectRva);r.number("address",address);
        r.number("bytes",4);r.number("original_fl_protect",original);r.number("corrected_fl_protect",value);
        r.number("restored_page_protection",old);r.boolean("surrounding_bytes_unchanged",true);
        r.boolean("IAT_write",false);r.boolean("persistent_binary_write",false);r.boolean("registry_writes",false);t.emit(r);
    }
}
}
