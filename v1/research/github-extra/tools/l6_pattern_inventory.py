"""Read-only inventory of direct imported mapping calls in a private test tree.

Instruction listings and original-derived findings must remain outside Git.
No launch, process/registry writes, binary patch, or global byte replacement.
"""
import argparse
import hashlib
import json
import struct
from pathlib import Path
from pe_audit import private_output, file_format, load_pe, imports, instructions


def inspect_mapping_calls(path,root):
    data=path.read_bytes()
    if file_format(data)!='PE':return None
    pe=load_pe(path);names=imports(pe)
    slots={address:name for address,name in names.items() if name.split('.')[-1] in ('CreateFileMappingA','CreateFileMappingW')}
    result=dict(path=path.relative_to(root).as_posix(),sha256=hashlib.sha256(data).hexdigest(),
                machine=pe.FILE_HEADER.Machine,image_base=pe.OPTIONAL_HEADER.ImageBase,mapping_imports=slots,calls=[],other_references=[])
    if slots and pe.FILE_HEADER.Machine!=0x14c:raise ValueError('Mapping importer not x86; inspect separately')
    for section in pe.sections:
        if not section.Characteristics & 0x20000000 or not slots:continue
        start=pe.OPTIONAL_HEADER.ImageBase+section.VirtualAddress
        decoded=instructions(pe,start,section.SizeOfRawData)
        by_address={ins.address:i for i,ins in enumerate(decoded)}
        raw=section.get_data()
        for slot,name in slots.items():
            # Cross-check every raw absolute-IAT reference against decoding.
            target=struct.pack('<I',slot);offset=0
            while True:
                found=raw.find(target,offset)
                if found<0:break
                offset=found+1;address=start+found-2
                if found<2:continue
                op=raw[found-2:found]
                if op not in (b'\xff\x15',b'\xff\x25'):
                    result['other_references'].append(dict(address=start+found,kind='non_call_IAT_operand'));continue
                if address not in by_address:raise ValueError(f'IAT instruction boundary ambiguous: {path.name}/{address:x}')
                index=by_address[address];ins=decoded[index]
                if op==b'\xff\x25':
                    result['other_references'].append(dict(address=address,kind='import_jump_thunk'));continue
                before=decoded[max(0,index-20):index];after=decoded[index+1:index+20]
                protection=None
                pushes=[i for i in before if i.mnemonic=='push']
                # Most recent three argument pushes are hFile, attributes, protection.
                if len(pushes)>=3:
                    try:protection=int(pushes[-3].op_str,0)&0xffffffff
                    except ValueError:pass
                call=dict(va=address,rva=address-pe.OPTIONAL_HEADER.ImageBase,import_name=name,protection=protection,
                          before=[dict(va=i.address,mnemonic=i.mnemonic,operands=i.op_str) for i in before],
                          after=[dict(va=i.address,mnemonic=i.mnemonic,operands=i.op_str) for i in after])
                expected=[('push','0'),('push','0'),('push','0'),('push','0x8000000'),('push','0'),
                          ('mov','eax, dword ptr [ebp - 0x10]'),('push','eax')]
                tail=[(i.mnemonic,i.op_str) for i in before[-7:]]
                call['identical_argument_pattern']=tail==expected
                if protection==0x08000000:
                    call['classification']='candidate_L6' if tail==expected else 'different_SEC_COMMIT_only_STOP'
                elif protection is not None and protection&0xff:
                    call['classification']='already_has_page_protection'
                else:call['classification']='other_requires_review'
                result['calls'].append(call)
    pe.close()
    if hashlib.sha256(path.read_bytes()).hexdigest()!=result['sha256']:raise ValueError('Input changed')
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('test_program',type=Path);p.add_argument('output',type=Path);args=p.parse_args()
    root=args.test_program.resolve();out=private_output(args.output)
    if 'installaudit' not in str(root).lower() or 'clean' in root.name.lower():raise ValueError('Test copy only')
    images=[]
    for path in sorted(root.rglob('*')):
        if path.is_file():
            with path.open('rb') as f:signature=f.read(2)
            if signature==b'MZ':
                image=inspect_mapping_calls(path,root)
                if image is not None:images.append(image)
    calls=[dict(module=image['path'],**call) for image in images for call in image['calls']]
    result=dict(test_program=str(root),pe_images=len(images),mapping_importer_images=sum(bool(i['mapping_imports']) for i in images),
                direct_mapping_calls=len(calls),candidate_L6_count=sum(c['classification']=='candidate_L6' for c in calls),
                differing_SEC_COMMIT_count=sum(c['classification']=='different_SEC_COMMIT_only_STOP' for c in calls),
                scope='all PE files detected by MZ/PE headers, including non-exe/dll extensions, in accepted test Program',
                limits='Direct absolute imported API calls; indirect/dynamically resolved calls are not claimed enumerated.',images=images)
    with out.open('x',encoding='utf-8') as f:json.dump(result,f,indent=2)
    print(json.dumps({k:v for k,v in result.items() if k!='images'}))
    print(json.dumps([dict(module=c['module'],va=hex(c['va']),protection=c['protection'],classification=c['classification']) for c in calls]))


if __name__=='__main__':main()
