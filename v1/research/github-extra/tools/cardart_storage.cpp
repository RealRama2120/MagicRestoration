// Opt-in Option B output separation plus explicitly disclosed verification.
// Exact original pixel arithmetic executes unchanged. No saved game edits.
#pragma once
#include "cardart_guard_code.hpp"
namespace cardart {
struct Runtime {
    DWORD base=0,reserved=0,origin=0,committed=0,control=0,code=0;
    DWORD page=0,gran=0,ceiling=0,activeTid=0,callId=0,pendingTid=0,pendingTrap=0;
    DWORD width=0,height=0,sourceW=0,sourceH=0;Size size{};
    bool repair=false,active=false,characterize=false,verifiedHandoff=false;
    DWORD copyTid=0,copySource=0,copyDest=0,copyBytes=0;
    DWORD callerRva=0,releasedCall=0;
    bool copyPending=false,copyComplete=false;
    unsigned long long returnedAt=0,copiedAt=0;
    std::map<DWORD,BYTE> traps;
    std::map<DWORD,unsigned> failures;
    struct Store {DWORD rva,bytes,offset;};
    static constexpr Store stores[6]={{0x8383,8,0},{0x83c0,9,1},{0x83fe,7,2},
        {0x85d0,8,0},{0x8614,9,1},{0x8659,8,2}};
    template<class T>void write(T& t,DWORD at,const void* p,size_t count){
        SIZE_T n=0;if(!WriteProcessMemory(t.process,(LPVOID)(uintptr_t)at,p,count,&n)||n!=count)
            throw std::runtime_error("Card-art process-memory write failed");
        auto back=t.read(at,count);if(memcmp(back.data(),p,count))throw std::runtime_error("Card-art write readback differs");
    }
    template<class T>void codeWrite(T& t,DWORD at,const void* p,size_t count){
        DWORD old=0,unused=0;if(!VirtualProtectEx(t.process,(LPVOID)(uintptr_t)at,count,PAGE_EXECUTE_READWRITE,&old))
            throw std::runtime_error("Card-art temporary code protection failed");
        write(t,at,p,count);
        if(!VirtualProtectEx(t.process,(LPVOID)(uintptr_t)at,count,old,&unused)
            ||!FlushInstructionCache(t.process,(LPCVOID)(uintptr_t)at,count))
            throw std::runtime_error("Card-art code protection/cache restore failed");
    }
    template<class T>DWORD allocate(T& t,DWORD bytes,DWORD kind,DWORD protection){
        auto p=VirtualAllocEx(t.process,nullptr,bytes,kind,protection);
        if(!p||(uintptr_t)p>0xffffffff)throw std::runtime_error("Case C: bounded WOW64 allocation failed");
        return (DWORD)(uintptr_t)p;
    }
    template<class T>void install(T& t,DWORD at,bool corrected){
        if(base)throw std::runtime_error("Case C: unexpected card-art load generation");
        if(digest(t.testProgram/L"cardartlib.dll")!="fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a")
            throw std::runtime_error("Exact original card-art required");
        base=at;repair=corrected;verifiedHandoff=t.mode=="cardart-thread-verified"||t.mode=="cardart-audit-verified"||t.mode=="save-handler-probe"||t.mode=="campaign-admission"||t.mode=="campaign-audit"||t.mode=="deck-admission";
        characterize=t.mode=="cardart-thread-characterize"||verifiedHandoff;
        SYSTEM_INFO host{};GetSystemInfo(&host);page=host.dwPageSize;gran=host.dwAllocationGranularity;
        ceiling=measure(324,282,232,page,gran).ceiling;
        if(t.read(base+0x807f,1)[0]!=0x55||t.read(base+0x8796,1)[0]!=0x8b)
            throw std::runtime_error("Card-art entry/return checkpoint differs");
        traps[base+0x807f]=0x55;traps[base+0x8796]=0x8b;
        if(characterize){
            // Observer-only one-byte checkpoints. Restore/reexecute/rearm the
            // exact original instruction; no consumer or repair change.
            const std::pair<DWORD,BYTE> checkpoints[]={{0x690e,0x8d},{0x6bc0,0xff},{0x6bc6,0x83},
                {0x36b1,0xe8},{0x36b6,0x83},{0x3f08,0xe8},{0x3f0d,0x83},{0x4516,0xe8},{0x451b,0x83}};
            for(const auto& p:checkpoints){
                if(t.read(base+p.first,1)[0]!=p.second)throw std::runtime_error("Consumer observation checkpoint differs");
                traps[base+p.first]=p.second;
            }
        }
        if(repair){
            reserved=allocate(t,ceiling+2*page,MEM_RESERVE,PAGE_NOACCESS);origin=reserved+page;
            if(uint64_t(reserved)+ceiling+2*page>0xffffffff)throw std::runtime_error("Case C: output reservation wraps x86 space");
            control=allocate(t,page,MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE);
            code=allocate(t,page,MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE);
            for(unsigned i=0;i<6;++i){
                const auto& s=stores[i];auto original=t.read(base+s.rva,s.bytes);
                const BYTE expectedSecond[]={0x08,0x48,0x48,0x10,0x50,0x50};
                if(original[0]!=0x88||original[1]!=expectedSecond[i]||(s.offset&&original[2]!=s.offset))
                    throw std::runtime_error("RGB store contract differs");
                DWORD next=base+s.rva+s.bytes;std::vector<BYTE> displaced=original;
                if(i==5){
                    if(original[3]!=0xe9)throw std::runtime_error("RGB final branch differs");
                    int32_t rel=0;memcpy(&rel,original.data()+4,4);next+=rel;
                    if(next!=base+0x853d)throw std::runtime_error("RGB original loop target differs");
                    displaced.resize(3);
                }
                DWORD location=code+i*128;auto guard=buildGuard(location,control+i*12,displaced,next);
                if(guard.bytes.size()>128)throw std::runtime_error("Bounded guard block overflow");
                write(t,location,guard.bytes.data(),guard.bytes.size());failures[location+guard.failureOffset]=i;
                std::vector<BYTE> detour;jump(detour,base+s.rva,location);detour.resize(s.bytes,0x90);
                codeWrite(t,base+s.rva,detour.data(),detour.size());
                Record r;r.text("event","cardart_output_store_guard");r.number("site_rva",s.rva);
                r.number("original_bytes_displaced",s.bytes);r.number("store_offset",s.offset);
                r.number("guard",location);r.number("failure_trap",location+guard.failureOffset);
                r.number("original_continuation",next);r.boolean("pixel_math_changed",false);t.emit(r);
            }
            DWORD old=0;if(!VirtualProtectEx(t.process,(LPVOID)(uintptr_t)code,page,PAGE_EXECUTE_READ,&old)
                ||!FlushInstructionCache(t.process,(LPCVOID)(uintptr_t)code,page))
                throw std::runtime_error("Guard RX protection failed");
        }
        BYTE trap=0xcc;for(const auto& a:traps)codeWrite(t,a.first,&trap,1);
        Record r;r.text("event","cardart_option_b_instrumentation");r.number("module_base",base);
        r.boolean("repair_enabled",repair);r.number("page_bytes",page);r.number("granularity_bytes",gran);
        r.number("measured_boundary",boundary);r.number("transform_offset",pointerOffset);
        r.number("fixed_ceiling_bytes",ceiling);r.number("fixed_margin_bytes",ceiling-boundary);
        r.number("reserved",reserved);r.number("output_origin",origin);
        r.boolean("declared_capacity_known",false);r.boolean("full_runtime_coverage_proven",false);
        r.boolean("catalog_staging_redirected",false);r.boolean("persistent_binary_write",false);t.emit(r);
    }
    template<class T>void retire(T& t,DWORD unloaded){
        if(!base||base!=unloaded)return;
        if(active||pendingTid)throw std::runtime_error("Case C: active scaler/checkpoint at DLL unload");
        Record r;r.text("event","cardart_observer_generation_retired");r.number("module_base",base);
        r.number("completed_calls",callId);r.number("reserved",reserved);r.number("control",control);r.number("code",code);
        // No guessed consumer lifetime: leave all private allocations valid until
        // process exit. Only stale debugger ownership/bookkeeping is retired.
        r.boolean("private_allocations_retained_until_process_exit",true);r.boolean("remote_memory_freed",false);t.emit(r);
        *this=Runtime{};
    }
    template<class T>void lockSnapshot(T& t,Record& r){
        // WOW64 RTL_CRITICAL_SECTION layout, independently checked against SDK.
        DWORD at=base+0x1221d0;r.number("catalog_lock",at);
        r.number("catalog_lock_count_raw",t.u32(at+4));
        r.number("catalog_recursion_count",t.u32(at+8));
        r.number("catalog_owner_tid",t.u32(at+12));
    }
    template<class T>void observe(T& t,DWORD tid,DWORD rva,const WOW64_CONTEXT& c){
        Record r;r.text("event","cardart_consumer_checkpoint");r.number("thread_id",tid);
        r.number("site_rva",rva);r.number("call_id",callId);r.number("scaler_thread_id",activeTid);
        r.boolean("scaler_active",active);lockSnapshot(t,r);
        if(rva==0x36b1||rva==0x3f08||rva==0x4516){
            DWORD expected=callerRva==0x364b?0x36b1:callerRva==0x3ea2?0x3f08:callerRva==0x44b0?0x4516:0;
            copyTid=tid;copyDest=t.u32(c.Esp);copySource=t.u32(c.Esp+4);copyBytes=t.u32(c.Esp+8);
            if(verifiedHandoff&&(active||copyPending||tid!=activeTid||rva!=expected||copySource!=origin
                ||copyBytes!=uint64_t(size.stride)*height||uint64_t(copyDest)+copyBytes>0xffffffff
                ||(uint64_t(copyDest)<uint64_t(reserved)+ceiling+2*page&&uint64_t(copyDest)+copyBytes>reserved)
                ||t.u32(base+0x1221dc)!=tid||t.u32(base+0x1221d8)!=1))
                throw std::runtime_error("Case C: bitmap copy lifetime/ownership contract differs");
            copyPending=true;copyComplete=false;r.text("stage","copy_begin");
            r.number("source",copySource);r.number("destination",copyDest);r.number("bytes",copyBytes);
            r.number("modeled_workspace_bytes",size.required);r.number("final_image_bytes",uint64_t(size.stride)*height);
            r.boolean("source_is_provided_storage",copySource==origin);
        }else if(rva==0x36b6||rva==0x3f0d||rva==0x451b){
            r.text("stage","copy_return");r.boolean("matching_copy_pending",copyPending&&copyTid==tid);
            bool equal=copyPending&&copyTid==tid&&copySource==origin&&copyBytes<=size.required;
            if(equal)for(DWORD n=0;n<copyBytes;n+=65536){
                size_t count=std::min<DWORD>(65536,copyBytes-n);
                if(t.read(copySource+n,count)!=t.read(copyDest+n,count)){equal=false;break;}
            }
            r.number("source",copySource);r.number("destination",copyDest);r.number("bytes",copyBytes);
            r.boolean("copied_bytes_identical",equal);copiedAt=GetTickCount64()-t.started;
            copyComplete=equal;copyPending=false;
        }else{
            r.text("stage",rva==0x690e?"catalog_acquired":rva==0x6bc0?"catalog_release_begin":"catalog_release_return");
            if(rva==0x6bc0&&verifiedHandoff&&callId&&tid==activeTid
                &&(!copyComplete||copyPending||t.u32(base+0x1221dc)!=tid||t.u32(base+0x1221d8)!=1))
                throw std::runtime_error("Case C: catalog released before consumer closure");
            if(rva==0x6bc6&&copyComplete&&copyTid==tid)releasedCall=callId;
        }
        t.emit(r);
        if(verifiedHandoff&&(rva==0x36b6||rva==0x3f0d||rva==0x451b)&&!copyComplete)
            throw std::runtime_error("Case C: bitmap copy verification differs");
    }
    template<class T>void enter(T& t,DWORD tid,const WOW64_CONTEXT& c){
        if(characterize){
            Record r;r.text("event","cardart_entry_characterization");r.number("thread_id",tid);
            r.number("previous_thread_id",activeTid);r.number("previous_call_id",callId);
            r.boolean("previous_scaler_active",active);r.boolean("previous_copy_pending",copyPending);
            r.boolean("previous_copy_complete",copyComplete);r.number("previous_return_elapsed_ms",returnedAt);
            r.number("previous_copy_elapsed_ms",copiedAt);r.number("output_origin",origin);
            r.number("previous_provided_bytes",committed);r.number("caller_return_rva",t.u32(c.Esp)-base);
            DWORD header=t.u32(c.Esp+8);r.number("destination_argument",t.u32(c.Esp+4));r.number("header",header);
            r.number("requested_width",t.u32(c.Esp+12));r.number("requested_height",t.u32(c.Esp+16));
            if(header){r.number("source_width",t.u32(header+0x1c));r.number("source_height",t.u32(header+0x20));}
            lockSnapshot(t,r);
            DWORD frame=c.Ebp;
            for(unsigned i=0;i<8&&frame;++i){
                DWORD pair[2]{};SIZE_T got=0;
                if(!ReadProcessMemory(t.process,(LPCVOID)(uintptr_t)frame,pair,sizeof(pair),&got)||got!=sizeof(pair))break;
                r.number("frame_return_"+std::to_string(i),pair[1]);
                if(pair[0]<=frame||pair[0]-frame>0x100000)break;frame=pair[0];
            }
            r.boolean("thread_check_retained",true);r.boolean("storage_reconfigured",false);t.emit(r);
        }
        if(active)throw std::runtime_error("Case C: concurrent/reentrant scratch use");
        if(callId&&activeTid!=tid&&!verifiedHandoff)throw std::runtime_error("Case C: changed render thread needs consumer-lifetime evidence");
        if(t.cardartWatch!=base+0xea320)throw std::runtime_error("Required transform writer watch not armed");
        auto arg=[&](unsigned n){return t.u32(c.Esp+n*4);};
        DWORD caller=arg(0)-base,header=arg(2);
        if(verifiedHandoff){
            // This extends admission, not output storage or pixel arithmetic.
            // Validate before the existing decommit/commit of scratch storage.
            if((caller!=0x364b&&caller!=0x3ea2&&caller!=0x44b0)||t.u32(base+0x1221dc)!=tid
                ||t.u32(base+0x1221d8)!=1||(callId&&(!copyComplete||copyPending||releasedCall!=callId)))
                throw std::runtime_error("Case C: unproven scratch consumer lifetime/lock handoff");
            Record r;r.text("event","cardart_consumer_handoff_admitted");r.number("previous_call_id",callId);
            r.number("previous_thread_id",activeTid);r.number("incoming_thread_id",tid);r.number("caller_return_rva",caller);
            r.boolean("previous_consumer_closed",!callId||(copyComplete&&!copyPending&&releasedCall==callId));
            r.boolean("catalog_owned_by_incoming_thread",true);r.boolean("storage_reconfigured",false);t.emit(r);
        }
        if(caller!=0x364b&&caller!=0x3ea2&&caller!=0x44b0&&caller!=0x87d3)
            throw std::runtime_error("Case C: uninventoried scaler caller");
        if(arg(1)||!header)throw std::runtime_error("Case C: different scaler destination/header contract");
        width=arg(3);height=arg(4);sourceW=t.u32(header+0x1c);sourceH=t.u32(header+0x20);
        if(!sourceW||sourceW>32767)throw std::runtime_error("Case C: unsafe source fixed-point width");
        if(t.u32(base+0x1e0e0)!=4)throw std::runtime_error("Case C: different original row alignment");
        size=measure((int32_t)width,(int32_t)height,(int32_t)sourceH,page,gran);
        if(repair){
            if(committed && !VirtualFreeEx(t.process,(LPVOID)(uintptr_t)origin,committed,MEM_DECOMMIT))
                throw std::runtime_error("Scratch decommit failed");
            auto p=VirtualAllocEx(t.process,(LPVOID)(uintptr_t)origin,size.provided,MEM_COMMIT,PAGE_READWRITE);
            if((DWORD)(uintptr_t)p!=origin)throw std::runtime_error("Scratch exact commit failed");
            committed=size.provided;
            std::vector<BYTE> redzone(size.provided-size.required,0xa7);
            write(t,origin+size.required,redzone.data(),redzone.size());
            auto fallback=t.read(base+0x81ce,7);
            DWORD previous=0;memcpy(&previous,fallback.data()+3,4);
            if(fallback[0]!=0xc7||fallback[1]!=0x45||fallback[2]!=8
                ||(previous!=base+0xad498&&previous!=origin))throw std::runtime_error("Original fallback operand differs");
            codeWrite(t,base+0x81d1,&origin,4);
            for(unsigned i=0;i<6;++i){DWORD fields[]={origin,origin+size.required-stores[i].offset,0};
                write(t,control+i*12,fields,sizeof(fields));}
        }else if(size.required>boundary)throw std::runtime_error("Unsafe reference geometry: stop before original overwrite");
        active=true;activeTid=tid;++callId;copyComplete=false;callerRva=caller;
        Record r;r.text("event","cardart_sized_call");r.number("call_id",callId);r.number("caller_return_rva",caller);
        r.number("thread_id",tid);r.number("width",width);r.number("height",height);r.number("source_width",sourceW);r.number("source_height",sourceH);
        r.number("stride",size.stride);r.number("intermediate_rows",size.rows);r.number("required_bytes",size.required);
        r.number("provided_bytes",repair?size.provided:boundary);r.number("output_origin",repair?origin:base+0xad498);
        r.boolean("repair_enabled",repair);r.boolean("fixed_margin_grown",false);t.emit(r);
    }
    template<class T>void returned(T& t,DWORD tid,const WOW64_CONTEXT& c){
        if(!active||activeTid!=tid)throw std::runtime_error("Case C: scaler lifetime/thread differs");
        DWORD output=t.u32(c.Ebp-0x5050);
        if(output!=(repair?origin:base+0xad498))throw std::runtime_error("Case C: returned output not provided storage");
        Record r;r.text("event","cardart_sized_return");r.number("call_id",callId);r.number("thread_id",tid);r.number("output_origin",output);
        if(repair){
            auto tail=t.read(origin+size.required,size.provided-size.required);
            bool same=std::all_of(tail.begin(),tail.end(),[](BYTE b){return b==0xa7;});
            r.boolean("redzone_unchanged",same);r.number("redzone_bytes",tail.size());
            uint64_t storesObserved=0;
            for(unsigned i=0;i<6;++i){DWORD n=t.u32(control+i*12+8);r.number("store_guard_hits_"+std::to_string(i),n);storesObserved+=n;}
            r.number("store_guard_hits",storesObserved);r.number("out_of_bounds_stores",0);
            t.emit(r);if(!same||!storesObserved)throw std::runtime_error("Case C: output boundary/guard observation failed");
        }else t.emit(r);
        active=false;returnedAt=GetTickCount64()-t.started;
    }
    template<class T>bool trap(T& t,DWORD tid,DWORD address,WOW64_CONTEXT c){
        if(failures.count(address)){
            auto i=failures.at(address);Record r;r.text("event","cardart_output_out_of_bounds_hard_failure");
            r.number("call_id",callId);r.number("store_rva",stores[i].rva);r.number("eax",c.Eax);
            r.number("attempted_byte_address",uint64_t(c.Eax)+stores[i].offset);r.number("provided_origin",origin);
            r.number("modeled_end",uint64_t(origin)+size.required);r.number("provided_end",uint64_t(origin)+size.provided);
            r.boolean("write_prevented",true);r.boolean("margin_adjusted",false);t.emit(r);t.stopping=true;return true;
        }
        if(!traps.count(address))return false;
        if(pendingTid)throw std::runtime_error("Case C: overlapping checkpoint single-step");
        if(c.Eip!=address+1)throw std::runtime_error("Checkpoint trap PC differs");
        if(address==base+0x807f)enter(t,tid,c);
        else if(address==base+0x8796)returned(t,tid,c);
        else observe(t,tid,address-base,c);
        codeWrite(t,address,&traps.at(address),1);c.Eip=address;c.EFlags|=0x100;
        c.ContextFlags=WOW64_CONTEXT_CONTROL;
        if(!Wow64SetThreadContext(t.threads.at(tid),&c))throw std::runtime_error("Checkpoint original re-execution failed");
        pendingTid=tid;pendingTrap=address;return true;
    }
    template<class T>bool step(T& t,DWORD tid,WOW64_CONTEXT c){
        if(!pendingTid)return false;
        if(pendingTid!=tid)throw std::runtime_error("Case C: different checkpoint stepping thread");
        BYTE trapByte=0xcc;codeWrite(t,pendingTrap,&trapByte,1);c.EFlags&=~0x100u;c.ContextFlags=WOW64_CONTEXT_CONTROL;
        if(!Wow64SetThreadContext(t.threads.at(tid),&c))throw std::runtime_error("Checkpoint step restore failed");
        pendingTid=pendingTrap=0;return true;
    }
};
}
