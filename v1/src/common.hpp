// common.hpp - shared code for MagicRestoration.exe and mtgfix.dll
//
// MTG Restoration v1 (Duels of the Planeswalkers v3.0, 1997/98 MicroProse).
//
// Two halves, deliberately separated:
//   1. Pure logic (no windows.h): SHA-256, aspect/integer scaling math, the
//      L6 CreateFileMapping site finder, a string-based INI parser, small
//      string/path helpers. Compiles and is unit-testable on Linux with a
//      plain host g++ (see tests/test_main.cpp).
//   2. Win32 helpers, only under _WIN32: append-only timestamped log file,
//      exe/module directory, file existence/size/hash.
//
// Rules honoured here (research/BOOTSTRAP.md section 2): no iostream (this
// header is included by the fix DLL and used inside DllMain), no guarded
// function-local statics, no exceptions thrown by our own code, plain globals
// with constant initialisation only. std::string/vector/map are used, but
// nothing in this header runs a constructor before the CRT is up: the only
// inline globals are a SRWLOCK (SRWLOCK_INIT), fixed char buffers and ints.
//
// Nothing in this file touches the game files. Hashing is read-only.

#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cctype>
#include <cmath>
#include <map>
#include <string>
#include <utility>
#include <vector>

namespace mtg {

// ---------------------------------------------------------------- version --
inline const char* versionString() { return "1.0.0-m0-v2-test 2026-12-11"; }

// ---------------------------------------------------------- string helpers --
inline std::string trim(const std::string& s) {
    size_t b = 0, e = s.size();
    while (b < e && (unsigned char)s[b] <= ' ') ++b;
    while (e > b && (unsigned char)s[e - 1] <= ' ') --e;
    return s.substr(b, e - b);
}

inline std::string toLower(std::string s) {
    for (size_t i = 0; i < s.size(); ++i)
        s[i] = (char)std::tolower((unsigned char)s[i]);
    return s;
}

inline bool iequals(const std::string& a, const std::string& b) {
    return toLower(a) == toLower(b);
}

inline bool isPrintableAscii(const std::string& s) {
    for (size_t i = 0; i < s.size(); ++i) {
        unsigned char c = (unsigned char)s[i];
        if (c < 0x20 || c > 0x7e) return false;
    }
    return true;
}

inline bool containsSpace(const std::string& s) {
    return s.find(' ') != std::string::npos;
}

// Path helpers work on either separator, because tests run on Linux while the
// product runs on Windows. joinPath always emits the separator already used
// by the directory (backslash if it has one, else backslash on _WIN32).
inline char pathSepFor(const std::string& dir) {
    if (dir.find('\\') != std::string::npos) return '\\';
    if (dir.find('/') != std::string::npos) return '/';
#ifdef _WIN32
    return '\\';
#else
    return '/';
#endif
}

inline std::string stripTrailingSep(std::string p) {
    while (p.size() > 3 && (p.back() == '\\' || p.back() == '/')) p.pop_back();
    if (p.size() == 3 && p[1] == ':') return p;          // keep "C:\"
    while (p.size() > 1 && (p.back() == '\\' || p.back() == '/')) p.pop_back();
    return p;
}

inline std::string joinPath(const std::string& dir, const std::string& leaf) {
    if (dir.empty()) return leaf;
    if (leaf.empty()) return dir;
    char sep = pathSepFor(dir);
    std::string d = dir;
    if (d.back() != '\\' && d.back() != '/') d += sep;
    size_t i = 0;
    while (i < leaf.size() && (leaf[i] == '\\' || leaf[i] == '/')) ++i;
    std::string rest = leaf.substr(i);
    // Normalise the leaf's separators to the directory's, so
    // joinPath("C:\\Magic\\Program", "SaveGame/x") stays Windows-shaped.
    for (size_t k = 0; k < rest.size(); ++k)
        if (rest[k] == '\\' || rest[k] == '/') rest[k] = sep;
    return d + rest;
}

inline std::string baseName(const std::string& p) {
    size_t i = p.find_last_of("\\/");
    return (i == std::string::npos) ? p : p.substr(i + 1);
}

inline std::string dirName(const std::string& p) {
    size_t i = p.find_last_of("\\/");
    if (i == std::string::npos) return std::string();
    if (i == 2 && p.size() > 2 && p[1] == ':') return p.substr(0, 3);  // drive root
    return p.substr(0, i);
}

inline std::string stripExtension(const std::string& name) {
    size_t i = name.find_last_of('.');
    size_t s = name.find_last_of("\\/");
    if (i == std::string::npos) return name;
    if (s != std::string::npos && i < s) return name;
    return name.substr(0, i);
}

// ----------------------------------------------------------------- SHA-256 --
// Own implementation (FIPS 180-4), not BCrypt: testable on the host, no extra
// DLL load inside the game process, and no provider handles to leak.
class Sha256 {
public:
    Sha256() { reset(); }

    void reset() {
        static const uint32_t h0[8] = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u,
                                       0xa54ff53au, 0x510e527fu, 0x9b05688cu,
                                       0x1f83d9abu, 0x5be0cd19u};
        std::memcpy(h_, h0, sizeof(h_));
        len_ = 0;
        fill_ = 0;
    }

    void update(const void* data, size_t n) {
        const uint8_t* p = (const uint8_t*)data;
        len_ += n;
        while (n) {
            size_t take = 64 - fill_;
            if (take > n) take = n;
            std::memcpy(buf_ + fill_, p, take);
            fill_ += take; p += take; n -= take;
            if (fill_ == 64) { compress(buf_); fill_ = 0; }
        }
    }

    void finish(uint8_t out[32]) {
        uint64_t bits = len_ * 8;
        uint8_t pad = 0x80;
        updateRaw(&pad, 1);
        uint8_t zero = 0;
        while (fill_ != 56) updateRaw(&zero, 1);
        uint8_t lenbe[8];
        for (int i = 0; i < 8; ++i) lenbe[i] = (uint8_t)(bits >> (56 - 8 * i));
        updateRaw(lenbe, 8);
        for (int i = 0; i < 8; ++i) {
            out[i * 4 + 0] = (uint8_t)(h_[i] >> 24);
            out[i * 4 + 1] = (uint8_t)(h_[i] >> 16);
            out[i * 4 + 2] = (uint8_t)(h_[i] >> 8);
            out[i * 4 + 3] = (uint8_t)(h_[i]);
        }
    }

    std::string finishHex() {
        uint8_t d[32]; finish(d);
        static const char* hex = "0123456789abcdef";
        std::string s; s.reserve(64);
        for (int i = 0; i < 32; ++i) { s += hex[d[i] >> 4]; s += hex[d[i] & 15]; }
        return s;
    }

private:
    void updateRaw(const uint8_t* p, size_t n) {   // padding: must not count
        while (n) {
            size_t take = 64 - fill_;
            if (take > n) take = n;
            std::memcpy(buf_ + fill_, p, take);
            fill_ += take; p += take; n -= take;
            if (fill_ == 64) { compress(buf_); fill_ = 0; }
        }
    }
    static uint32_t rotr(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }
    void compress(const uint8_t* b) {
        static const uint32_t k[64] = {
            0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
            0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
            0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
            0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
            0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
            0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
            0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
            0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u};
        uint32_t w[64];
        for (int i = 0; i < 16; ++i)
            w[i] = ((uint32_t)b[i*4] << 24) | ((uint32_t)b[i*4+1] << 16) |
                   ((uint32_t)b[i*4+2] << 8) | (uint32_t)b[i*4+3];
        for (int i = 16; i < 64; ++i) {
            uint32_t s0 = rotr(w[i-15],7) ^ rotr(w[i-15],18) ^ (w[i-15] >> 3);
            uint32_t s1 = rotr(w[i-2],17) ^ rotr(w[i-2],19) ^ (w[i-2] >> 10);
            w[i] = w[i-16] + s0 + w[i-7] + s1;
        }
        uint32_t a=h_[0],bb=h_[1],c=h_[2],d=h_[3],e=h_[4],f=h_[5],g=h_[6],hh=h_[7];
        for (int i = 0; i < 64; ++i) {
            uint32_t S1 = rotr(e,6) ^ rotr(e,11) ^ rotr(e,25);
            uint32_t ch = (e & f) ^ (~e & g);
            uint32_t t1 = hh + S1 + ch + k[i] + w[i];
            uint32_t S0 = rotr(a,2) ^ rotr(a,13) ^ rotr(a,22);
            uint32_t mj = (a & bb) ^ (a & c) ^ (bb & c);
            uint32_t t2 = S0 + mj;
            hh=g; g=f; f=e; e=d+t1; d=c; c=bb; bb=a; a=t1+t2;
        }
        h_[0]+=a; h_[1]+=bb; h_[2]+=c; h_[3]+=d; h_[4]+=e; h_[5]+=f; h_[6]+=g; h_[7]+=hh;
    }
    uint32_t h_[8];
    uint8_t  buf_[64];
    uint64_t len_;
    size_t   fill_;
};

inline std::string sha256Hex(const void* data, size_t n) {
    Sha256 s; s.update(data, n); return s.finishHex();
}
inline std::string sha256Hex(const std::string& s) { return sha256Hex(s.data(), s.size()); }

// ------------------------------------------------------------ scaling math --
// The campaign canvas is 1024x768 (4:3) and nothing we do changes that; all
// presentation questions are "where does that rectangle go on this screen".
struct Rect { int x, y, w, h; };

struct FitResult {
    Rect   rect;          // centred, aspect preserved, never larger than dst
    double scale;         // exact scale applied (rect.w / srcW, approx)
    int    integerScale;  // largest whole scale that fits (0 if src > dst)
    Rect   integerRect;   // centred rect at integerScale (== rect if 0)
};

inline int integerScaleFor(int srcW, int srcH, int dstW, int dstH) {
    if (srcW <= 0 || srcH <= 0 || dstW <= 0 || dstH <= 0) return 0;
    int sx = dstW / srcW, sy = dstH / srcH;
    int s = sx < sy ? sx : sy;
    return s < 0 ? 0 : s;
}

inline FitResult fitAspect(int srcW, int srcH, int dstW, int dstH) {
    FitResult r;
    r.rect = Rect{0, 0, 0, 0}; r.integerRect = r.rect;
    r.scale = 0.0; r.integerScale = 0;
    if (srcW <= 0 || srcH <= 0 || dstW <= 0 || dstH <= 0) return r;
    double sx = (double)dstW / (double)srcW;
    double sy = (double)dstH / (double)srcH;
    double s = sx < sy ? sx : sy;
    // Round to nearest, then clamp: rounding up must never overflow the
    // destination by a pixel (that pixel is a visible clipped column).
    int w = (int)std::floor(srcW * s + 0.5);
    int h = (int)std::floor(srcH * s + 0.5);
    if (w > dstW) w = dstW;
    if (h > dstH) h = dstH;
    if (w < 1) w = 1;
    if (h < 1) h = 1;
    r.rect = Rect{(dstW - w) / 2, (dstH - h) / 2, w, h};
    r.scale = s;
    r.integerScale = integerScaleFor(srcW, srcH, dstW, dstH);
    if (r.integerScale >= 1) {
        int iw = srcW * r.integerScale, ih = srcH * r.integerScale;
        r.integerRect = Rect{(dstW - iw) / 2, (dstH - ih) / 2, iw, ih};
    } else {
        r.integerRect = r.rect;   // destination smaller than source: shrink
    }
    return r;
}

// The one call the product actually makes: 1024x768 into W x H.
inline FitResult fitAspect(int dstW, int dstH) { return fitAspect(1024, 768, dstW, dstH); }

// ------------------------------------------------------------- L6 site find --
// L6 (research/RECIPE.md section 3): three call sites pass
// flProtect = 0x08000000 (SEC_COMMIT alone) to CreateFileMappingA; modern
// Windows returns NULL. Fix is 0x08000002. The docs disagree by one byte
// about whether the recorded site RVA is the `push` opcode or the imm32, so
// we never trust a hardcoded write offset: given the call offset we require
// FF 15 there and exactly one `68 00 00 00 08` in the 16 bytes before it.
// Twelve other mapping calls already pass 0x08000004 and must be left alone
// - they cannot match this pattern, which is the point of matching bytes
// rather than hooking the API.
struct L6Site {
    bool   found;
    size_t callOffset;   // offset of FF 15
    size_t pushOffset;   // offset of the 0x68 opcode
    size_t immOffset;    // offset of the imm32 (pushOffset + 1); patch here
    int    candidates;   // how many matches were in the window (want 1)
};

inline L6Site findL6Site(const uint8_t* bytes, size_t n, size_t callOffset,
                          size_t window = 16) {
    L6Site s; s.found = false; s.callOffset = callOffset;
    s.pushOffset = 0; s.immOffset = 0; s.candidates = 0;
    if (!bytes || callOffset + 2 > n) return s;
    if (bytes[callOffset] != 0xFF || bytes[callOffset + 1] != 0x15) return s;
    size_t begin = callOffset > window ? callOffset - window : 0;
    for (size_t i = begin; i + 5 <= callOffset; ++i) {
        if (bytes[i] == 0x68 && bytes[i+1] == 0x00 && bytes[i+2] == 0x00 &&
            bytes[i+3] == 0x00 && bytes[i+4] == 0x08) {
            ++s.candidates;
            s.pushOffset = i;
            s.immOffset = i + 1;
        }
    }
    s.found = (s.candidates == 1);
    if (!s.found) { s.pushOffset = 0; s.immOffset = 0; }
    return s;
}

// Scan a whole image for the pattern followed (within `window`) by FF 15.
// Diagnostic / inventory use only - the product patches the three catalogued
// call RVAs, it does not go hunting in a player's binary.
inline std::vector<L6Site> findL6Sites(const uint8_t* bytes, size_t n,
                                       size_t window = 16) {
    std::vector<L6Site> out;
    if (!bytes) return out;
    for (size_t i = 0; i + 6 <= n; ++i) {
        if (bytes[i] != 0xFF || bytes[i+1] != 0x15) continue;
        L6Site s = findL6Site(bytes, n, i, window);
        if (s.found) out.push_back(s);
    }
    return out;
}

inline std::string hexBytes(const uint8_t* b, size_t n) {
    static const char* hex = "0123456789abcdef";
    std::string s;
    for (size_t i = 0; i < n; ++i) {
        if (i) s += ' ';
        s += hex[b[i] >> 4]; s += hex[b[i] & 15];
    }
    return s;
}

// --------------------------------------------------------------------- INI --
// String-based so it is host-testable and so the DLL never has to call
// GetPrivateProfileString (which would also happily read a redirected
// win.ini-style path). Section and key names are case-insensitive; values are
// kept verbatim except for surrounding whitespace and one pair of quotes.
// Comments: ';' or '#' at the start of a line, or ' ;' after a value.
struct Ini {
    std::map<std::string, std::map<std::string, std::string> > sections;

    bool has(const std::string& sec, const std::string& key) const {
        std::map<std::string, std::map<std::string, std::string> >::const_iterator s =
            sections.find(toLower(sec));
        return s != sections.end() && s->second.count(toLower(key)) != 0;
    }
    std::string get(const std::string& sec, const std::string& key,
                    const std::string& dflt = std::string()) const {
        std::map<std::string, std::map<std::string, std::string> >::const_iterator s =
            sections.find(toLower(sec));
        if (s == sections.end()) return dflt;
        std::map<std::string, std::string>::const_iterator k = s->second.find(toLower(key));
        return k == s->second.end() ? dflt : k->second;
    }
    int getInt(const std::string& sec, const std::string& key, int dflt) const {
        std::string v = trim(get(sec, key));
        if (v.empty()) return dflt;
        char* end = 0;
        long n = std::strtol(v.c_str(), &end, 0);
        return (end == v.c_str()) ? dflt : (int)n;
    }
    bool getBool(const std::string& sec, const std::string& key, bool dflt) const {
        std::string v = toLower(trim(get(sec, key)));
        if (v.empty()) return dflt;
        if (v == "1" || v == "true" || v == "yes" || v == "on") return true;
        if (v == "0" || v == "false" || v == "no" || v == "off") return false;
        return dflt;
    }
    void set(const std::string& sec, const std::string& key, const std::string& v) {
        sections[toLower(sec)][toLower(key)] = v;
    }
};

inline Ini iniParse(const std::string& text) {
    Ini ini;
    std::string section;
    size_t pos = 0;
    while (pos <= text.size()) {
        size_t eol = text.find('\n', pos);
        std::string line = trim(text.substr(pos, (eol == std::string::npos
                                                      ? text.size() : eol) - pos));
        pos = (eol == std::string::npos) ? text.size() + 1 : eol + 1;
        if (line.empty() || line[0] == ';' || line[0] == '#') continue;
        if (line[0] == '[') {
            size_t close = line.find(']');
            if (close != std::string::npos) section = toLower(trim(line.substr(1, close - 1)));
            continue;
        }
        size_t eq = line.find('=');
        if (eq == std::string::npos) continue;
        std::string key = toLower(trim(line.substr(0, eq)));
        std::string val = trim(line.substr(eq + 1));
        if (key.empty()) continue;
        if (val.size() >= 2 && val.front() == '"' && val.back() == '"') {
            val = val.substr(1, val.size() - 2);       // quoted: keep as-is
        } else {
            size_t c = val.find(" ;");                 // trailing comment
            if (c != std::string::npos) val = trim(val.substr(0, c));
            c = val.find("\t;");
            if (c != std::string::npos) val = trim(val.substr(0, c));
        }
        ini.sections[section][key] = val;
    }
    return ini;
}

// Update one key in INI *text*, keeping comments and ordering. Pure (and
// therefore unit-tested, including the write-then-read-back round trip the
// bare double-click launch depends on) - the launcher only does the file IO
// around it. Output lines are CRLF-terminated. A value that the parser would
// otherwise mangle (a whitespace-introduced ';' reads as a trailing comment,
// leading/trailing blanks get trimmed) is written quoted; iniParse and
// mtgfix's config reader both strip one pair of quotes. A game folder with
// " ;" in its name is unlikely, but silently remembering a truncated path
// and then failing to find the game forever after is exactly the kind of
// bug nobody would think to look for.
inline std::string iniUpdateText(const std::string& text, const std::string& section,
                                 const std::string& key, const std::string& value) {
    std::vector<std::string> lines;
    size_t pos = 0;
    while (pos < text.size()) {
        size_t eol = text.find('\n', pos);
        size_t end = (eol == std::string::npos) ? text.size() : eol;
        std::string line = text.substr(pos, end - pos);
        if (!line.empty() && line.back() == '\r') line.pop_back();
        lines.push_back(line);
        pos = (eol == std::string::npos) ? text.size() : eol + 1;
    }
    bool quote = value.find(" ;") != std::string::npos ||
                 value.find("\t;") != std::string::npos ||
                 (!value.empty() && (value.front() == ' ' || value.back() == ' '));
    std::string entry = key + "=" + (quote ? "\"" + value + "\"" : value);
    std::string current;
    bool done = false;
    int sectionLine = -1;
    for (size_t i = 0; i < lines.size() && !done; ++i) {
        std::string t = trim(lines[i]);
        if (!t.empty() && t[0] == '[' && t.find(']') != std::string::npos) {
            current = toLower(trim(t.substr(1, t.find(']') - 1)));
            if (current == toLower(section)) sectionLine = (int)i;
            continue;
        }
        if (current != toLower(section)) continue;
        size_t eq = t.find('=');
        if (eq == std::string::npos || t.empty() || t[0] == ';' || t[0] == '#') continue;
        if (toLower(trim(t.substr(0, eq))) == toLower(key)) {
            lines[i] = entry;
            done = true;
        }
    }
    if (!done) {
        if (sectionLine >= 0) lines.insert(lines.begin() + sectionLine + 1, entry);
        else {
            if (!lines.empty() && !trim(lines.back()).empty()) lines.push_back("");
            lines.push_back("[" + section + "]");
            lines.push_back(entry);
        }
    }
    std::string out;
    for (size_t i = 0; i < lines.size(); ++i) out += lines[i] + "\r\n";
    return out;
}

// ------------------------------------------- the October FaceMaker fixture --
// The 2026-12-11 test copy's root FaceMaker.exe was 77,312 bytes,
// 2ba65cad..., and every layer called it an unexpected build. It is neither
// a different pressing nor corruption: it is October's bounded-fix test EXE,
// the pristine 76,288-byte disc binary plus an embedded per-monitor DPI
// manifest (RECIPE.md records this exact hash). Recognised BY HASH wherever
// a hash is available (launcher, harness; mtgfix names it by size in DllMain
// and confirms the hash off the loader lock), because the consequence is
// specific: the manifest makes FaceMaker DPI-aware before mtgfix runs, so a
// campaign run on that copy exercises geometry no pristine install will
// ever have. Warned about, never hard-blocked, and the expected hash in the
// known-files tables stays the pristine b4f3d196... - "fixing" the table to
// match the fixture would bless the contaminated copy.
inline const char* faceMakerPristineSha256() {
    return "b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493";
}
inline const char* faceMakerFixtureSha256() {
    return "2ba65cadf88f302f39371bad1ce789707e248a7143d91587b45c8ad94c3707ec";
}
inline bool isOctoberFaceMakerFixture(const std::string& sha256) {
    return iequals(trim(sha256), faceMakerFixtureSha256());
}
inline const char* faceMakerFixtureWarning() {
    return "this is the October DPI test fixture, not the original - campaign "
           "results on this copy don't prove a pristine install";
}

// Display mode, shared vocabulary between ini, env var and command line.
inline bool isDisplayMode(const std::string& m) {
    std::string v = toLower(trim(m));
    return v == "fullscreen" || v == "windowed" || v == "native";
}
inline std::string normaliseDisplayMode(const std::string& m,
                                        const std::string& dflt = "fullscreen") {
    std::string v = toLower(trim(m));
    if (v == "full" || v == "fs") return "fullscreen";
    if (v == "window" || v == "win") return "windowed";
    return isDisplayMode(v) ? v : dflt;
}

}  // namespace mtg

// ============================================================ Win32 half ====
#ifdef _WIN32

#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <cstdarg>

namespace mtg {

// --------------------------------------------------------------- logging ---
// One append-only file per process image: logs\MagicRestoration.log,
// logs\magic.log, logs\shandalar.log ... Every line carries local time, pid
// and the module that wrote it, so interleaved parent/child runs can be read
// back in order. Opened and closed per line on purpose: the game can die at
// any moment and the last line is the one we need. Cost is irrelevant at our
// volume, and it means no handle is held across the loader lock.
inline SRWLOCK g_logLock = SRWLOCK_INIT;
inline char    g_logDir[MAX_PATH] = {0};
inline char    g_logModule[64] = {0};
inline int     g_logVerbose = 1;

inline std::string modulePath(HMODULE h) {
    char buf[MAX_PATH * 2];
    DWORD n = GetModuleFileNameA(h, buf, (DWORD)sizeof(buf));
    return n ? std::string(buf, n) : std::string();
}
inline std::string exePath() { return modulePath(0); }
inline std::string exeDir()  { return dirName(exePath()); }
inline std::string moduleDir(HMODULE h) { return dirName(modulePath(h)); }

inline bool fileExists(const std::string& p) {
    DWORD a = GetFileAttributesA(p.c_str());
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}
inline bool dirExists(const std::string& p) {
    DWORD a = GetFileAttributesA(p.c_str());
    return a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY) != 0;
}
inline bool ensureDir(const std::string& p) {
    if (p.empty() || dirExists(p)) return dirExists(p);
    std::string parent = dirName(stripTrailingSep(p));
    if (!parent.empty() && parent != p && !dirExists(parent)) ensureDir(parent);
    return CreateDirectoryA(p.c_str(), 0) != 0 || dirExists(p);
}
inline long long fileSize(const std::string& p) {
    WIN32_FILE_ATTRIBUTE_DATA d;
    if (!GetFileAttributesExA(p.c_str(), GetFileExInfoStandard, &d)) return -1;
    return ((long long)d.nFileSizeHigh << 32) | d.nFileSizeLow;
}

inline std::string envVar(const char* name) {
    char buf[MAX_PATH * 2];
    DWORD n = GetEnvironmentVariableA(name, buf, (DWORD)sizeof(buf));
    if (n == 0 || n >= sizeof(buf)) return std::string();
    return std::string(buf, n);
}

// logs\ next to the launcher/DLL, falling back to %TEMP%\mtg-restoration-logs
// when that folder is not writable (a read-only install must still be able to
// tell us what went wrong).
inline std::string resolveLogDir(const std::string& preferred) {
    std::string fromEnv = envVar("MTGFIX_LOG_DIR");
    std::string candidates[3];
    candidates[0] = preferred.empty() ? fromEnv : preferred;
    candidates[1] = fromEnv;
    std::string tmp = envVar("TEMP");
    if (tmp.empty()) tmp = envVar("TMP");
    candidates[2] = tmp.empty() ? std::string() : joinPath(tmp, "mtg-restoration-logs");
    for (int i = 0; i < 3; ++i) {
        if (candidates[i].empty()) continue;
        if (!ensureDir(candidates[i])) continue;
        // pid-unique: a shared probe name with share-mode 0 makes a second
        // process initialising at the same moment conclude the folder is
        // unwritable and silently log to %TEMP% instead.
        char probeName[64];
        std::snprintf(probeName, sizeof(probeName), ".write-test-%lu",
                      (unsigned long)GetCurrentProcessId());
        std::string probe = joinPath(candidates[i], probeName);
        HANDLE h = CreateFileA(probe.c_str(), GENERIC_WRITE, 0, 0, CREATE_ALWAYS,
                               FILE_ATTRIBUTE_TEMPORARY | FILE_FLAG_DELETE_ON_CLOSE, 0);
        if (h != INVALID_HANDLE_VALUE) { CloseHandle(h); return candidates[i]; }
    }
    return candidates[0];
}

inline void logInit(const std::string& dir, const std::string& moduleName) {
    AcquireSRWLockExclusive(&g_logLock);
    std::string d = resolveLogDir(dir);
    std::snprintf(g_logDir, sizeof(g_logDir), "%s", d.c_str());
    std::string m = moduleName.empty() ? baseName(exePath()) : moduleName;
    std::snprintf(g_logModule, sizeof(g_logModule), "%s", m.c_str());
    std::string v = envVar("MTGFIX_VERBOSE");
    if (!v.empty()) g_logVerbose = (v != "0") ? 1 : 0;
    ReleaseSRWLockExclusive(&g_logLock);
}

inline std::string logDir() {
    if (!g_logDir[0]) logInit(std::string(), std::string());
    return g_logDir;
}
inline std::string logFilePath() {
    std::string stem = stripExtension(g_logModule[0] ? g_logModule : baseName(exePath()));
    if (stem.empty()) stem = "mtg-restoration";
    return joinPath(logDir(), stem + ".log");
}

inline void logLine(const char* level, const std::string& msg) {
    if (!g_logDir[0]) logInit(std::string(), std::string());
    SYSTEMTIME st; GetLocalTime(&st);
    char head[256];
    std::snprintf(head, sizeof(head),
                  "%04u-%02u-%02u %02u:%02u:%02u.%03u [%s] pid=%lu tid=%lu %s: ",
                  st.wYear, st.wMonth, st.wDay, st.wHour, st.wMinute, st.wSecond,
                  st.wMilliseconds, level, (unsigned long)GetCurrentProcessId(),
                  (unsigned long)GetCurrentThreadId(),
                  g_logModule[0] ? g_logModule : "?");
    AcquireSRWLockExclusive(&g_logLock);
    std::string path = logFilePath();
    FILE* f = std::fopen(path.c_str(), "ab");
    if (f) {
        std::fputs(head, f);
        std::fputs(msg.c_str(), f);
        if (msg.empty() || msg.back() != '\n') std::fputs("\r\n", f);
        std::fclose(f);
    }
    ReleaseSRWLockExclusive(&g_logLock);
    if (g_logVerbose) OutputDebugStringA((std::string(head) + msg + "\n").c_str());
}

inline void logf(const char* level, const char* fmt, ...) {
    char buf[2048];
    va_list ap; va_start(ap, fmt);
    std::vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    logLine(level, buf);
}
inline void logInfo(const char* fmt, ...) {
    char buf[2048]; va_list ap; va_start(ap, fmt);
    std::vsnprintf(buf, sizeof(buf), fmt, ap); va_end(ap); logLine("info", buf);
}
inline void logWarn(const char* fmt, ...) {
    char buf[2048]; va_list ap; va_start(ap, fmt);
    std::vsnprintf(buf, sizeof(buf), fmt, ap); va_end(ap); logLine("WARN", buf);
}
inline void logError(const char* fmt, ...) {
    char buf[2048]; va_list ap; va_start(ap, fmt);
    std::vsnprintf(buf, sizeof(buf), fmt, ap); va_end(ap); logLine("ERROR", buf);
}

inline std::string win32ErrorString(DWORD e) {
    char* buf = 0;
    DWORD n = FormatMessageA(FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM |
                                 FORMAT_MESSAGE_IGNORE_INSERTS,
                             0, e, 0, (LPSTR)&buf, 0, 0);
    std::string s = (n && buf) ? trim(std::string(buf, n)) : std::string("unknown error");
    if (buf) LocalFree(buf);
    char tail[64];
    std::snprintf(tail, sizeof(tail), " (Win32 error %lu)", (unsigned long)e);
    return s + tail;
}

// ------------------------------------------------------------------ files --
inline bool readFileBytes(const std::string& p, std::vector<uint8_t>& out) {
    out.clear();
    FILE* f = std::fopen(p.c_str(), "rb");
    if (!f) return false;
    uint8_t buf[65536];
    size_t n;
    while ((n = std::fread(buf, 1, sizeof(buf), f)) > 0)
        out.insert(out.end(), buf, buf + n);
    bool ok = std::ferror(f) == 0;
    std::fclose(f);
    return ok;
}

inline bool readFileText(const std::string& p, std::string& out) {
    std::vector<uint8_t> b;
    if (!readFileBytes(p, b)) return false;
    size_t start = (b.size() >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) ? 3 : 0;
    out.assign((const char*)b.data() + start, b.size() - start);
    return true;
}

inline bool hashFile(const std::string& p, std::string& hexOut) {
    hexOut.clear();
    FILE* f = std::fopen(p.c_str(), "rb");
    if (!f) return false;
    Sha256 s;
    uint8_t buf[65536];
    size_t n;
    while ((n = std::fread(buf, 1, sizeof(buf), f)) > 0) s.update(buf, n);
    bool ok = std::ferror(f) == 0;
    std::fclose(f);
    if (ok) hexOut = s.finishHex();
    return ok;
}

inline Ini iniLoadFile(const std::string& p) {
    std::string text;
    return readFileText(p, text) ? iniParse(text) : Ini();
}

}  // namespace mtg

#endif  // _WIN32
