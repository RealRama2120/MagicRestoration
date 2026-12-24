// Per-generation catalog ownership component. The integration must bind the
// verified original critical section and all actual producer/copy routes.
// This component never changes the lock, copies pixels or sizes allocations.
#pragma once
#include <windows.h>
#include <atomic>
#include <cstdint>
#include <limits>
#include <stdexcept>
namespace mtg_art {
struct Epoch {uint64_t serial;DWORD thread;};
class Handoff {
    enum class State {released,held,producing,output,copying,consumed};
    CRITICAL_SECTION* const catalog;
    State state=State::released;uint64_t serial=0;DWORD thread=0;
    std::atomic<uint64_t> observedRelease{0};
    static void require(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
    void own()const{require((DWORD)(uintptr_t)catalog->OwningThread==GetCurrentThreadId()&&catalog->RecursionCount==1,"Catalog must be actually owned without recursion");}
    void epoch(Epoch value)const{own();require(value.serial==serial&&value.thread==thread&&thread==GetCurrentThreadId(),"Stale or foreign catalog epoch");}
    void transition(Epoch value,State from,State to){epoch(value);require(state==from,"Unclosed or out-of-order card-art stage");state=to;}
public:
#ifdef MTG_ART_HANDOFF_TEST
    void (*afterNativeLeave)(Epoch)=nullptr; // Authored scheduling control only.
#endif
    explicit Handoff(CRITICAL_SECTION* exact):catalog(exact){require(exact!=nullptr,"Verified catalog pointer required");}
    Handoff(const Handoff&)=delete;Handoff& operator=(const Handoff&)=delete;
    Epoch enter(){
        // A real new acquisition is the admission event. A delayed observer of
        // the previous Leave cannot delay or authorize it. Recursion is refused.
        EnterCriticalSection(catalog);DWORD error=GetLastError();own();
        require(state==State::released&&serial!=(std::numeric_limits<uint64_t>::max)(),"Previous catalog consumer still open or epoch overflow");
        thread=GetCurrentThreadId();++serial;state=State::held;Epoch result{serial,thread};SetLastError(error);return result;
    }
    void begin(Epoch value){transition(value,State::held,State::producing);}
    void produced(Epoch value){transition(value,State::producing,State::output);}
    void copying(Epoch value){transition(value,State::output,State::copying);}
    // Caller must establish the separately verified original copy's exact
    // source/span/destination/byte identity before signaling completion.
    void consumed(Epoch value){transition(value,State::copying,State::consumed);}
    void leave(Epoch value){
        DWORD incoming=GetLastError();epoch(value);
        require(state==State::held||state==State::consumed,"Catalog release before consumer closure");
        // Publish closure while still holding the ORIGINAL mutex. Another
        // thread cannot enter until the actual native Leave below. Same-thread
        // reacquisition without Leave has recursion2 and cannot be admitted.
        state=State::released;SetLastError(incoming);LeaveCriticalSection(catalog);DWORD error=GetLastError();
#ifdef MTG_ART_HANDOFF_TEST
        if(afterNativeLeave)afterNativeLeave(value);
#endif
        // Observation only, never the reuse gate. A late old return cannot
        // overwrite a newer epoch or regress the observation counter.
        auto seen=observedRelease.load(std::memory_order_acquire);
        while(seen<value.serial&&!observedRelease.compare_exchange_weak(seen,value.serial,std::memory_order_release,std::memory_order_acquire)){}
        SetLastError(error);
    }
    uint64_t lastObservedRelease()const{return observedRelease.load(std::memory_order_acquire);}
};
}
