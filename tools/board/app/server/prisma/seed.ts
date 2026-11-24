import { PrismaClient } from '@prisma/client';
import { readBoard } from '../src/persistence.js';

const prisma = new PrismaClient();
try {
  const board = await readBoard(prisma);
  console.log(`Project board ready with ${board.tasks.length} tasks.`);
} finally {
  await prisma.$disconnect();
}
