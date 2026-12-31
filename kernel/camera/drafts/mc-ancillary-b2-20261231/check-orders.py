"""Finite MC list model, not a kernel test. Run with python3, without -O."""

from itertools import permutations

MASK = 0xf << 28
DATA, INTF, ANC = (n << 28 for n in range(3))
# S and T are sensors, L a lens, F a flash. U and V stay registered.
# One row per graph object: owner of link.list, flags, source, sink.
initial = {
    ('S', ANC | 3, 'S', 'L'), ('T', ANC | 3, 'T', 'L'),
    ('S', ANC | 3, 'S', 'F'), ('U', ANC | 3, 'U', 'V'),
    ('i', INTF | 1, 'i', 'L'), ('j', INTF | 1, 'j', 'U'),
}
for src, dst in [('S', 'U'), ('V', 'T'), ('U', 'V')]:
    initial.add((src, DATA, src, dst))
    initial.add((dst, DATA, src, dst))  # backlink


def remove_links(graph, entity, sweep):
    # First pass: the entity's own list, plus reverse data links.
    for row in graph.copy():
        owner, flags, src, dst = row
        if owner != entity:
            continue
        graph.remove(row)
        if flags & MASK == DATA:
            remote = dst if src == owner else src
            graph.remove((remote, flags, src, dst))
    if sweep:
        for row in graph.copy():
            _, flags, _, dst = row
            if flags & MASK == ANC and dst == entity:
                graph.remove(row)


def run(order, sweep):
    graph = initial.copy()
    gone = set()
    stale = False
    for entity in order:
        gone.add(entity)
        # Unregistration removes incident interface links separately.
        for row in graph.copy():
            if row[1] & MASK == INTF and row[3] == entity:
                graph.remove(row)
        remove_links(graph, entity, sweep)
        expected = {r for r in initial if gone.isdisjoint(r[2:])}
        assert expected <= graph, (order, entity, expected - graph)
        extra = graph - expected
        assert all(f & MASK == ANC and s not in gone and d in gone
                   for _, f, s, d in extra), extra
        stale |= bool(extra)
    return stale


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Assertions required; disable -O')
    orders = list(permutations('STLF'))
    for sweep in (False, True):
        failures = [o for o in orders if run(o, sweep)]
        print(f'incoming sweep={sweep}: stale in {len(failures)}/{len(orders)} orders')
        assert len(failures) == (0 if sweep else 19)

    # A links-only call lacks the earlier interface teardown. Same sink!
    graph = initial.copy()
    remove_links(graph, 'L', True)
    assert graph == {r for r in initial if r[1] & MASK != ANC or r[3] != 'L'}
    print('links-only: removed both links to L; retained interface and data')
