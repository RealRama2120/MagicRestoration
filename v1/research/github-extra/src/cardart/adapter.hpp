// Bridge for an already admitted, initialized, lifetime-held original module.
// Construction is outside loader lock. No module discovery or game admission.
#pragma once
#include "storage.hpp"
#include "context_hook.hpp"
namespace mtg_art {
class Adapter {
public:
    using Copy=void* (__cdecl*)(void*,const void*,size_t);
private:
    const DWORD base;CRITICAL_SECTION* const catalog;Copy const originalCopy;
    Handoff handoff;Storage scratch;Epoch token{};bool active=false;
    static constexpr uint32_t retiredBit=0x80000000u;
    std::atomic<uint32_t> admission{0}; // One atomic gate: retired bit or active method count.
    static void require(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
    class Call {
        Adapter& owner;
    public:
        explicit Call(Adapter& value):owner(value){
            auto seen=owner.admission.load(std::memory_order_acquire);
            for(;;){require(!(seen&retiredBit)&&seen<retiredBit-1,"Adapter call after retirement or count overflow");
                if(owner.admission.compare_exchange_weak(seen,seen+1,std::memory_order_acq_rel,std::memory_order_acquire))break;}
        }
        Call(const Call&)=delete;Call& operator=(const Call&)=delete;
        ~Call(){owner.admission.fetch_sub(1,std::memory_order_release);}
    };
    DWORD relative(DWORD at)const{require(at>=base&&uint64_t(at)<uint64_t(base)+0x128000,"Callback return outside admitted module");return at-base;}
    static void read(DWORD at,void* out,DWORD bytes){SIZE_T got=0;require(at&&bytes&&uint64_t(at)+bytes<=0xffffffffULL
        &&ReadProcessMemory(GetCurrentProcess(),(void*)(uintptr_t)at,out,bytes,&got)&&got==bytes,"Original callback input became unreadable");}
    static DWORD word(DWORD at){DWORD value=0;read(at,&value,4);return value;}
    void owned()const{require((DWORD)(uintptr_t)catalog->OwningThread==GetCurrentThreadId()&&catalog->RecursionCount==1,"Original catalog not exclusively owned by callback");
        require(active&&token.thread==GetCurrentThreadId(),"No current original catalog epoch");}
public:
    Adapter(DWORD originalBase,CRITICAL_SECTION* initialized,Copy copy):Adapter(originalBase,initialized,copy,Storage::reserve()){}
    Adapter(DWORD originalBase,CRITICAL_SECTION* initialized,Copy copy,Storage::Backing backing):base(originalBase),catalog(initialized),originalCopy(copy),handoff(initialized),scratch(handoff,backing){
        static_assert(sizeof(void*)==4,"Original card-art ABI");
        require(base&&!(base%65536)&&uint64_t(base)+0x128000<=0xffffffffULL&&initialized==(CRITICAL_SECTION*)(uintptr_t)(base+0x1221d0)
            &&(DWORD)(uintptr_t)copy==base+0xb7d0,"Exact already-owned original module addresses");
    }
    Adapter(const Adapter&)=delete;Adapter& operator=(const Adapter&)=delete;
    DWORD moduleBase()const noexcept{return base;}
#ifdef MTG_ART_HANDOFF_TEST
    void testAfterNativeLeave(void (*callback)(Epoch)){handoff.afterNativeLeave=callback;}
#endif
    Storage& storage(){return scratch;} // Owner supplies exact bounds to emitted guards.
    void enter(CRITICAL_SECTION* argument,DWORD returnAddress){
        Call live(*this);require(argument==catalog&&relative(returnAddress)==0x690d,"Unadmitted catalog acquisition call");
        auto next=handoff.enter();DWORD error=GetLastError();require(!active,"Previous original consumer active after actual acquisition");token=next;active=true;SetLastError(error);
    }
    void leave(CRITICAL_SECTION* argument,DWORD returnAddress){
        Call live(*this);DWORD error=GetLastError();auto r=relative(returnAddress);require(argument==catalog&&(r==0x6ae0||r==0x6b84||r==0x6ba0||r==0x6bc5),"Unadmitted catalog release call");owned();
        auto previous=token;active=false;SetLastError(error);handoff.leave(previous);
    }
    void observe(DWORD kind,const Frame& frame){
        Call live(*this);owned();
        if(kind==1){require(frame.esp<=0xffffffe7,"Original stack arguments do not wrap");DWORD args[5]{};read(frame.esp+4,args,sizeof(args));
            require(args[1]==0&&args[2]&&args[2]<=0xffffffdb,"Original null output and bounded nonnull source header required");
            auto caller=relative(args[0]);DWORD width=word(args[2]+0x1c),height=word(args[2]+0x20);
            scratch.prepare(token,caller,(int32_t)args[3],(int32_t)args[4],(int32_t)width,(int32_t)height,word(base+0x1e0e0));
        }else if(kind==2){require(frame.ebp>=0x5050,"Original output local does not underflow");scratch.produced(token,(BYTE*)(uintptr_t)word(frame.ebp-0x5050));}
        else throw std::runtime_error("Unadmitted card-art callback kind");
    }
    void* copy(void* destination,const void* source,size_t bytes,DWORD returnAddress){
        Call live(*this);DWORD incoming=GetLastError();owned();auto r=relative(returnAddress);require(r>=5&&bytes<=0xffffffffULL,"Original copy return/span bounds");
        scratch.beginCopy(token,r-5,(BYTE*)destination,(const BYTE*)source,(DWORD)bytes);
        SetLastError(incoming);void* result=originalCopy(destination,source,bytes);DWORD error=GetLastError();
        scratch.copied(token);SetLastError(error);return result;
    }
    void retire(){
        // Atomically exclude new accepted methods and require all old methods,
        // including post-native-unlock bookkeeping, to have completed first.
        uint32_t expected=0;require(admission.compare_exchange_strong(expected,retiredBit,std::memory_order_acq_rel,std::memory_order_acquire),
            "Cannot retire an adapter with in-flight calls or prior retirement");
        require(!active&&!catalog->OwningThread&&catalog->RecursionCount==0,"Cannot retire live catalog ownership");
        // If the final ownership check fails, admission stays closed. Product
        // integration must fail-stop, never roll the gate back and continue.
    }
};
}
