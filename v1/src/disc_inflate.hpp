// Reader for the exact cabinet's sync-flushed RFC 1951 streams.
// Ported from the restoration research code (disc_inflate.hpp) with the
// logic unchanged; the only adaptation is the error channel: the original
// threw std::runtime_error, this version reports through the public
// expand() wrapper's bool + message, matching the v1 launcher's style.
// The cabinet identity is verified by the caller before any span is read.
#pragma once
#include <algorithm>
#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace mtg_disc {
struct InflateFail {};
inline void check(bool condition){
    if(!condition)throw InflateFail{};
}

class Bits {
    const std::vector<uint8_t>& data;
    size_t pos=0;
    uint32_t buffer=0;
    unsigned available=0;
public:
    explicit Bits(const std::vector<uint8_t>& bytes):data(bytes){}
    unsigned take(unsigned count){
        while(available<count){
            check(pos<data.size());
            buffer|=uint32_t(data[pos++])<<available;
            available+=8;
        }
        unsigned value=buffer&((1u<<count)-1);
        buffer>>=count;
        available-=count;
        return value;
    }
    void align(){buffer=0;available=0;}
    bool finished() const {return pos==data.size() && available==0;}
    void stored(uint8_t* output,size_t count){
        check(available==0 && count<=data.size()-pos);
        std::copy_n(data.data()+pos,count,output);
        pos+=count;
    }
};

class Codebook {
    std::array<unsigned,16> counts{},first{},begin{};
    std::vector<unsigned> symbols;
public:
    explicit Codebook(const std::vector<unsigned>& lengths){
        for(unsigned n:lengths){check(n<=15);if(n)++counts[n];}
        unsigned used=0;
        for(unsigned n=1;n<=15;++n){
            first[n]=(first[n-1]+counts[n-1])<<1;
            check(first[n]+counts[n]<=(1u<<n));
            begin[n]=used;
            used+=counts[n];
        }
        symbols.resize(used);
        auto next=begin;
        for(unsigned s=0;s<lengths.size();++s)if(lengths[s])
            symbols[next[lengths[s]]++]=s;
    }
    unsigned read(Bits& bits) const {
        unsigned code=0;
        for(unsigned n=1;n<=15;++n){
            code=(code<<1)|bits.take(1);
            if(code>=first[n] && code-first[n]<counts[n])
                return symbols[begin[n]+code-first[n]];
        }
        throw InflateFail{};
    }
};

struct Books {Codebook literals,distances;};
inline Books fixedBooks(){
    std::vector<unsigned> lengths(288,8);
    std::fill(lengths.begin()+144,lengths.begin()+256,9);
    std::fill(lengths.begin()+256,lengths.begin()+280,7);
    return {Codebook(lengths),Codebook(std::vector<unsigned>(32,5))};
}
inline Books dynamicBooks(Bits& bits){
    const unsigned literals=257+bits.take(5);
    const unsigned distances=1+bits.take(5);
    const unsigned codes=4+bits.take(4);
    check(literals<=286);
    constexpr unsigned order[]={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15};
    std::vector<unsigned> lengths(19);
    for(unsigned i=0;i<codes;++i)lengths[order[i]]=bits.take(3);
    Codebook alphabet(lengths);
    lengths.clear();
    const size_t total=literals+distances;
    while(lengths.size()<total){
        unsigned value=alphabet.read(bits);
        unsigned repeat=1;
        if(value>=16){
            if(value==16){
                check(!lengths.empty());
                value=lengths.back();
                repeat=3+bits.take(2);
            }else{
                repeat=value==17?3+bits.take(3):11+bits.take(7);
                value=0;
            }
        }
        check(repeat<=total-lengths.size());
        lengths.insert(lengths.end(),repeat,value);
    }
    check(lengths[256]!=0);
    return {Codebook({lengths.begin(),lengths.begin()+literals}),
            Codebook({lengths.begin()+literals,lengths.end()})};
}

inline void decodeBlock(Bits& bits,const Books& books,std::vector<uint8_t>& out,size_t& pos){
    constexpr unsigned lengthBase[]={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258};
    constexpr unsigned distanceBase[]={1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577};
    for(;;){
        unsigned symbol=books.literals.read(bits);
        if(symbol==256)return;
        if(symbol<256){
            check(pos<out.size());
            out[pos++]=static_cast<uint8_t>(symbol);
            continue;
        }
        check(symbol<=285);
        unsigned index=symbol-257;
        unsigned extra=(index<8 || index==28)?0:index/4-1;
        unsigned length=lengthBase[index]+bits.take(extra);
        unsigned code=books.distances.read(bits);
        check(code<30);
        unsigned distance=distanceBase[code]+bits.take(code<4?0:code/2-1);
        check(distance<=pos && length<=out.size()-pos);
        for(unsigned i=0;i<length;++i){out[pos]=out[pos-distance];++pos;}
    }
}

inline std::vector<uint8_t> expandOrThrow(const std::vector<uint8_t>& packed,size_t size){
    check(packed.size()>=4 && packed.size()<=29975792 && size>0 && size<=31525661);
    Bits bits(packed);
    std::vector<uint8_t> output(size);
    static const Books fixed=fixedBooks();
    size_t pos=0;
    bool syncFlush=false;
    while(!bits.finished()){
        check(bits.take(1)==0); // Every observed retail span ends with sync flush, without BFINAL.
        unsigned kind=bits.take(2);
        syncFlush=false;
        if(kind==0){
            bits.align();
            unsigned count=bits.take(16);
            check((count^bits.take(16))==65535 && count<=size-pos);
            bits.stored(output.data()+pos,count);
            pos+=count;
            syncFlush=count==0;
        }else if(kind==1)decodeBlock(bits,fixed,output,pos);
        else if(kind==2)decodeBlock(bits,dynamicBooks(bits),output,pos);
        else throw InflateFail{};
    }
    check(syncFlush && pos==size);
    return output;
}

// Public entry point: false + message on any malformed span, never throws
// across this boundary.
inline bool expand(const std::vector<uint8_t>& packed, size_t size,
                   std::vector<uint8_t>& out, std::string& err) {
    try {
        out = expandOrThrow(packed, size);
        return true;
    } catch (const InflateFail&) {
        err = "the compressed data on the disc did not decode";
        return false;
    }
}
}  // namespace mtg_disc
