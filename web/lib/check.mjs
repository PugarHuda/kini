// node web/lib/check.mjs: the badge and the feed, without a network.
import assert from 'node:assert/strict'
import { svg, verdict } from '../api/badge.js'
import { atom } from '../api/feed.js'
import { id } from './chain.js'

const claims = [{ n: 1, status: 'TRUE' }, { n: 2, status: 'STALE' }, { n: 4, status: 'NO LONGER TRUE' }]
assert.equal(verdict({ claims })[0], '1 of 3 no longer true')
assert.equal(verdict({ claims }, 1)[0], 'true')
assert.equal(verdict({ claims }, 3)[0], 'not found')
assert.equal(verdict(null)[0], 'not found')
assert.ok(!svg('<script>', '#000').includes('<script>'))
const feed = atom('https://x/?a=1&b', 'https://w', '/r/k', 'T <b>', [{ fact: 'p:n', factID: 1, from: '<i>', to: '2', note: 'a & b', height: 5, time: '2026-12-16T00:00:00Z' }])
assert.ok(!feed.includes('<i>') && !feed.includes('<b>') && !/&(?!#\d+;)/.test(feed))
for (const [q, want] of [['12', 12], ['0', 0], ['1x', 0], ['-1', 0], ['', 0]]) assert.equal(id(new URL(`https://x/?a=${q}`), 'a'), want)
console.log('ok')
