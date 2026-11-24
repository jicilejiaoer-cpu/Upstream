import assert from 'node:assert/strict';
import { test } from 'node:test';
import Fastify from 'fastify';
import type { PrismaClient } from '@prisma/client';
import { accounts } from '../src/accounts.js';

test('public registration rejects both old and current signup forms without creating accounts', async () => {
  const app = Fastify();
  const db = { boardAccount: { findUnique: async () => ({ username: 'existing' }) } };
  try {
    await accounts(app, db as unknown as PrismaClient);
    for (const extra of [{}, { role: 'A' }]) {
      const reply = await app.inject({
        method: 'POST', url: '/api/register',
        payload: { username: 'new_member', password: 'sample-pass', ...extra },
      });
      assert.equal(reply.statusCode, 403);
      assert.match(reply.json().message, /未开放账号注册/);
    }
  } finally {
    await app.close();
  }
});
