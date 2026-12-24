// Runtime form of the proved RGB-store guard. Bounds and the exact displaced
// instruction contract must be supplied by the admitted storage/module owner.
// Failure transfers to an owned nonreturning endpoint, never a debugger trap.
#pragma once
#include "../../tools/cardart_guard_code.hpp"
namespace mtg_art {
struct StoreGuard {std::vector<uint8_t> bytes;uint32_t failureJump;};
inline StoreGuard storeGuard(uint32_t base,uint32_t control,const std::vector<uint8_t>& displaced,uint32_t continuation,uint32_t fatal){
    if(!base||uint64_t(base)+128>0xffffffffULL||!control||(control&3)||uint64_t(control)+12>0xffffffffULL
        ||!continuation||!fatal||displaced.empty()||displaced.size()>32)
        throw std::runtime_error("Invalid runtime store-guard construction");
    auto original=cardart::buildGuard(base,control,displaced,continuation);
    if(original.failureOffset<2||original.failureOffset+3!=original.bytes.size()
        ||original.bytes[original.failureOffset-2]!=0x5b||original.bytes[original.failureOffset-1]!=0x9d
        ||original.bytes[original.failureOffset]!=0xcc)
        throw std::runtime_error("Audit/runtime guard prefix contract differs");
    original.bytes.resize(original.failureOffset);cardart::jump(original.bytes,base,fatal);
    if(original.bytes.size()>128)throw std::runtime_error("Runtime store guard exceeds verified block");
    return {std::move(original.bytes),original.failureOffset};
}
}
