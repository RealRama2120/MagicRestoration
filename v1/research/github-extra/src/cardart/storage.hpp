// Per-call storage under actual catalog ownership. Original API/module/caller
// admission is external; this component never infers unknown callers or sizes.
#pragma once
#include "handoff.hpp"
#include "store_guard.hpp"
#include <array>
#include <cstring>
namespace mtg_art {
struct StoreControl {DWORD minimum,exclusiveEnd,counter;};
static_assert(sizeof(StoreControl)==12,"Original x86 guard control ABI");
class Storage {
    Handoff& ownership;
    BYTE* reservation=nullptr;BYTE* origin=nullptr;StoreControl* controls=nullptr;
    DWORD page=0,granularity=0,ceiling=0,committed=0,height=0,caller=0;
    cardart::Size size{};Epoch current{};BYTE* consumer=nullptr;DWORD copyBytes=0;
    static void require(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
    void epoch(Epoch value)const{require(value.serial==current.serial&&value.thread==current.thread,"Storage epoch differs");}
    void redzone()const{for(DWORD i=size.required;i<size.provided;++i)require(origin[i]==0xa7,"Card-art redzone changed; hard failure");}
    static bool writable(const BYTE* pointer,DWORD bytes){
        uintptr_t at=(uintptr_t)pointer;uint64_t end=uint64_t(at)+bytes;if(!at||!bytes||end>0xffffffffULL)return false;
        while(at<end){MEMORY_BASIC_INFORMATION info{};if(!VirtualQuery((void*)at,&info,sizeof(info))||info.State!=MEM_COMMIT
            ||(info.Protect!=PAGE_READWRITE&&info.Protect!=PAGE_WRITECOPY)||uint64_t((uintptr_t)info.BaseAddress)+info.RegionSize<=at)return false;
            auto next=uint64_t((uintptr_t)info.BaseAddress)+info.RegionSize;at=(uintptr_t)(next<end?next:end);}
        return true;
    }
public:
    struct Backing {BYTE* reservation;StoreControl* controls;};
    static Backing reserve(){
        SYSTEM_INFO system{};GetSystemInfo(&system);auto measured=cardart::measure(324,282,232,system.dwPageSize,system.dwAllocationGranularity);
        require(system.dwPageSize==4096&&system.dwAllocationGranularity==65536&&measured.ceiling==315392&&measured.margin==66560,"Allocation units outside measured runtime policy");
        auto area=(BYTE*)VirtualAlloc(nullptr,measured.ceiling+2*system.dwPageSize,MEM_RESERVE,PAGE_NOACCESS);
        require(area!=nullptr,"Separated card-art reservation");
        auto records=(StoreControl*)VirtualAlloc(nullptr,system.dwPageSize,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);
        require(records!=nullptr,"Private RGB control page");return {area,records};
    }
    explicit Storage(Handoff& owner):Storage(owner,reserve()){}
    // Backing is prepared before DLL initialization by its external owner. This
    // constructor runs outside loader lock, before any scaler call is admitted.
    Storage(Handoff& owner,Backing backing):ownership(owner){
        static_assert(sizeof(void*)==4,"Original runtime storage address width");SYSTEM_INFO system{};GetSystemInfo(&system);page=system.dwPageSize;granularity=system.dwAllocationGranularity;
        auto measured=cardart::measure(324,282,232,page,granularity);ceiling=measured.ceiling;
        require(page==4096&&granularity==65536&&ceiling==315392&&measured.margin==66560,"Allocation units outside measured runtime policy");
        reservation=backing.reservation;controls=backing.controls;
        auto low=uint64_t((uintptr_t)reservation),high=low+ceiling+2*page,ctl=uint64_t((uintptr_t)controls);
        require(low&&ctl&&low%granularity==0&&ctl%granularity==0&&high<=0xffffffffULL&&ctl+page<=0xffffffffULL
            &&!(low<ctl+page&&high>ctl),"Bounded separated x86 backing allocations");
        MEMORY_BASIC_INFORMATION area{},records{};
        require(VirtualQuery(reservation,&area,sizeof(area))==sizeof(area)&&area.AllocationBase==reservation&&area.BaseAddress==reservation
            &&area.Type==MEM_PRIVATE&&area.State==MEM_RESERVE&&area.AllocationProtect==PAGE_NOACCESS&&area.RegionSize==ceiling+2*page,
            "Scratch backing is not the exact untouched private reservation");
        require(VirtualQuery(controls,&records,sizeof(records))==sizeof(records)&&records.AllocationBase==controls&&records.BaseAddress==controls
            &&records.Type==MEM_PRIVATE&&records.State==MEM_COMMIT&&records.Protect==PAGE_READWRITE&&records.AllocationProtect==PAGE_READWRITE&&records.RegionSize==page,
            "Control backing is not the exact private writable page");origin=reservation+page;
    }
    Storage(const Storage&)=delete;Storage& operator=(const Storage&)=delete;
    // Keep reservation AND hot guard controls through process exit, matching
    // the audit's retired-generation policy. Original unload/quiescence proof
    // must precede any future release implementation; no destructor frees them.
    ~Storage()=default;
    cardart::Size prepare(Epoch token,DWORD callerRva,int32_t width,int32_t requestedHeight,int32_t sourceWidth,int32_t sourceHeight,DWORD alignment=4){
        require((callerRva==0x364b||callerRva==0x3ea2||callerRva==0x44b0)&&sourceWidth>0&&sourceWidth<=32767&&alignment==4,"Unadmitted original scaler caller/header/alignment");
        auto next=cardart::measure(width,requestedHeight,sourceHeight,page,granularity);
        require(next.ceiling==ceiling&&next.margin==66560,"Measured margin must never grow");
        // Reject stale/unclosed ownership before any allocation reconfiguration.
        ownership.begin(token);current=token;
        if(committed)require(VirtualFree(origin,committed,MEM_DECOMMIT)!=FALSE,"Previous closed scratch decommit");
        require(VirtualAlloc(origin,next.provided,MEM_COMMIT,PAGE_READWRITE)==origin,"Exact per-call scratch commit");
        committed=next.provided;size=next;height=(DWORD)requestedHeight;caller=callerRva;consumer=nullptr;copyBytes=0;
        memset(origin+size.required,0xa7,size.provided-size.required);
        for(unsigned i=0;i<6;++i)controls[i]={(DWORD)(uintptr_t)origin,(DWORD)(uintptr_t)origin+size.required-i%3,0};
        return size;
    }
    BYTE* output()const{return origin;}
    StoreControl* control(unsigned index)const{require(index<6,"RGB control index");return controls+index;}
    DWORD provided()const{return committed;}
    DWORD reservedBytes()const{return ceiling+2*page;}
    BYTE* reservedBase()const{return reservation;}
    void produced(Epoch token,const BYTE* actual){
        epoch(token);ownership.produced(token);require(actual==origin,"Original scaler returned another storage pointer");redzone();
        uint64_t count=0;for(unsigned i=0;i<6;++i)count+=controls[i].counter;require(count>0,"No actual checked RGB stores observed");
    }
    void beginCopy(Epoch token,DWORD siteRva,BYTE* destination,const BYTE* source,DWORD bytes){
        epoch(token);ownership.copying(token);DWORD expected=caller==0x364b?0x36b1:caller==0x3ea2?0x3f08:0x4516;
        auto at=uint64_t((uintptr_t)destination),end=at+bytes,low=uint64_t((uintptr_t)reservation),high=low+ceiling+2*page;
        const auto controlLow=uint64_t((uintptr_t)controls),controlHigh=controlLow+page;
        require(siteRva==expected&&source==origin&&bytes==uint64_t(size.stride)*height&&bytes<=size.required&&end<=0xffffffffULL
            &&!(at<high&&end>low)&&!(at<controlHigh&&end>controlLow)&&writable(destination,bytes),"Original consumer source/span/destination contract differs");
        consumer=destination;copyBytes=bytes;
    }
    void copied(Epoch token){
        epoch(token);require(consumer&&copyBytes,"No original consumer pending");redzone();
        std::array<BYTE,65536> read{};for(DWORD at=0;at<copyBytes;){DWORD count=(copyBytes-at)<read.size()?copyBytes-at:(DWORD)read.size();SIZE_T got=0;
            require(ReadProcessMemory(GetCurrentProcess(),consumer+at,read.data(),count,&got)&&got==count&&!memcmp(read.data(),origin+at,count),"Original consumer copy differs or became unreadable");at+=count;}
        ownership.consumed(token);consumer=nullptr;copyBytes=0;
    }
};
}
