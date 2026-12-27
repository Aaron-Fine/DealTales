#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
"""Prints CRIB_MEANS of cribbage_keep.gd: the mean crib two ranks make with
three further cards drawn at random from the rest of the deck."""
from itertools import combinations, combinations_with_replacement
from math import comb
from functools import lru_cache
def score(r):
    s=0
    for k in range(2,6):
        for c in combinations(r,k):
            if sum(min(x,10) for x in c)==15: s+=2
    cnt=[0]*15
    for x in r: cnt[x]+=1
    for x in cnt: s+=x*(x-1)
    i=1
    while i<14:
        if cnt[i]:
            j=i;m=1
            while cnt[j]: m*=cnt[j]; j+=1
            if j-i>=3: s+=(j-i)*m
            i=j
        else: i+=1
    return s
print("const CRIB_MEANS: Array[float] = [")
for a in range(1,14):
    row=[]
    for b in range(1,14):
        tot=0;n=0
        left=[0]+[4]*13; left[a]-=1; left[b]-=1
        for t in combinations_with_replacement(range(1,14),3):
            w=1
            for x in set(t): w*=comb(left[x],t.count(x))
            if w: tot+=w*score((a,b)+t); n+=w
        row.append("%.2f"%(tot/n))
    print("\t"+", ".join(row)+",")
print("]")
