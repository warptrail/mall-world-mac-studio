import sys, json, math
world=json.load(open(sys.argv[1]))
rows=sys.stdin.readlines()
assert len(rows)==len(world['edges'])
for line,e in zip(rows,world['edges']):
    for key,value in zip(['a','b','steps','width','length'],line.split()):
        assert math.isclose(e[key],float(value),abs_tol=1e-10), key
print('All eight links match the reference')
