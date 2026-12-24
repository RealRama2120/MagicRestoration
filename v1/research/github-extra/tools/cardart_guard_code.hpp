// Authored x86 address-check instrumentation; original displaced bytes are
// supplied privately at runtime, never embedded/distributed as game payload.
#pragma once
#include <cstdint>
#include <vector>
#include <stdexcept>
#include <cstring>
namespace cardart {
constexpr uint32_t boundary=248832, pointerOffset=249480, observedSpan=274104;
inline uint64_t roundUp(uint64_t n,uint64_t unit){return (n+unit-1)/unit*unit;}
struct Size {uint32_t stride,rows,required,provided,ceiling,margin;};
inline Size measure(int32_t w,int32_t h,int32_t sourceH,uint32_t page,uint32_t gran){
    if(w<=0||h<=0||sourceH<=0||w>4096||h>1024||sourceH>32767||!page||!gran
        ||(page&(page-1))||(gran&(gran-1))||gran%page)
        throw std::runtime_error("Case C: unsafe measured dimensions/allocation units");
    auto ceiling=roundUp(boundary+roundUp(observedSpan-boundary,gran),page);
    auto stride=roundUp(uint64_t(w)*3,4),rows=uint64_t(h>sourceH?h:sourceH);
    auto required=stride*rows,provided=roundUp(required,page)+page;
    if(required>0x7fffffff||provided>ceiling||ceiling>0x7fffffff)
        throw std::runtime_error("Case C: measured call exceeds fixed boundary-plus-margin");
    return {(uint32_t)stride,(uint32_t)rows,(uint32_t)required,(uint32_t)provided,
        (uint32_t)ceiling,(uint32_t)(ceiling-boundary)};
}
inline void word(std::vector<uint8_t>& b,uint32_t n){for(int i=0;i<4;++i)b.push_back((uint8_t)(n>>(i*8)));}
inline void jump(std::vector<uint8_t>& b,uint32_t codeBase,uint32_t target){
    b.push_back(0xe9);word(b,target-(codeBase+(uint32_t)b.size()+4));
}
struct GuardCode {std::vector<uint8_t> bytes;uint32_t failureOffset;};
// control: min at +0; end-offset for the store at +4; counter at +8.
inline GuardCode buildGuard(uint32_t base,uint32_t control,const std::vector<uint8_t>& displaced,uint32_t continuation){
    std::vector<uint8_t> b={0x9c,0x53,0x8b,0x1d};word(b,control); // pushfd, push ebx, mov ebx,[min]
    b.insert(b.end(),{0x39,0xd8,0x0f,0x82});auto lower=b.size();word(b,0); // cmp eax,ebx; jb failure
    b.insert(b.end(),{0x8b,0x1d});word(b,control+4);
    b.insert(b.end(),{0x39,0xd8,0x0f,0x83});auto upper=b.size();word(b,0); // jae failure
    b.insert(b.end(),{0xff,0x05});word(b,control+8); // inc counter (flags restored below)
    b.insert(b.end(),{0x5b,0x9d}); // original ebx/flags
    b.insert(b.end(),displaced.begin(),displaced.end());jump(b,base,continuation);
    uint32_t failure=(uint32_t)b.size();b.insert(b.end(),{0x5b,0x9d,0xcc,0xeb,0xfe});
    uint32_t d=failure-(uint32_t)(lower+4);std::memcpy(b.data()+lower,&d,4);
    d=failure-(uint32_t)(upper+4);std::memcpy(b.data()+upper,&d,4);
    return {b,failure+2}; // owned INT3 after flags/general registers restored
}
}
