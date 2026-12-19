#!/usr/bin/env python3
import json
import os
import subprocess
import sys
import tempfile
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "server"))
from baccus_drm_server import LicenseIssuer, aes128_encrypt_block, aes_key_wrap

assert aes128_encrypt_block(
    bytes.fromhex("000102030405060708090a0b0c0d0e0f"),
    bytes.fromhex("00112233445566778899aabbccddeeff")).hex() == \
    "69c4e0d86a7b0430d8cdb78070b4c55a"
assert aes_key_wrap(
    bytes.fromhex("000102030405060708090A0B0C0D0E0F"),
    bytes.fromhex("00112233445566778899AABBCCDDEEFF")).hex() == \
    "1fa68b0a8112b447aef34bd8fb5a7b829d3e862371d2cfe5"

config = {
    "issuer_id": "00000000000000000000000000000001",
    "issuer_key": "11" * 32,
    "device_kek": "22" * 16,
    "keys": {"00112233445566778899aabbccddeeff":
             "ffeeddccbbaa99887766554433221100"},
    "policy": {"scheme": "cenc", "ttl_seconds": 3600},
}
issuer = LicenseIssuer(config)
kid = bytes.fromhex("00112233445566778899aabbccddeeff")
license_bytes = issuer.issue_for_request(b"BDR1" + bytes([1]) + kid)
assert len(license_bytes) == 156

verifier = r"""
#include <stdio.h>
#include <string.h>
#include "baccus_drm.h"
static int hexval(int c){return c<='9'?c-'0':c<='f'?c-'a'+10:c-'A'+10;}
static void unhex(const char*s,unsigned char*out,size_t n){
  for(size_t i=0;i<n;i++)out[i]=(hexval(s[2*i])<<4)|hexval(s[2*i+1]);}
int main(int argc,char**argv){
  unsigned char kek[16],issuer[32],id[16],license[156],key[16];
  BaccusDrmSoftwareDevice software;BaccusDrmDevice device;
  BaccusDrmVerifyOptions options;BaccusDrmLicenseInfo info;
  if(argc!=2)return 2;
  memset(kek,0x22,16);memset(issuer,0x11,32);memset(id,0,16);
  unhex(argv[1],license,156);
  baccus_drm_software_device_init(&software,kek,issuer,id,&device);
  memset(&options,0,sizeof(options));
  options.now=2000000000ULL;
  int rc=baccus_drm_license_verify(&device,license,156,&options,&info,key);
  if(rc!=0){printf("verify rc=%d\n",rc);return 1;}
  for(int i=0;i<16;i++)printf("%02x",key[i]);
  printf("\n");
  return 0;
}
"""
# license issued at wall-clock now; verifier uses a fixed future time
# inside the ttl only when run before that time, so reissue with now set.
license_bytes = issuer.issue(kid, now=1999999000)
with tempfile.TemporaryDirectory() as tmp:
    source = os.path.join(tmp, "verify.c")
    binary = os.path.join(tmp, "verify")
    with open(source, "w") as handle:
        handle.write(verifier)
    subprocess.run(
        ["cc", "-std=c99", "-I", os.path.join(ROOT, "src"), source,
         os.path.join(ROOT, "src", "baccus_drm.c"),
         os.path.join(ROOT, "src", "baccus_aes128.c"),
         os.path.join(ROOT, "src", "baccus_sha256.c"),
         "-o", binary], check=True)
    output = subprocess.run([binary, license_bytes.hex()],
                            check=True, capture_output=True, text=True)
    assert output.stdout.strip() == \
        "ffeeddccbbaa99887766554433221100", output.stdout

print("server_test: ok")
