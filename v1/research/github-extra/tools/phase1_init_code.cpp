// Our x86 cdecl integration replacements, never original game instructions.
#pragma once
namespace phase1_init {
constexpr DWORD duelsFlags=0x402800; // verified disc installer ownership mask
std::vector<BYTE> identityCode(){return {0x31,0xc0,0xc3};}
std::vector<BYTE> readerCode(){
    std::vector<BYTE> b={0x8b,0x44,0x24,0x04,0xc7,0x00};
    for(unsigned i=0;i<4;++i)b.push_back((BYTE)(duelsFlags>>(i*8)));
    b.insert(b.end(),{0x31,0xc0,0xc3});return b;
}
}
