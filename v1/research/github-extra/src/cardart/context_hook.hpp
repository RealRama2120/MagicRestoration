// Exact two card-art instruction shapes only, not a general detour relocator.
// Observer must be owned, nonthrowing across this boundary and fail-closed.
// It receives const frame/FX data and must not mutate the saved context.
#pragma once
#include "../../tools/cardart_guard_code.hpp"
namespace mtg_art {
struct Frame {uint32_t edi,esi,ebp,esp,ebx,edx,ecx,eax,flags;};
static_assert(sizeof(Frame)==36,"PUSHFD/PUSHAD x86 snapshot");
// frame.esp is the PUSHAD pre-save value, after PUSHFD. Actual incoming ESP is
// frame.esp+4; the original scaler caller return is at that incoming address.
inline std::vector<uint8_t> contextHook(uint32_t base,uint32_t observer,uint32_t kind,const std::vector<uint8_t>& displaced,uint32_t continuation){
    if(!base||uint64_t(base)+256>0xffffffffULL||!observer||!continuation||(kind!=1&&kind!=2))throw std::runtime_error("Card-art context-hook bounds");
    bool entry=kind==1&&displaced.size()==8&&displaced[0]==0x55&&displaced[1]==0x8b&&displaced[2]==0xec&&displaced[3]==0xb8;
    bool returned=kind==2&&displaced.size()==6&&displaced[0]==0x8b&&displaced[1]==0x85;
    if(!entry&&!returned)throw std::runtime_error("Unadmitted displaced context-hook instructions");
    std::vector<uint8_t> b={0x9c,0x60,0x8b,0xdc,0x81,0xec,0x20,0x02,0,0,0x83,0xe4,0xf0,0xfc,
        0x8b,0xfc,0x33,0xc0,0xb9,0x80,0,0,0,0xf3,0xab,0x0f,0xae,0x04,0x24,
        0x64,0x8b,0x35,0x34,0,0,0,0x8b,0xd4};
    // Aligned zeroed FXSAVE, original LastError in callee-saved ESI. The saved
    // EBX frame and ESI must survive the ordinary x86 cdecl callback ABI.
    b.push_back(0x68);cardart::word(b,kind);b.push_back(0x56);
    b.insert(b.end(),{0x64,0xff,0x35,0,0,0,0,0x52,0x53,0xb8});cardart::word(b,observer);
    b.insert(b.end(),{0xff,0xd0,0x83,0xc4,0x14,0x64,0x89,0x35,0x34,0,0,0,
        0x0f,0xae,0x0c,0x24,0x8b,0xe3,0x61,0x9d});
    b.insert(b.end(),displaced.begin(),displaced.end());cardart::jump(b,base,continuation);
    if(b.size()>256)throw std::runtime_error("Context-hook code block exceeded");return b;
}
}
